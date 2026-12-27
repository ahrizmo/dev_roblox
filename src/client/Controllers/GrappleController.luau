--!strict
-- GrappleController : visée et tir du grappin quand l'outil est en main, et affichage des tirs
-- de tous les joueurs à partir des annonces du serveur.
-- PC : clic gauche sur la cible. Manette : R2 (vise le centre de l'écran). Mobile / tablette : viseur « Griffes » et bouton
-- LANCER (UI/TouchReticle), ou toucher la cible, avec une légère assistance (Modules/AimAssist).
-- Le tir local est affiché tout de suite (prédiction) ; le serveur confirme l'accroche ou le raté.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AimAssist = require(ReplicatedStorage.Shared.Modules.AimAssist)
local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureLogic = require(ReplicatedStorage.Shared.Modules.CaptureLogic)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleHolster = require(script.Parent.Parent.Effects.GrappleHolster)
local GrappleHud = require(script.Parent.Parent.UI.GrappleHud)
local GrappleSlot = require(script.Parent.Parent.UI.GrappleSlot)
local GrappleToolAnimator = require(script.Parent.Parent.Effects.GrappleToolAnimator)
local GrappleVisual = require(script.Parent.Parent.Effects.GrappleVisual)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local TouchReticle = require(script.Parent.Parent.UI.TouchReticle)
local Window = require(script.Parent.Parent.UI.Window)

type GrappleVisual = GrappleVisual.GrappleVisual
type TouchAim = { target: Model?, state: TouchReticle.State, lockText: string? }

local LOCKED_TOAST_DELAY = 3 -- secondes entre deux rappels « zone sûre »

local GrappleController = {}

local lastLockedToast = -math.huge

local player = Players.LocalPlayer
local requestFire: RemoteEvent
local visuals: { [Player]: GrappleVisual } = {}
local localBusy = false
local lastFireTime = -math.huge
-- Cible du viseur tactile, recherchée toutes les TOUCH_AIM.REFRESH secondes
local touchAim: TouchAim = { target = nil, state = "Idle", lockText = nil }
local lastAimSearch = -math.huge

-- Stats du grappin équipé par un joueur (attributs répliqués par le serveur) : portée affichée, couleurs du tir.
local function getStats(of: Player?): GrappleConfig.GrappleStats
	local target = of or player
	local id = target:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	local level = target:GetAttribute(Constants.ATTRIBUTES.GRAPPLE_LEVEL)
	-- Copie : getStats peut renvoyer la table de config elle-même (niveau 1)
	local stats = table.clone(
		GrappleConfig.getStats(
			if typeof(id) == "string" then id else GrappleConfig.DEFAULT_GRAPPLE,
			if typeof(level) == "number" then level else 1
		)
	)
	-- Skin de grappin : ses couleurs, sauf si un style de corde est équipé
	local skinId = target:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_SKIN)
	local skin = if typeof(skinId) == "string" then SkinConfig.SKINS[skinId] else nil
	if skin then
		stats.ropeColor = Color3.fromRGB(skin.rope[1], skin.rope[2], skin.rope[3])
		stats.projectileColor = Color3.fromRGB(skin.projectile[1], skin.projectile[2], skin.projectile[3])
	end
	-- Style de corde Premium : purement visuel (couleurs), aucune stat modifiée
	local styleId = target:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_STYLE)
	local style = if typeof(styleId) == "string" then PremiumConfig.STYLES[styleId] else nil
	if style then
		stats.ropeColor = Color3.fromRGB(style.rope[1], style.rope[2], style.rope[3])
		stats.projectileColor = Color3.fromRGB(style.projectile[1], style.projectile[2], style.projectile[3])
		stats.trail = style.trail
		stats.ropeStyle = style.id
	end
	return stats
end

local function getRopeAttachment(character: Model?): Attachment?
	local tool = character and character:FindFirstChild(GrappleConfig.TOOL_NAME)
	local handle = tool and tool:FindFirstChild("Handle")
	local attachment = handle and handle:FindFirstChild("RopeAttachment")
	if attachment and attachment:IsA("Attachment") then
		return attachment
	end
	return nil
end

local function getRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function findGrabbable(instance: Instance): Model?
	local current: Instance? = instance
	while current and current ~= Workspace do
		if current:IsA("Model") and CollectionService:HasTag(current, Constants.TAGS.GRABBABLE) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function clearVisual(shooter: Player)
	GrappleToolAnimator.setOpen(shooter, false)
	local visual = visuals[shooter]
	if visual then
		visual:retract()
		visuals[shooter] = nil
	end
