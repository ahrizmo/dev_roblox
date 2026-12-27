--!strict
-- ParkourController : pièces spéciales des parcours, côté client (chaque joueur simule son propre personnage).
-- - ParkourBounce : champignon qui fait rebondir (Model dont le PrimaryPart est le chapeau ; attribut Power = vitesse
--   verticale en studs/s). Le chapeau s'écrase brièvement, en local.
-- - ParkourCrumble : dalle qui tremble dès qu'on marche dessus, tombe, puis revient (Model dont le PrimaryPart est la
--   dalle solide ; attributs Delay et Respawn, en secondes). Chacun a ses propres dalles : celles qu'un autre joueur
--   fait tomber restent là, et la latence ne vole jamais un saut.
-- - ParkourGeyser, ParkourLava : geysers et lave du volcan, voir Effects/ParkourHazards.
-- - ParkourIce, ParkourCloud, ParkourWind, ParkourPhase : nuages mobiles, vent et dalles intermittentes, voir Effects/ParkourPlatforms.
-- Rien n'est envoyé au serveur : il valide lui-même les checkpoints à partir de la position (ParkourService), et un
-- rebond est purement vertical, donc SecurityService (vitesse horizontale) ne le gêne pas.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Culling = require(script.Parent.Parent.Effects.Culling)
local ParkourHazards = require(script.Parent.Parent.Effects.ParkourHazards)
local ParkourPlatforms = require(script.Parent.Parent.Effects.ParkourPlatforms)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

local ParkourController = {}

local DEFAULT_POWER = 90
local FEET_TOLERANCE = 1.2 -- studs entre les pieds et le dessus du chapeau
local EDGE_TOLERANCE = 0.8 -- le pied dépasse du bord avant que le centre du corps n'en sorte
local COOLDOWN = 0.3 -- s : un seul rebond par contact
local SQUASH_DEPTH = 0.7
local SQUASH_TIME = 0.35
local SPORES = 14

local DEFAULT_DELAY = 0.9
local DEFAULT_RESPAWN = 2.5
local SHAKE_AMOUNT = 0.2 -- studs, à l'horizontale (la hauteur du sol ne bouge pas sous les pieds)
local FALL_TIME = 0.7
local FALL_GRAVITY = 120
local DUST = 26
local WARNING_DUST = 8 -- dès le premier pas
local NEARBY = 60 -- studs autour de la caméra : pièces dont le contact est testé

type Tile = { model: Model, base: CFrame?, steppedAt: number, fallen: boolean }
type Pad = { model: Model, base: CFrame?, squashedAt: number }

local player = Players.LocalPlayer
local pads: { [Instance]: Pad } = {}
local tiles: { [Instance]: Tile } = {}
-- En mouvement : seuls eux sont animés, jusqu'au bout même si le joueur s'éloigne
local squashed: { [Instance]: Pad } = {}
local falling: { [Instance]: Tile } = {}
local lastBounce = -math.huge

local nearbyPads = Culling.nearby(pads, function(pad: Pad): Vector3
	return pad.model:GetPivot().Position
end, NEARBY)
local nearbyTiles = Culling.nearby(tiles, function(tile: Tile): Vector3
	return tile.model:GetPivot().Position
end, NEARBY)

local function addPad(instance: Instance)
	if instance:IsA("Model") and pads[instance] == nil then
		pads[instance] = { model = instance, base = nil, squashedAt = -math.huge }
	end
end

local function removePad(instance: Instance)
	pads[instance] = nil
	squashed[instance] = nil
end

local function bounce(pad: Pad, cap: BasePart, root: BasePart, humanoid: Humanoid)
	local power = pad.model:GetAttribute("Power")
	local speed = if typeof(power) == "number" then power else DEFAULT_POWER
	-- Freefall d'abord : au sol, l'Humanoid freinerait la vitesse verticale
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, speed, velocity.Z)

	if pad.base == nil then
		pad.base = pad.model:GetPivot()
	end
	pad.squashedAt = os.clock()
	squashed[pad.model] = pad
	SoundPlayer.play("MushroomBounce", cap)
	local spores = cap:FindFirstChildOfClass("ParticleEmitter")
	if spores then
		spores:Emit(QualityManager.burstCount(SPORES))
	end
end

local function animate(now: number)
	for instance, pad in squashed do
		local base = pad.base
		if base == nil then
			continue
		end
		local progress = (now - pad.squashedAt) / SQUASH_TIME
		if progress >= 1 then
			pad.model:PivotTo(base)
			pad.base = nil
			squashed[instance] = nil
		else
			pad.model:PivotTo(base - Vector3.new(0, math.sin(progress * math.pi) * SQUASH_DEPTH, 0))
		end
	end
