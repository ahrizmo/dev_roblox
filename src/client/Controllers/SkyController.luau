--!strict
-- SkyController : image du ciel propre au hub et à chaque monde (SkyConfig), dans ce client seulement.
-- Change l'objet Sky, la lumière et la brume (fondu) et la hauteur de l'herbe si le monde a les siennes ;
-- jamais l'heure. Le monde est reconnu à la distance horizontale aux îles (modèles Isle_* et, au volcan, Lava = tout le cratère ; attributs CenterWorld et Radius) : aucune position n'est recopiée dans la config.

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AshFall = require(script.Parent.Parent.Effects.AshFall)
local SandWind = require(script.Parent.Parent.Effects.SandWind)
local SkyConfig = require(ReplicatedStorage.Shared.Config.SkyConfig)

local SkyController = {}

local player = Players.LocalPlayer
local current: string? = nil -- monde dont le ciel est affiché (nil = ciel par défaut)

-- Objet Sky d'un ciel, ou nil si une de ses images n'est pas encore publiée
local function buildSky(name: string, def: SkyConfig.SkyDef): Sky?
	for _, id in { def.front, def.back, def.left, def.right, def.up, def.down } do
		if id == "" then
			return nil
		end
	end
	local sky = Instance.new("Sky")
	sky.Name = `Sky_{name}`
	sky.SkyboxFt = def.front
	sky.SkyboxBk = def.back
	sky.SkyboxLf = def.left
	sky.SkyboxRt = def.right
	sky.SkyboxUp = def.up
	sky.SkyboxDn = def.down
	sky.CelestialBodiesShown = def.celestialBodies
	return sky
end

local function isInWorld(world: Instance, position: Vector3, margin: number): boolean
	local island = world:FindFirstChild("Island")
	if island == nil then
		return false
	end
	for _, isle in island:GetChildren() do
		local center = isle:GetAttribute("CenterWorld")
		local radius = isle:GetAttribute("Radius")
		if typeof(center) == "Vector3" and typeof(radius) == "number" then
			local offset = position - center
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius + margin then
				return true
			end
		end
	end
	return false
end

local function findWorld(worlds: Instance, position: Vector3): string?
	-- Monde affiché d'abord, avec une marge plus grande : pas de clignotement au bord
	local shown = if current then worlds:FindFirstChild(current) else nil
	if shown and isInWorld(shown, position, SkyConfig.EXIT_MARGIN) then
		return current
	end
	for name in SkyConfig.WORLDS do
		local world = worlds:FindFirstChild(name)
		if world and isInWorld(world, position, SkyConfig.ENTER_MARGIN) then
			return name
		end
	end
	return nil
end

function SkyController.init() end

function SkyController.start()
	local map = Workspace:WaitForChild("Map", 30)
	local worlds = map and map:WaitForChild("Worlds", 30)
	if worlds == nil then
		return -- ancienne map : un seul ciel
	end

	local placeSky = Lighting:FindFirstChildOfClass("Sky")
	local defaultSky = buildSky("Default", SkyConfig.DEFAULT) or placeSky
	local skies: { [string]: Sky } = {}
	-- Un ciel n'est affiché qu'une fois ses 6 images chargées : sinon Roblox montre un dégradé bleu en attendant
	local ready: { [Sky]: boolean } = {}
	local function preload(sky: Sky)
		task.spawn(function()
			ContentProvider:PreloadAsync({ sky })
			ready[sky] = true -- même si une image a échoué : ne pas garder le mauvais ciel pour toujours
		end)
	end
	if defaultSky then
		preload(defaultSky)
	end
	for name, def in SkyConfig.WORLDS do
		local sky = buildSky(name, def)
		if sky then
			skies[name] = sky
			preload(sky)
		end
	end

	-- Un seul Sky à la fois dans Lighting : les autres sont gardés sans parent
	local shown = placeSky
	local function show(sky: Sky?)
		if sky == shown or (sky and not ready[sky]) then
			return -- pas encore prêt : le ciel précédent reste, la boucle repasse bientôt
		end
		if shown then
			shown.Parent = nil
		end
		if sky then
			sky.Parent = Lighting
		end
		shown = sky
	end
	local placeLight: SkyConfig.LightDef = {
		brightness = Lighting.Brightness,
		outdoorAmbient = Lighting.OutdoorAmbient,
		environmentDiffuse = Lighting.EnvironmentDiffuseScale,
	}
	local placeTint = Lighting.ColorShift_Top
	local shownLight = placeLight
	local function fadeLight(light: SkyConfig.LightDef)
		if light == shownLight then
			return
		end
		shownLight = light
		-- Un nouveau fondu sur les mêmes propriétés remplace celui en cours
		TweenService:Create(Lighting, TweenInfo.new(SkyConfig.LIGHT_FADE), {
			Brightness = light.brightness,
			OutdoorAmbient = light.outdoorAmbient,
			EnvironmentDiffuseScale = light.environmentDiffuse,
			ColorShift_Top = light.sunTint or placeTint,
		}):Play()
	end

	-- Brume : même principe (rien à faire si la place n'a pas d'Atmosphere)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local placeHaze: SkyConfig.HazeDef? = if atmosphere
		then {
			density = atmosphere.Density,
			offset = atmosphere.Offset,
			haze = atmosphere.Haze,
			glare = atmosphere.Glare,
			color = atmosphere.Color,
			decay = atmosphere.Decay,
		}
		else nil
	local shownHaze = placeHaze
	local function fadeHaze(haze: SkyConfig.HazeDef?)
		if atmosphere == nil or haze == nil or haze == shownHaze then
			return
		end
		shownHaze = haze
		TweenService:Create(atmosphere, TweenInfo.new(SkyConfig.LIGHT_FADE), {
			Density = haze.density,
			Offset = haze.offset,
			Haze = haze.haze,
			Glare = haze.glare,
			Color = haze.color,
			Decay = haze.decay,
		}):Play()
	end

	-- Étalonnage : un effet neutre créé ici, réglé selon le monde
	local neutral: SkyConfig.GradeDef =
		{ saturation = 0, contrast = 0, brightness = 0, tint = Color3.fromRGB(255, 255, 255) }
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Name = "WorldGrade"
	correction.Parent = Lighting
	local shownGrade = neutral
	local function fadeGrade(grade: SkyConfig.GradeDef)
		if grade == shownGrade then
			return
		end
		shownGrade = grade
		TweenService:Create(correction, TweenInfo.new(SkyConfig.LIGHT_FADE), {
			Saturation = grade.saturation,
			Contrast = grade.contrast,
			Brightness = grade.brightness,
			TintColor = grade.tint,
		}):Play()
	end

	while true do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local world = findWorld(worlds, root.Position)
			current = world
			show(if world then skies[world] or defaultSky else defaultSky)
			local def = if world then SkyConfig.WORLDS[world] else SkyConfig.DEFAULT
			fadeLight(def.light or placeLight)
			fadeHaze(def.haze or placeHaze)
			fadeGrade(def.grade or neutral)
			SandWind.setActive(def.sandWind == true)
			AshFall.setActive(def.ashFall == true)
		end
		task.wait(SkyConfig.CHECK_INTERVAL)
	end
end

return SkyController