end

local function startVisual(shooter: Player, targetPoint: Vector3, target: Model?, travelTime: number)
	local attachment = getRopeAttachment(shooter.Character)
	if attachment == nil then
		return
	end
	local previous = visuals[shooter]
	if previous then
		previous:destroy()
	end
	local stats = getStats(shooter)
	visuals[shooter] = GrappleVisual.new(attachment, stats, targetPoint, target, travelTime)
	GrappleToolAnimator.setOpen(shooter, true)
	local handle = attachment.Parent
	local source = if handle and handle:IsA("BasePart") then handle else nil
	SoundPlayer.play("GrappleLaunch", source)
	local style = PremiumConfig.STYLES[stats.ropeStyle or ""]
	if style then
		SoundPlayer.play(style.sound, source)
	end
end

local function castAimRay(ray: Ray, character: Model): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return Workspace:Raycast(ray.Origin, ray.Direction.Unit * GrappleConfig.MAX_AIM_DISTANCE, params)
end

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Texte du cadenas si le monstre vit sur une île pas encore ouverte (vague de Campagne), sinon nil.
local function getLockText(target: Model): string?
	local required = target:GetAttribute(Constants.TARGET_ATTRIBUTES.REQUIRED_WAVE)
	if typeof(required) ~= "number" then
		return nil
	end
	local record = player:GetAttribute(Constants.ATTRIBUTES.BEST_WAVE)
	local bestWave = if typeof(record) == "number" then record else 0
	return if bestWave < required then `:lock: Campaign wave {required}` else nil
end

-- Difficulté de capture avec le grappin équipé : mêmes formules que CaptureService. Relue à chaque image, donc à jour dès
-- que la cible, le grappin ou son niveau change.
local function getCaptureLevel(target: Model): CaptureConfig.DifficultyLevel
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	return CaptureLogic.shownLevelFor(
		CaptureConfig.getBaseDifficulty(if typeof(rarity) == "string" then rarity else "Common"),
		CaptureLogic.powerAgainst(
			getStats(),
			target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID),
			target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
		)
	)
end

-- Conseil sous « IMPOSSIBLE » : grappin et niveau qui suffiraient. Dernier résultat gardé (relu à chaque image).
local adviceKey = ""
local adviceText: string? = nil

local function getAdvice(target: Model, level: CaptureConfig.DifficultyLevel): string?
	if level.id ~= CaptureConfig.IMPOSSIBLE_LEVEL.id then
		return nil
	end
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	local zoneId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local monsterId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local equipped = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	local grappleLevel = player:GetAttribute(Constants.ATTRIBUTES.GRAPPLE_LEVEL)
	local key = `{rarity}/{zoneId}/{monsterId}/{equipped}/{grappleLevel}`
	if key ~= adviceKey then
		adviceKey = key
		local advice = CaptureLogic.adviceFor(
			CaptureConfig.getBaseDifficulty(if typeof(rarity) == "string" then rarity else "Common"),
			zoneId,
			monsterId,
			if typeof(equipped) == "string" then equipped else GrappleConfig.DEFAULT_GRAPPLE,
			if typeof(grappleLevel) == "number" then grappleLevel else 1
		)
		adviceText = if advice
			then `Recommended: {GrappleConfig.GRAPPLES[advice.grappleId].displayName} Lv. {advice.level}`
			else nil
	end
	return adviceText
end

-- Rien entre `origin` et le centre de la cible (même règle que GrappleService.hasLineOfSight).
local function isClear(origin: Vector3, target: Model, part: BasePart): boolean
	local ignore: { Instance } = { target }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return Workspace:Raycast(origin, part.Position - origin, params) == nil
end

-- Boîte occupée à l'écran par la hitbox, ou nil si elle passe derrière la caméra.
local function getScreenBox(camera: Camera, part: BasePart, distance: number): AimAssist.Candidate?
	local left: number, top: number = math.huge, math.huge
	local right: number, bottom: number = -math.huge, -math.huge
	local half = part.Size / 2
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = part.CFrame * Vector3.new(half.X * x, half.Y * y, half.Z * z)
				local point = camera:WorldToViewportPoint(corner)
				if point.Z <= 0 then
					return nil
				end
				left = math.min(left, point.X)
				right = math.max(right, point.X)
				top = math.min(top, point.Y)
				bottom = math.max(bottom, point.Y)
			end
		end
	end
	return { left = left, top = top, right = right, bottom = bottom, distance = distance }