end

local function addTile(instance: Instance)
	if instance:IsA("Model") and tiles[instance] == nil then
		tiles[instance] = { model = instance, base = nil, steppedAt = -math.huge, fallen = false }
	end
end

local function removeTile(instance: Instance)
	tiles[instance] = nil
	falling[instance] = nil
end

local function duration(model: Model, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local function setHidden(model: Model, hidden: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- Le corps est-il à la place de la dalle ? Elle ne doit pas réapparaître dans le personnage.
local function isBlocked(slab: BasePart, base: CFrame, root: BasePart?): boolean
	if root == nil then
		return false
	end
	local offset = base:PointToObjectSpace(root.Position)
	return math.abs(offset.X) < slab.Size.X / 2 + 2
		and math.abs(offset.Z) < slab.Size.Z / 2 + 2
		and offset.Y < 2.5
		and offset.Y > -5
end

local function animateTiles(now: number, root: BasePart?)
	for instance, tile in falling do
		local base, slab = tile.base, tile.model.PrimaryPart
		if base == nil or slab == nil then
			continue
		end
		local delay = duration(tile.model, "Delay", DEFAULT_DELAY)
		local elapsed = now - tile.steppedAt
		if elapsed < delay then
			local strength = SHAKE_AMOUNT * (0.4 + elapsed / delay)
			tile.model:PivotTo(base * CFrame.new(math.sin(now * 61) * strength, 0, math.cos(now * 53) * strength))
			continue
		end
		local fallTime = elapsed - delay
		if not tile.fallen then
			tile.fallen = true
			slab.CanCollide = false
			local dust = slab:FindFirstChildOfClass("ParticleEmitter")
			if dust then
				dust:Emit(QualityManager.burstCount(DUST))
			end
		end
		if fallTime < FALL_TIME then
			tile.model:PivotTo(
				base
					* CFrame.new(0, -FALL_GRAVITY / 2 * fallTime * fallTime, 0)
					* CFrame.Angles(fallTime * 0.5, 0, fallTime * 0.3)
			)
		elseif fallTime < duration(tile.model, "Respawn", DEFAULT_RESPAWN) or isBlocked(slab, base, root) then
			setHidden(tile.model, true)
		else
			tile.model:PivotTo(base)
			setHidden(tile.model, false)
			slab.CanCollide = true
			tile.fallen = false
			tile.base = nil
			falling[instance] = nil
		end
	end
end

-- Les pieds sont-ils posés sur cette pièce ?
local function isStandingOn(part: BasePart, feet: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(feet)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X + EDGE_TOLERANCE
		and math.abs(offset.Z) <= half.Z + EDGE_TOLERANCE
		and math.abs(offset.Y - half.Y) <= FEET_TOLERANCE
end

local function step(deltaTime: number)
	local now = os.clock()
	animate(now)
	ParkourHazards.animate()
	ParkourPlatforms.animate()
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	animateTiles(now, if body and body:IsA("BasePart") then body else nil)
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	-- R6 : HipHeight vaut 0, les jambes (2 studs) portent le corps
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + legs, 0)
	ParkourHazards.touch(root, humanoid, feet) -- la lave brûle aussi en plein saut
	ParkourPlatforms.carry(root, humanoid, feet, deltaTime)
	if root.AssemblyLinearVelocity.Y > 5 then
		return -- en train de monter (saut ou rebond)
	end
	for instance, tile in nearbyTiles() do
		local slab = if tile.base == nil then tile.model.PrimaryPart else nil
		if slab and isStandingOn(slab, feet) then
			tile.base = tile.model:GetPivot()
			tile.steppedAt = now
			falling[instance] = tile
			SoundPlayer.play("TileCrumble", slab)
			local dust = slab:FindFirstChildOfClass("ParticleEmitter")
			if dust then
				dust:Emit(QualityManager.burstCount(WARNING_DUST))
			end
		end
	end
	if now - lastBounce < COOLDOWN then
		return
	end
	for _, pad in nearbyPads() do
		local cap = pad.model.PrimaryPart -- nil tant que le chapeau n'est pas arrivé (StreamingEnabled)
		if cap and isStandingOn(cap, feet) then
			lastBounce = now
			bounce(pad, cap, root, humanoid)
			return
		end
	end
end

function ParkourController.init() end

local function watch(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

function ParkourController.start()
	watch(Constants.TAGS.PARKOUR_BOUNCE, addPad, removePad)
	watch(Constants.TAGS.PARKOUR_CRUMBLE, addTile, removeTile)
	ParkourHazards.start()
	ParkourPlatforms.start()
	RunService.Heartbeat:Connect(step)
end

return ParkourController
