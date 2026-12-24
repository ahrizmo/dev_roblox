--!strict
-- GrappleController : visée et tir du grappin quand l'outil est en main, et affichage des tirs
-- de tous les joueurs à partir des annonces du serveur.
-- PC : clic gauche sur la cible. Mobile / tablette : toucher la cible. Manette : R2 (vise le centre de l'écran).
-- Le tir local est affiché tout de suite (prédiction) ; le serveur confirme l'accroche ou le raté.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleHud = require(script.Parent.Parent.UI.GrappleHud)
local GrappleToolAnimator = require(script.Parent.Parent.Effects.GrappleToolAnimator)
local GrappleVisual = require(script.Parent.Parent.Effects.GrappleVisual)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

type GrappleVisual = GrappleVisual.GrappleVisual

local GrappleController = {}

local player = Players.LocalPlayer
local requestFire: RemoteEvent
local visuals: { [Player]: GrappleVisual } = {}
local localBusy = false
local lastFireTime = -math.huge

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
	-- Style de corde Premium : purement visuel (couleurs), aucune stat modifiée
	local styleId = target:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_STYLE)
	local style = if typeof(styleId) == "string" then PremiumConfig.STYLES[styleId] else nil
	if style then
		stats.ropeColor = Color3.fromRGB(style.rope[1], style.rope[2], style.rope[3])
		stats.projectileColor = Color3.fromRGB(style.projectile[1], style.projectile[2], style.projectile[3])
		stats.trail = style.trail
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
	visuals[shooter] = GrappleVisual.new(attachment, getStats(shooter), targetPoint, target, travelTime)
	GrappleToolAnimator.setOpen(shooter, true)
	local handle = attachment.Parent
	SoundPlayer.play("GrappleLaunch", if handle and handle:IsA("BasePart") then handle else nil)
end

local function castAimRay(ray: Ray, character: Model): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return Workspace:Raycast(ray.Origin, ray.Direction.Unit * GrappleConfig.MAX_AIM_DISTANCE, params)
end

local function fireAt(ray: Ray)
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
	local targetPart = target and target.PrimaryPart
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
	if processedByUI or not isToolEquipped() then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera then
		fireAt(camera:ScreenPointToRay(position.X, position.Y))
	end
end

-- Chaque image : surbrillance de la cible survolée (souris uniquement) et barre de recharge.
local function updateHud()
	local character = player.Character
	local root = getRoot()
	local camera = Workspace.CurrentCamera
	if character == nil or root == nil or camera == nil or not isToolEquipped() then
		GrappleHud.setAimTarget(nil, false)
		GrappleHud.setCooldown(1, nil)
		return
	end

	local stats = getStats()
	local usesMouse = UserInputService.MouseEnabled
	local mouse = if usesMouse then UserInputService:GetMouseLocation() else nil

	-- Pas de survol au tactile ; pas de surbrillance pendant un tir / une capture.
	if mouse and not localBusy then
		local result = castAimRay(camera:ViewportPointToRay(mouse.X, mouse.Y), character)
		local target = if result then findGrabbable(result.Instance) else nil
		local part = target and target.PrimaryPart
		if target and part then
			local required = target:GetAttribute(Constants.TARGET_ATTRIBUTES.REQUIRED_WAVE)
			local bestWave = player:GetAttribute(Constants.ATTRIBUTES.BEST_WAVE)
			local locked = typeof(required) == "number"
				and (if typeof(bestWave) == "number" then bestWave else 0) < required
			GrappleHud.setAimTarget(
				target,
				(part.Position - root.Position).Magnitude <= stats.range,
				if locked then `🔒 Vague {required} en Campagne` else nil
			)
		else
			GrappleHud.setAimTarget(nil, false)
		end
	else
		GrappleHud.setAimTarget(nil, false)
	end

	local readyRatio = if stats.cooldown > 0 then (os.clock() - lastFireTime) / stats.cooldown else 1
	GrappleHud.setCooldown(readyRatio, mouse)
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

function GrappleController.init()
	requestFire = Remotes.getEvent("RequestGrappleFire")
	GrappleHud.mount(player:WaitForChild("PlayerGui") :: PlayerGui)
end

function GrappleController.start()
	Remotes.getEvent("GrappleEvent").OnClientEvent:Connect(onGrappleEvent)
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.TouchTapInWorld:Connect(onTouchTap)
	RunService.RenderStepped:Connect(updateHud)
	GrappleToolAnimator.start()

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