end

-- Visée tactile autour d'un point de l'écran (pixels du viewport). D'abord le monstre exactement visé, sinon le plus
-- proche du point parmi ceux que le serveur accepterait : à portée, sans obstacle, libres et accrochables.
local function findTouchAim(camera: Camera, point: Vector2, character: Model, root: BasePart, current: Model?): TouchAim
	local origin, range = root.Position, getStats().range
	local blocked: TouchAim? = nil

	local result = castAimRay(camera:ViewportPointToRay(point.X, point.Y), character)
	local direct = if result then findGrabbable(result.Instance) else nil
	local directPart = direct and direct.PrimaryPart
	if direct and directPart and direct:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true then
		local lockText = getLockText(direct)
		if lockText or (directPart.Position - origin).Magnitude > range then
			local aim: TouchAim = { target = direct, state = "Blocked", lockText = lockText }
			blocked = aim
		elseif isClear(origin, direct, directPart) then
			return { target = direct, state = "Ready", lockText = nil }
		end
	end

	local models: { Model } = {}
	local candidates: { AimAssist.Candidate } = {}
	for _, instance in CollectionService:GetTagged(Constants.TAGS.GRABBABLE) do
		local part = if instance:IsA("Model") then instance.PrimaryPart else nil
		if part == nil or instance == direct or not instance:IsDescendantOf(Workspace) then
			continue
		end
		local model = instance :: Model
		local distance = (part.Position - origin).Magnitude
		if
			distance > range
			or model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true
			or getLockText(model) ~= nil
		then
			continue
		end
		local box = getScreenBox(camera, part, distance)
		if box then
			box.current = model == current
			table.insert(models, model)
			table.insert(candidates, box)
		end
	end

	local config = GrappleConfig.TOUCH_AIM
	local view = camera.ViewportSize
	local radius = math.min(view.X, view.Y) * config.RADIUS
	for _, index in AimAssist.rank(candidates, point.X, point.Y, radius, config.STICKY) do
		local model = models[index]
		local part = model.PrimaryPart
		-- Visible du personnage (règle du serveur) ET de la caméra (jamais un monstre caché au joueur)
		if part and isClear(origin, model, part) and isClear(camera.CFrame.Position, model, part) then
			return { target = model, state = "Ready", lockText = nil }
		end
	end
	return blocked or { target = nil, state = "Idle", lockText = nil }
end

-- touch : résultat de la visée tactile (nil sur PC et manette : cible exactement sous le rayon).
local function fireAt(ray: Ray, touch: TouchAim?)
	local stats = getStats()
	local root = getRoot()
	local character = player.Character
	if root == nil or character == nil or getRopeAttachment(character) == nil then
		return
	end
	if localBusy or os.clock() - lastFireTime < stats.cooldown then
		return
	end

	local result = castAimRay(ray, character)
	local aimPoint = if result
		then result.Position
		else ray.Origin + ray.Direction.Unit * GrappleConfig.MAX_AIM_DISTANCE

	-- Prédiction : même règle que le serveur (cible à portée, sinon raté vers le point visé)
	local origin = root.Position
	local target = if result then findGrabbable(result.Instance) else nil
	if touch then
		target = touch.target
	end
	local targetPart = target and target.PrimaryPart
	if touch and target and targetPart then
		aimPoint = targetPart.Position
	end
	local targetPoint: Vector3
	if target and targetPart and (targetPart.Position - origin).Magnitude <= stats.range then
		targetPoint = targetPart.Position
	else
		local direction = aimPoint - origin
		if direction.Magnitude < 0.01 then
			return
		end
		targetPoint = origin + direction.Unit * math.min(direction.Magnitude, stats.range)
	end

	localBusy = true
	lastFireTime = os.clock()
	local travelTime = (targetPoint - origin).Magnitude / stats.projectileSpeed
	startVisual(player, targetPoint, target, travelTime)
	requestFire:FireServer(aimPoint, target)
end

