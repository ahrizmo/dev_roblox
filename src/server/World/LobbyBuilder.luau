--!strict
-- LobbyBuilder : construit le « camp des chasseurs » en Parts (place, palissade, tentes, lanternes, feu de camp,
-- statue de grappin, point d'apparition, portails, autel d'invocation, tableau des meilleurs)
-- et les portails de retour dans chaque zone. Provisoire : une vraie map Studio pourra le remplacer.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local LobbyBuilder = {}

export type Leaderboard = {
	captures: TextLabel,
	streak: TextLabel,
}

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- cylindre debout (axe X -> Y)
local WOOD = Color3.fromRGB(122, 86, 58)
local DARK_WOOD = Color3.fromRGB(92, 64, 44)
local STONE = Color3.fromRGB(150, 146, 138)
local CANVAS = { Color3.fromRGB(196, 170, 120), Color3.fromRGB(150, 70, 60), Color3.fromRGB(80, 110, 90) }
local LAMP = Color3.fromRGB(255, 190, 110)

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number?)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = part
end

local function addSign(part: BasePart, name: string, text: string, height: number, color: Color3?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromOffset(240, 64)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 90
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = gui
	return label
end

local function addPrompt(part: BasePart, action: string, actionText: string, objectText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(Constants.LOBBY_ACTION, action)
	prompt.Parent = part
	return prompt
end

-- Point au sol du camp, à partir d'un décalage relatif au centre.
local function at(offset: Vector3): Vector3
	return LobbyConfig.CENTER + offset
end

local function polar(angleDegrees: number, radius: number): Vector3
	local radians = math.rad(angleDegrees)
	return LobbyConfig.CENTER + Vector3.new(math.sin(radians), 0, -math.cos(radians)) * radius
end

-- Vrai si l'angle (degrés) tombe dans une ouverture de la palissade (chemins vers les zones).
local OPENINGS = { { -12, 12 }, { 40, 62 } } -- forêt, désert
local function isOpening(angle: number): boolean
	for _, range in OPENINGS do
		if angle >= range[1] and angle <= range[2] then
			return true
		end
	end
	return false
end

local function buildGround(parent: Instance)
	local radius = LobbyConfig.RADIUS
	newPart(
		parent,
		"Plaza",
		Vector3.new(0.4, radius * 2, radius * 2),
		CFrame.new(at(Vector3.new(0, 0, 0))) * VERTICAL,
		Color3.fromRGB(118, 104, 86),
		Enum.Material.Cobblestone,
		Enum.PartType.Cylinder
	)
	newPart(
		parent,
		"PlazaCenter",
		Vector3.new(0.5, 18, 18),
		CFrame.new(at(Vector3.new(0, 0.05, 0))) * VERTICAL,
		STONE,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	-- Chemins de terre vers la forêt (nord), le désert (nord-est) et la fonderie (nord-ouest)
	local forest = ZoneConfig.get("EnchantedForest")
	if forest then
		local fromZ = LobbyConfig.CENTER.Z - radius + 2
		-- La forêt est une île : le chemin s'arrête au bord du vide, où commence son pont de pierre
		local toZ = math.max(forest.center.Z + forest.size.Y / 2, ZoneConfig.VOID.southZ)
		newPart(
			parent,
			"PathForest",
			Vector3.new(8, 0.3, fromZ - toZ),
			CFrame.new(LobbyConfig.CENTER.X, LobbyConfig.CENTER.Y, (fromZ + toZ) / 2),
			Color3.fromRGB(120, 96, 70),
			Enum.Material.Ground
		)
	end
	-- Chemin en ligne droite depuis une ouverture de la palissade jusqu'à l'entrée de la zone
	local function diagonalPath(zoneId: string, angle: number, name: string, color: Color3)
		local zone = ZoneConfig.get(zoneId)
		if zone == nil then
			return
		end
		local start = polar(angle, radius - 2)
		local _, entry = LobbyConfig.getZoneEntry(zone)
		local flatEntry = Vector3.new(entry.X, start.Y, entry.Z)
		local length = (flatEntry - start).Magnitude
		newPart(
			parent,
			name,
			Vector3.new(8, 0.3, length),
			CFrame.lookAt((start + flatEntry) / 2, flatEntry),
			color,
			Enum.Material.Ground
		)
	end
	diagonalPath("DesertMystery", 51, "PathDesert", Color3.fromRGB(150, 120, 84))
end

local function buildPalisade(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Palisade"
	folder.Parent = parent
	local rng = Random.new(3)
	for angle = -180, 174, 6 do
		if not isOpening(angle) then
			local height = rng:NextNumber(5.5, 7)
			local base = polar(angle, LobbyConfig.RADIUS + 1)
			newPart(
				folder,
				"Stake",
				Vector3.new(height, 1.3, 1.3),
				CFrame.new(base + Vector3.new(0, height / 2, 0)) * VERTICAL,
				if angle % 12 == 0 then WOOD else DARK_WOOD,
				Enum.Material.Wood,
				Enum.PartType.Cylinder
			)
		end
	end
end

-- Tente à deux pans (deux WedgeParts dos à dos), orientée vers le centre du camp.
local function buildTent(parent: Instance, angle: number, color: Color3)
	local tent = Instance.new("Model")
	tent.Name = "Tent"
	local base = polar(angle, LobbyConfig.RADIUS - 7)
	local frame = CFrame.lookAt(base, LobbyConfig.CENTER)
	local width, height, length = 7, 5, 8
	for side = -1, 1, 2 do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "Canvas"
		-- La pente d'une WedgePart regarde vers son -Z local : on la tourne vers l'extérieur de la tente
		wedge.Size = Vector3.new(length, height, width / 2)
		wedge.CFrame = frame * CFrame.new(side * width / 4, height / 2, 0) * CFrame.Angles(0, math.rad(-90 * side), 0)
		wedge.Color = color
		wedge.Material = Enum.Material.Fabric
		wedge.Anchored = true
		wedge.Parent = tent
	end
	local door = newPart(
		tent,
		"Door",
		Vector3.new(1.8, 2.8, 0.2),
		frame * CFrame.new(0, 1.4, -length / 2 - 0.05),
		Color3.fromRGB(40, 32, 28),
		Enum.Material.Fabric
	)
	door.CanCollide = false
	tent.Parent = parent
end

local function buildLantern(parent: Instance, position: Vector3, withLight: boolean)
	newPart(
		parent,
		"LanternPost",
		Vector3.new(6, 0.5, 0.5),
		CFrame.new(position + Vector3.new(0, 3, 0)) * VERTICAL,
		DARK_WOOD,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	local lamp = newPart(
		parent,
		"Lamp",
		Vector3.new(1, 1.2, 1),
		CFrame.new(position + Vector3.new(0, 6.5, 0)),
		LAMP,
		Enum.Material.Neon
	)
	lamp.CanCollide = false
	if withLight then
		addLight(lamp, LAMP, 16)
	end
end

local function buildCampfire(parent: Instance, position: Vector3)
	for i = 0, 7 do
		local angle = i * math.pi / 4
		newPart(
			parent,
			"FireStone",
			Vector3.one * 1,
			CFrame.new(position + Vector3.new(math.cos(angle) * 2, 0.4, math.sin(angle) * 2)),
			STONE,
			Enum.Material.Slate,
			Enum.PartType.Ball
		)
	end
	for i = 0, 2 do
		newPart(
			parent,
			"Log",
			Vector3.new(3, 0.6, 0.6),
			CFrame.new(position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, i * math.pi / 3, math.rad(12)),
			DARK_WOOD,
			Enum.Material.Wood,
			Enum.PartType.Cylinder
		)
	end
	local core = newPart(
		parent,
		"Embers",
		Vector3.new(1.2, 0.4, 1.2),
		CFrame.new(position + Vector3.new(0, 0.6, 0)),
		Color3.fromRGB(255, 120, 40),
		Enum.Material.Neon
	)
	core.CanCollide = false
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 7
	fire.Parent = core
	addLight(core, Color3.fromRGB(255, 150, 70), 18, 2)
end

-- Statue du grappin magique au centre (emblème du jeu).
local function buildStatue(parent: Instance)
	local statue = Instance.new("Model")
	statue.Name = "GrappleStatue"
	local base = at(Vector3.zero)
	newPart(
		statue,
		"Pedestal",
		Vector3.new(2, 6, 6),
		CFrame.new(base + Vector3.new(0, 1, 0)) * VERTICAL,
		STONE,
		Enum.Material.Marble,
		Enum.PartType.Cylinder
	)
	newPart(
		statue,
		"PedestalTop",
		Vector3.new(0.6, 4.6, 4.6),
		CFrame.new(base + Vector3.new(0, 2.3, 0)) * VERTICAL,
		Color3.fromRGB(110, 106, 100),
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	local metal = Color3.fromRGB(170, 175, 190)
	newPart(
		statue,
		"Shaft",
		Vector3.new(8, 0.9, 0.9),
		CFrame.new(base + Vector3.new(0, 6.6, 0)) * VERTICAL,
		metal,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	-- Trois pointes de crochet, inclinées vers l'extérieur puis recourbées
	for i = 0, 2 do
		local yaw = CFrame.Angles(0, i * math.pi * 2 / 3, 0)
		local top = CFrame.new(base + Vector3.new(0, 10.4, 0)) * yaw
		newPart(
			statue,
			"Prong",
			Vector3.new(0.6, 3, 0.6),
			top * CFrame.new(0, 0.6, -0.9) * CFrame.Angles(math.rad(-35), 0, 0),
			metal,
			Enum.Material.Metal
		)
		newPart(
			statue,
			"ProngTip",
			Vector3.new(0.5, 1.4, 0.5),
			top * CFrame.new(0, 1.7, -2.1) * CFrame.Angles(math.rad(40), 0, 0),
			metal,
			Enum.Material.Metal
		)
	end
	-- Corde enroulée à la base et gemme magique au sommet
	newPart(
		statue,
		"RopeCoil",
		Vector3.new(1.2, 2.6, 2.6),
		CFrame.new(base + Vector3.new(0, 3.2, 0)) * VERTICAL,
		Color3.fromRGB(205, 180, 130),
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	local gem = newPart(
		statue,
		"Gem",
		Vector3.one * 1.4,
		CFrame.new(base + Vector3.new(0, 10.9, 0)),
		Color3.fromRGB(120, 220, 255),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	gem.CanCollide = false
	addLight(gem, Color3.fromRGB(120, 220, 255), 20, 2)
	addSign(gem, "Title", Constants.GAME_NAME, 3.5, Color3.fromRGB(255, 225, 140))
	statue.Parent = parent
end

local function buildSpawn(parent: Instance)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CampSpawn"
	spawn.Size = Vector3.new(10, 0.6, 10)
	spawn.CFrame = CFrame.new(at(LobbyConfig.SPAWN_OFFSET) + Vector3.new(0, 0.3, 0)) -- face au nord (vers la forêt)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- pas de bouclier : le camp est déjà une zone sûre
	spawn.Color = Color3.fromRGB(140, 104, 70)
	spawn.Material = Enum.Material.WoodPlanks
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = parent
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy() -- retire le logo par défaut du SpawnLocation
	end
end

-- Arche de portail tournée vers `facing`. Renvoie la surface lumineuse (support du ProximityPrompt).
local function buildArch(
	parent: Instance,
	name: string,
	position: Vector3,
	facing: Vector3,
	color: Color3,
	scale: number
): Part
	local arch = Instance.new("Model")
	arch.Name = name
	local flatFacing = Vector3.new(facing.X, position.Y, facing.Z)
	local frame = CFrame.lookAt(position, flatFacing)
	local height, width = 10 * scale, 8 * scale
	for side = -1, 1, 2 do
		newPart(
			arch,
			"Pillar",
			Vector3.new(1.8, height, 1.8) * Vector3.new(scale, 1, scale),
			frame * CFrame.new(side * width / 2, height / 2, 0),
			STONE,
			Enum.Material.Cobblestone
		)
	end
	newPart(
		arch,
		"Lintel",
		Vector3.new(width + 2.6 * scale, 1.6 * scale, 2 * scale),
		frame * CFrame.new(0, height + 0.6 * scale, 0),
		STONE,
		Enum.Material.Cobblestone
	)
	local surface = newPart(
		arch,
		"Portal",
		Vector3.new(width - 1.8 * scale, height - 0.4, 0.3),
		frame * CFrame.new(0, height / 2, 0),
		color,
		Enum.Material.Neon
	)
	surface.Transparency = 0.35
	surface.CanCollide = false
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(color)
	particles.LightEmission = 1
	particles.Size = NumberSequence.new(0.35, 0)
	particles.Lifetime = NumberRange.new(1, 1.6)
	particles.Rate = 6
	particles.Speed = NumberRange.new(0.5, 1.5)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Parent = surface
	arch.Parent = parent
	return surface
end

local function zoneColor(zone: ZoneConfig.ZoneDef): Color3
	return zone.decor.groundColor:Lerp(Color3.new(1, 1, 1), 0.25)
end

-- Texte du panneau d'un portail (le client le remplace localement une fois la zone débloquée).
function LobbyBuilder.portalText(zone: ZoneConfig.ZoneDef, unlocked: boolean): string
	local unlock = zone.unlock
	if unlock == nil or unlocked then
		return `:portal: {zone.displayName}`
	end
	return `:lock: {zone.displayName}\n{unlock.cost} {EconomyConfig.CURRENCY_ICON} · Campaign wave {unlock.requiredWave}`
end

local function buildPortals(parent: Instance)
	for _, portal in LobbyConfig.PORTALS do
		local zone = ZoneConfig.get(portal.zoneId)
		if zone then
			local surface = buildArch(
				parent,
				`Portal_{zone.id}`,
				LobbyConfig.getPortalPosition(portal),
				LobbyConfig.CENTER,
				zoneColor(zone),
				1
			)
			surface:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
			CollectionService:AddTag(surface, Constants.TAGS.LOBBY_PORTAL)
			addSign(surface, "PortalSign", LobbyBuilder.portalText(zone, false), 9.5) -- au-dessus du linteau
			local prompt = addPrompt(surface, "Portal", "Travel", zone.displayName)
			prompt:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
		end
	end
end

local function buildReturnPortals(parent: Instance)
	for _, zone in ZoneConfig.ZONES do
		local arrival, position = LobbyConfig.getZoneEntry(zone)
		local surface = buildArch(parent, `Return_{zone.id}`, position, arrival, Color3.fromRGB(255, 200, 120), 0.8)
		addSign(surface, "ReturnSign", ":tent: Back to camp", 8) -- au-dessus du linteau
		addPrompt(surface, "Return", "Back to camp", zone.displayName)
	end
end

local function buildAltar(parent: Instance)
	local altar = Instance.new("Model")
	altar.Name = "SummonAltar"
	local base = at(LobbyConfig.ALTAR_OFFSET)
	newPart(
		altar,
		"Base",
		Vector3.new(1.4, 6, 6),
		CFrame.new(base + Vector3.new(0, 0.7, 0)) * VERTICAL,
		Color3.fromRGB(70, 60, 95),
		Enum.Material.Marble,
		Enum.PartType.Cylinder
	)
	newPart(
		altar,
		"Column",
		Vector3.new(2.6, 2.6, 2.6),
		CFrame.new(base + Vector3.new(0, 2.7, 0)),
		Color3.fromRGB(90, 78, 120),
		Enum.Material.Marble
	)
	local crystal = newPart(
		altar,
		"Crystal",
		Vector3.new(1.2, 2.6, 1.2),
		CFrame.new(base + Vector3.new(0, 5.6, 0)) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color3.fromRGB(210, 150, 255),
		Enum.Material.Neon
	)
	crystal.CanCollide = false
	addLight(crystal, Color3.fromRGB(210, 150, 255), 14, 2)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Color = ColorSequence.new(Color3.fromRGB(240, 210, 255))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.25, 0)
	sparkles.Lifetime = NumberRange.new(1, 2)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(0.5, 2)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = crystal
	addSign(crystal, "AltarSign", ":sparkle: Summon", 3)
	addPrompt(crystal, "Gacha", "Summon", "Summoning Altar")
	altar.Parent = parent
end

-- Tableau en bois tourné vers le centre : deux colonnes (captures, meilleure série).
local function buildBoard(parent: Instance): Leaderboard
	local board = Instance.new("Model")
	board.Name = "Leaderboard"
	local base = at(LobbyConfig.BOARD_OFFSET)
	local frame = CFrame.lookAt(base, Vector3.new(LobbyConfig.CENTER.X, base.Y, LobbyConfig.CENTER.Z))
	for side = -1, 1, 2 do
		newPart(
			board,
			"Post",
			Vector3.new(0.8, 9, 0.8),
			frame * CFrame.new(side * 6, 4.5, 0.3),
			DARK_WOOD,
			Enum.Material.Wood
		)
	end
	local panel =
		newPart(board, "Panel", Vector3.new(12, 7, 0.5), frame * CFrame.new(0, 5.5, 0), WOOD, Enum.Material.WoodPlanks)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- le -Z du panneau regarde le centre du camp
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = panel
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.18)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 225, 140)
	title.Text = ":trophy: Top hunters on this server"
	CollectionService:AddTag(title, Constants.TAGS.ICON_TEXT)
	title.Parent = gui

	local function column(index: number, heading: string): TextLabel
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.new((index - 1) * 0.5, 12, 0.2, 0)
		holder.Size = UDim2.new(0.5, -24, 0.78, 0)
		holder.Parent = gui
		local head = Instance.new("TextLabel")
		head.Size = UDim2.fromScale(1, 0.16)
		head.BackgroundTransparency = 1
		head.Font = Enum.Font.GothamBold
		head.TextScaled = true
		head.TextColor3 = Color3.new(1, 1, 1)
		head.Text = heading
		head.Parent = holder
		local list = Instance.new("TextLabel")
		list.Position = UDim2.fromScale(0, 0.18)
		list.Size = UDim2.fromScale(1, 0.82)
		list.BackgroundTransparency = 1
		list.Font = Enum.Font.GothamMedium
		list.TextSize = 30
		list.TextColor3 = Color3.fromRGB(240, 232, 215)
		list.TextXAlignment = Enum.TextXAlignment.Left
		list.TextYAlignment = Enum.TextYAlignment.Top
		list.Text = "…"
		list.Parent = holder
		return list
	end

	local result = { captures = column(1, "Captures"), streak = column(2, "Best Streak") }
	board.Parent = parent
	return result
end

local function buildDecor(parent: Instance)
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = parent
	buildTent(decor, -100, CANVAS[1])
	buildTent(decor, -140, CANVAS[2])
	buildTent(decor, 150, CANVAS[3])
	for index, angle in { -90, 0, 60, 120, 180, -120 } do -- lanternes hors des ouvertures de la palissade
		buildLantern(decor, polar(angle + 15, LobbyConfig.RADIUS - 2), index % 2 == 1) -- une lumière sur deux (mobile)
	end
	buildCampfire(decor, at(Vector3.new(-5, 0, 25)))
	-- Caisses d'équipement près des tentes
	local rng = Random.new(11)
	for _ = 1, 5 do
		local spot = polar(rng:NextNumber(-170, -80), LobbyConfig.RADIUS - rng:NextNumber(3, 5))
		local size = rng:NextNumber(1.6, 2.4)
		newPart(
			decor,
			"Crate",
			Vector3.one * size,
			CFrame.new(spot + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			WOOD,
			Enum.Material.WoodPlanks
		)
	end
end

-- Construit le camp dans Workspace.Lobby. Renvoie les étiquettes du tableau des meilleurs.
function LobbyBuilder.build(): Leaderboard
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	buildGround(folder)
	buildPalisade(folder)
	buildDecor(folder)
	buildStatue(folder)
	buildSpawn(folder)
	buildPortals(folder)
	buildAltar(folder)
	local board = buildBoard(folder)
	local returns = Instance.new("Folder")
	returns.Name = "ReturnPortals"
	returns.Parent = folder
	buildReturnPortals(returns)
	folder.Parent = Workspace
	return board
end

return LobbyBuilder