local function onGrappleEvent(kind: unknown, shooter: unknown, arg1: unknown, arg2: unknown, arg3: unknown)
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		return
	end
	local isLocal = shooter == player

	if kind == "Fired" then
		-- Le tir local est déjà affiché par la prédiction.
		if not isLocal and typeof(arg1) == "Vector3" and typeof(arg3) == "number" then
			local target = if typeof(arg2) == "Instance" and arg2:IsA("Model") then arg2 else nil
			startVisual(shooter, arg1, target, arg3)
		end
	elseif kind == "Hooked" then
		local visual = visuals[shooter]
		if visual and typeof(arg1) == "Instance" and arg1:IsA("Model") then
			visual:hook(arg1)
			GrappleToolAnimator.setOpen(shooter, false)
			GrappleToolAnimator.setHooked(shooter, true)
			SoundPlayer.play("GrappleHit", arg1.PrimaryPart)
		end
	elseif kind == "Reeled" then
		-- Capture réussie : le monstre est attiré le long de la corde.
		local visual = visuals[shooter]
		visuals[shooter] = nil
		GrappleToolAnimator.setOpen(shooter, false)
		if visual then
			if typeof(arg1) == "Instance" and arg1:IsA("Model") then
				visual:reel(arg1)
			else
				visual:destroy()
			end
		end
		if isLocal then
			task.delay(CaptureConfig.REEL_IN_DURATION, function()
				localBusy = false
			end)
		end
	elseif kind == "Missed" or kind == "Released" or kind == "Rejected" then
		clearVisual(shooter)
		if isLocal then
			if kind == "Missed" then
				SoundPlayer.play("GrappleMiss")
			end
			localBusy = false
		end
	end
end

local function isToolEquipped(): boolean
	return getRopeAttachment(player.Character) ~= nil
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed or not isToolEquipped() then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local mouse = UserInputService:GetMouseLocation()
		fireAt(camera:ViewportPointToRay(mouse.X, mouse.Y))
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		local size = camera.ViewportSize
		fireAt(camera:ViewportPointToRay(size.X / 2, size.Y / 2))
	end
end

-- Un simple toucher (pas un glissement de caméra) sur le monde 3D.
local function onTouchTap(position: Vector2, processedByUI: boolean)
	local character, root, camera = player.Character, getRoot(), Workspace.CurrentCamera
	if processedByUI or not isToolEquipped() or character == nil or root == nil or camera == nil then
		return
	end
	-- Position déjà en pixels du viewport (barre du haut comprise) : ScreenPointToRay viserait 58 px sous le doigt
	local aim = findTouchAim(camera, position, character, root, nil)
	fireAt(camera:ViewportPointToRay(position.X, position.Y), aim)
end

local function getReticlePoint(camera: Camera): Vector2
	local view = camera.ViewportSize
	return Vector2.new(view.X / 2, view.Y * GrappleConfig.TOUCH_AIM.HEIGHT)
end

-- Bouton LANCER : tire vers le viseur. La cible est recherchée à nouveau, pour l'instant exact de l'appui.
local function onFireButton()
	local character, root, camera = player.Character, getRoot(), Workspace.CurrentCamera
	if not isToolEquipped() or character == nil or root == nil or camera == nil then
		return
	end
	local point = getReticlePoint(camera)
	local aim = findTouchAim(camera, point, character, root, touchAim.target)
	fireAt(camera:ViewportPointToRay(point.X, point.Y), aim)
end

-- Écran tactile : viseur, surbrillance de la cible et anneau de recharge.
local function updateTouchHud(camera: Camera, character: Model, root: BasePart, readyRatio: number)
	local visible = player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true and not Window.isAnyOpen()
	TouchReticle.setVisible(visible)
	GrappleHud.setCooldown(1, nil)
	TouchReticle.setCooldown(readyRatio)
	if not visible or localBusy then
		touchAim = { target = nil, state = "Idle", lockText = nil }
		lastAimSearch = -math.huge
	elseif os.clock() - lastAimSearch >= GrappleConfig.TOUCH_AIM.REFRESH then
		lastAimSearch = os.clock()
		touchAim = findTouchAim(camera, getReticlePoint(camera), character, root, touchAim.target)
	end
	TouchReticle.setState(touchAim.state)
	local inRange = touchAim.state == "Ready" or touchAim.lockText ~= nil
	local target = touchAim.target
	local level = if target then getCaptureLevel(target) else nil
	local advice = if target and level then getAdvice(target, level) else nil
	GrappleHud.setAimTarget(target, inRange, touchAim.lockText, level, advice)
end

-- Chaque image : surbrillance de la cible survolée (souris) ou visée (tactile), et recharge.
local function updateHud()
	local character = player.Character
	local root = getRoot()
	local camera = Workspace.CurrentCamera
	if character == nil or root == nil or camera == nil or not isToolEquipped() then
		GrappleHud.setAimTarget(nil, false)
		GrappleHud.setCooldown(1, nil)
		TouchReticle.setVisible(false)
		return
	end

	local stats = getStats()
	local readyRatio = if stats.cooldown > 0 then (os.clock() - lastFireTime) / stats.cooldown else 1
	if isTouch() then
		updateTouchHud(camera, character, root, readyRatio)
		return
	end
	TouchReticle.setVisible(false)
	local usesMouse = UserInputService.MouseEnabled
	local mouse = if usesMouse then UserInputService:GetMouseLocation() else nil

	-- Pas de surbrillance pendant un tir / une capture.
	if mouse and not localBusy then
		local result = castAimRay(camera:ViewportPointToRay(mouse.X, mouse.Y), character)
		local target = if result then findGrabbable(result.Instance) else nil
		local part = target and target.PrimaryPart
		if target and part then
			local level = getCaptureLevel(target)
			GrappleHud.setAimTarget(
				target,
				(part.Position - root.Position).Magnitude <= stats.range,
				getLockText(target),
				level,
				getAdvice(target, level)
			)
		else
			GrappleHud.setAimTarget(nil, false)
		end
	else
		GrappleHud.setAimTarget(nil, false)
	end

	GrappleHud.setCooldown(readyRatio, mouse)
end

-- Case du grappin (UI/GrappleSlot) : la barre d'objets de Roblox est coupée, prendre / ranger l'outil se fait ici.
local function findTool(container: Instance?): Tool?
	local tool = container and container:FindFirstChild(GrappleConfig.TOOL_NAME)
	return if tool and tool:IsA("Tool") then tool else nil
end

local function toggleTool()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return -- ranger l'outil casserait la corde
	end
	if findTool(character) then
		humanoid:UnequipTools()
		return
	end
	local tool = findTool(player:FindFirstChildOfClass("Backpack"))
	if tool == nil then
		return
	end
	-- Zone sûre : le serveur rangerait l'outil aussitôt
	if player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) == true then
		if os.clock() - lastLockedToast > LOCKED_TOAST_DELAY then
			lastLockedToast = os.clock()
			Window.toast(":lock: Safe zone: your grapple stays put away here")
		end
		return
	end
	humanoid:EquipTool(tool)
end

local function onSlotInput(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.ButtonL1 then
		toggleTool()
	end
end

local function updateSlot()
	local id = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	local skinId = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_SKIN)
	GrappleSlot.setGrapple(
		if typeof(id) == "string" then id else GrappleConfig.DEFAULT_GRAPPLE,
		if typeof(skinId) == "string" then skinId else ""
	)
	local held = findTool(player.Character)
	local capturing = player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true
	if capturing or (held == nil and findTool(player:FindFirstChildOfClass("Backpack")) == nil) then
		GrappleSlot.setState("Hidden")
	elseif held then
		GrappleSlot.setState("Held")
	elseif player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) == true then
		GrappleSlot.setState("Locked")
	else
		GrappleSlot.setState("Stored")
	end
end

-- Masque ou réaffiche la corde du joueur local (CaptureSceneController dessine la sienne).
function GrappleController.setLocalRopeHidden(hidden: boolean)
	local visual = visuals[player]
	if visual then
		visual:setHidden(hidden)
	end
end

function GrappleController.getLocalRopeColor(): Color3
	return getStats().ropeColor
end

function GrappleController.getLocalRopeStyle(): string?
	return getStats().ropeStyle
end

function GrappleController.init()
	requestFire = Remotes.getEvent("RequestGrappleFire")
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	GrappleHud.mount(playerGui)
	TouchReticle.mount(playerGui, onFireButton)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	GrappleSlot.mount(playerGui, toggleTool)
end

function GrappleController.start()
	Remotes.getEvent("GrappleEvent").OnClientEvent:Connect(onGrappleEvent)
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.TouchTapInWorld:Connect(onTouchTap)
	UserInputService.InputBegan:Connect(onSlotInput)
	RunService.RenderStepped:Connect(updateHud)
	RunService.RenderStepped:Connect(updateSlot)
	GrappleToolAnimator.start()
	GrappleHolster.start()

	player.CharacterAdded:Connect(function()
		localBusy = false
	end)
	Players.PlayerRemoving:Connect(function(leaving: Player)
		local visual = visuals[leaving]
		if visual then
			visual:destroy()
			visuals[leaving] = nil
		end
	end)
end

return GrappleController
