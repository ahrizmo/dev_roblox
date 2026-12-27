--!strict
-- EnemyVisualsController : ennemis en modèles voxel (slimes, gobelins, Gelés, Cendreux, Garde des nuées, Échos) du champ de bataille (Models tagués BattleEnemy), animés localement.
-- - Mouvement : bonds, glissade ou pas lourds, en écrivant le Transform du joint « BodyJoint » (le serveur ne déplace
--   que le Root). Modèles à membres : démarche complète (Modules/EnemyGait) sur les joints « Joint_<membre> », au rythme de la
--   distance réellement parcourue.
-- - Capacités, d'après les attributs écrits par le serveur (Constants.ENEMY_ATTRIBUTES) : ruée (penché en avant,
--   éclats), rempart (bande au sol = zone réellement protégée), onde de vie, cour royale et absorption, division et
--   mort (éclats de gelée), venin (bulles vertes sur la base) ; bouclier qui se brise, mèche et explosion du
--   bombardier, transe du chaman (bande violette = zone réelle), rage du coureur, appel aux armes du chef ; coque de
--   glace qui éclate (Coque-givre), armure du Colosse du blizzard ; ennemi à terre qui se relève, bond,
--   retour en arrière (traînée), corps qui se dissout dans la brume.
-- Purement visuel : aucun remote. Rien au-delà de la distance d'animation ; moins d'éclats en effets réduits.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AshenModelConfig = require(ReplicatedStorage.Shared.Config.AshenModelConfig)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleFx = require(script.Parent.Parent.Effects.BattleFx)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EchoModelConfig = require(ReplicatedStorage.Shared.Config.EchoModelConfig)
local EnemyGait = require(ReplicatedStorage.Shared.Modules.EnemyGait)
local EnemyModelConfig = require(ReplicatedStorage.Shared.Config.EnemyModelConfig)
local FrozenModelConfig = require(ReplicatedStorage.Shared.Config.FrozenModelConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local SkyGuardModelConfig = require(ReplicatedStorage.Shared.Config.SkyGuardModelConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

local ATTRIBUTES = Constants.ENEMY_ATTRIBUTES
local HEAL_COLOR = Color3.fromRGB(240, 112, 232)
local POISON_COLOR = Color3.fromRGB(154, 224, 60)
local GUARD_COLOR = Color3.fromRGB(70, 140, 255)
local HASTE_COLOR = Color3.fromRGB(180, 92, 255)
local SPARK_COLOR = Color3.fromRGB(255, 170, 60)
local IRON_COLOR = Color3.fromRGB(150, 150, 160)
local ICE_COLOR = Color3.fromRGB(200, 244, 250)
local GOLD = Color3.fromRGB(255, 204, 80)
local ROAD_WIDTH = 10
local PHASE_TRANSPARENCY = 0.7
-- Étincelles au-dessus d'un ennemi qui va exploser : point du modèle (part de sa taille, depuis son centre)
local FUSES: { [string]: Vector3 } = {
	GoblinBomber = Vector3.new(-0.175, 0.45, 0.29),
	Cauldroner = Vector3.new(0, 0.34, 0.3),
}
local POISON_INTERVAL = 0.3

type Tracked = {
	model: Model,
	root: BasePart?,
	joint: Motor6D?,
	size: number,
	style: string,
	modelId: string,
	color: Color3,
	boss: boolean,
	champion: boolean, -- ennemi renforcé du mode Infini : éclats dorés
	ability: BattleConfig.EnemyAbility?,
	phase: number, -- décalage de l'animation (les slimes ne bondissent pas tous ensemble)
	lean: number, -- inclinaison actuelle (lissée)
	lastPosition: Vector3?,
	guardZone: BasePart?, -- zone de Rempart ou de Transe
	limbs: { [string]: Motor6D },
	cycle: number, -- pas doubles déjà faits
	connections: { RBXScriptConnection },
}

local EnemyVisualsController = {}

local tracked: { [Model]: Tracked } = {}
local random = Random.new()
local poisonTimer = 0

local function groundOf(entry: Tracked, position: Vector3): Vector3
	return position - Vector3.new(0, entry.size / 2, 0)
end

local function onPulse(entry: Tracked)
	local root, ability = entry.root, entry.ability
	if root == nil or ability == nil then
		return
	end
	if ability.kind == "Heal" then
		BattleFx.wave(groundOf(entry, root.Position), HEAL_COLOR, ability.radius or 8)
		BattleFx.burst(root.Position, HEAL_COLOR, 8, entry.size * 0.12, 10)
	elseif ability.kind == "Revive" or ability.kind == "Rewind" then
		BattleFx.wave(groundOf(entry, root.Position), entry.color, entry.size)
		BattleFx.burst(root.Position, entry.color, 12, entry.size * 0.1, 12)
	elseif ability.kind == "Rally" then
		BattleFx.wave(groundOf(entry, root.Position), entry.color, ability.radius or 12)
		BattleFx.burst(root.Position + Vector3.new(0, entry.size * 0.5, 0), entry.color, 12, 0.5, 16)
	elseif ability.kind == "Court" then
		BattleFx.wave(groundOf(entry, root.Position), entry.color, entry.size * 1.6)
		BattleFx.burst(root.Position + Vector3.new(0, entry.size * 0.45, 0), GOLD, 14, 0.5, 16)
	else
		BattleFx.burst(root.Position, entry.color, 10, entry.size * 0.12, 14)
	end
end

-- Le bouclier (Block) ou la coque (Shell) casse : ses pièces disparaissent dans une gerbe de bois et de fer, ou de glace
local function breakShield(entry: Tracked)
	for _, part in entry.model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute(Constants.SHIELD_PART) == true then
			part.LocalTransparencyModifier = 1
		end
	end
	local root = entry.root
	if root and entry.ability and entry.ability.kind == "Shell" then
		BattleFx.burst(root.Position, entry.color, 14, entry.size * 0.12, 18)
		BattleFx.burst(root.Position, ICE_COLOR, 10, entry.size * 0.08, 22)
		SoundPlayer.play("IceBreak", root)
	elseif root then
		local front = root.Position + root.CFrame.LookVector * entry.size * 0.4
		local wood = string.find(entry.modelId, "^Goblin") ~= nil
		BattleFx.burst(front, if wood then Color3.fromRGB(122, 74, 44) else entry.color, 9, entry.size * 0.07, 14)
		BattleFx.burst(front, IRON_COLOR, 6, entry.size * 0.06, 16)
		SoundPlayer.play("ShieldBreak", front)
	end
end

local function isShieldBroken(entry: Tracked): boolean
	local ability = entry.ability
	return ability ~= nil
		and (ability.kind == "Block" or ability.kind == "Shell")
		and entry.model:GetAttribute(ATTRIBUTES.ABILITY_ACTIVE) ~= true
end

-- Brume (Phase) : corps presque transparent. Les modèles sans membres sont changés par le serveur.
local function showPhase(entry: Tracked)
	local ability = entry.ability
	if ability == nil or ability.kind ~= "Phase" or EnemyGait.STRIDE[entry.style] == nil then
		return
	end
	local active = entry.model:GetAttribute(ATTRIBUTES.ABILITY_ACTIVE) == true
	for _, part in entry.model:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if active then PHASE_TRANSPARENCY else 0
		end
	end
end

local function track(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local id = instance:GetAttribute(ATTRIBUTES.KIND)
	local size = instance:GetAttribute(ATTRIBUTES.SIZE)
	if typeof(id) ~= "string" or typeof(size) ~= "number" then
		return
	end
	local family = BossConfig.get(id)
	local kind = BattleConfig.ENEMY_KINDS[id]
	local modelId = if family then family.model elseif kind then kind.model else nil
	local def = if modelId then EnemyModelConfig.get(modelId) else nil
	if def == nil then
		return
	end
	local entry: Tracked = {
		model = instance,
		root = nil,
		joint = nil,
		size = size,
		style = def.style,
		modelId = modelId :: string,
		color = Color3.fromHex(def.splash),
		boss = family ~= nil,
		champion = instance:GetAttribute(ATTRIBUTES.CHAMPION) == true,
		ability = if family then family.ability elseif kind then kind.ability else nil,
		phase = random:NextNumber(),
		lean = 0,
		lastPosition = nil,
		guardZone = nil,
		limbs = {},
		cycle = random:NextNumber(),
		connections = {},
	}
	tracked[instance] = entry
	table.insert(
		entry.connections,
		instance:GetAttributeChangedSignal(ATTRIBUTES.PULSE):Connect(function()
			onPulse(entry)
		end)
	)
	table.insert(
		entry.connections,
		instance:GetAttributeChangedSignal(ATTRIBUTES.ABILITY_ACTIVE):Connect(function()
			if entry.root and isShieldBroken(entry) then
				breakShield(entry)
			end
			showPhase(entry)
		end)
	)
end

local function deathSound(boss: boolean, modelId: string?): SoundConfig.SoundName
	if boss then
		return "BossDeath"
	elseif modelId == nil then
		return "EnemyDeath"
	end
	if FrozenModelConfig.MODELS[modelId] or EchoModelConfig.MODELS[modelId] then
		return "FrozenDeath" -- glace, pierre et cristal
	elseif AshenModelConfig.MODELS[modelId] or SkyGuardModelConfig.MODELS[modelId] then
		return "EnemyDeath"
	end
	return if string.find(modelId, "^Goblin") then "GoblinDeath" else "SlimeDeath"
end

local function untrack(instance: Instance)
	-- Son réservé aux ennemis tués : 0 PV écrit par le serveur (absorbé, passé ou voie vidée = PV restants)
	local killed = instance:GetAttribute(ATTRIBUTES.HP) == 0
	local entry = tracked[instance :: Model]
	if entry == nil then
		-- Ennemi sans modèle animé (vagues tardives, mode Infini) : seulement le son
		local kind = instance:GetAttribute(ATTRIBUTES.KIND)
		if killed and instance:IsA("Model") and typeof(kind) == "string" then
			SoundPlayer.play(deathSound(BossConfig.get(kind) ~= nil, nil), instance:GetPivot().Position)
		end
		return
	end
	tracked[instance :: Model] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	if entry.guardZone then
		entry.guardZone:Destroy()
	end
	-- Éclaté (ou absorbé, ou passé) : gerbe de gelée à sa dernière position
	local position = entry.lastPosition
	if position and killed then
		SoundPlayer.play(deathSound(entry.boss, entry.modelId), position)
	end
	local ability = entry.ability
	if position and ability and ability.kind == "Explode" then
		-- Bombardier : boule de feu, onde à la portée réelle de l'explosion
		BattleFx.blast(position, ability.radius or 8)
		if killed then
			SoundPlayer.play("Explosion", position)
		end
		BattleFx.wave(groundOf(entry, position), SPARK_COLOR, ability.radius or 8)
		BattleFx.burst(position, SPARK_COLOR, 14, entry.size * 0.14, 24)
	elseif position then
		BattleFx.burst(position, entry.color, if entry.size > 5 then 24 else 7, entry.size * 0.14, 16)
	end
end

local function updateGuardZone(entry: Tracked, root: BasePart, radius: number, color: Color3)
	local zone = entry.guardZone
	if zone == nil then
		local part = Instance.new("Part")
		part.Name = "GuardZone"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = color
		part.Transparency = 0.82
		part.Size = Vector3.new(ROAD_WIDTH, 0.1, radius * 2)
		part.Parent = Workspace
		entry.guardZone = part
		zone = part
	end
	(zone :: BasePart).CFrame = root.CFrame * CFrame.new(0, -entry.size / 2 + 0.12, 0)
end

local function animate(entry: Tracked, now: number, dt: number)
	local root = entry.root
	local joint = entry.joint
	if root == nil or joint == nil then
		-- Le contenu du modèle peut arriver après lui (streaming)
		local foundRoot = entry.model:FindFirstChild("Root")
		local foundJoint = foundRoot and foundRoot:FindFirstChild("BodyJoint")
		if
			foundRoot
			and foundRoot:IsA("BasePart")
			and foundJoint
			and foundJoint:IsA("Motor6D")
			and foundJoint.Part1
		then
			entry.root = foundRoot
			entry.joint = foundJoint
			showPhase(entry)
			if isShieldBroken(entry) then
				breakShield(entry)
			end
		end
		return
	end
	local previous = entry.lastPosition
	entry.lastPosition = root.Position
	local ability = entry.ability
	local active = entry.model:GetAttribute(ATTRIBUTES.ABILITY_ACTIVE) == true
	local stride = EnemyGait.STRIDE[entry.style]
	local rushing = active
		and ability ~= nil
		and (ability.kind == "Rush" or ability.kind == "Frenzy" or ability.kind == "Leap")
	local rallying = active and ability ~= nil and ability.kind == "Rally"
	-- Armure du Colosse (bras croisés) ; Coque-givre sorti de sa glace (il court)
	local armored = active and stride ~= nil and ability ~= nil and ability.kind == "Armor"
	local freed = ability ~= nil and ability.kind == "Shell" and not active
	-- À terre avant de se relever, ou figé par un retour en arrière
	local stunned = active and ability ~= nil and (ability.kind == "Revive" or ability.kind == "Rewind")
	entry.lean += ((if rushing or rallying or armored or freed or stunned then 1 else 0) - entry.lean) * math.min(
		1,
		dt * 10
	)

	local lift, pitch, roll = 0, 0, 0
	if stride then
		local moved = if previous then (root.Position - previous).Magnitude else 0
		if moved < entry.size then -- au-delà : téléportation, pas un pas
			entry.cycle += moved / (entry.size * stride)
		elseif previous and ability and ability.kind == "Rewind" then
			for i = 0, 5 do -- traînée du retour en arrière
				BattleFx.burst(previous:Lerp(root.Position, i / 5), entry.color, 2, entry.size * 0.1, 3)
			end
		end
		local pose = EnemyGait.pose(entry.style, entry.cycle, now + entry.phase * 6, entry.lean)
		local b = pose.body
		joint.Transform = CFrame.new(0, pose.lift * entry.size, 0) * CFrame.Angles(b[1], b[2], b[3])
		for name, angles in pose.limbs do
			local limb = entry.limbs[name]
			if limb == nil or limb.Parent == nil then
				local found = root:FindFirstChild(`Joint_{name}`)
				if found and found:IsA("Motor6D") then
					limb = found
					entry.limbs[name] = found
				end
			end
			if limb then
				limb.Transform = CFrame.Angles(angles[1], angles[2], angles[3])
			end
		end
	elseif entry.style == "Hop" then
		-- Un bond : montée et chute, puis un court contact avec le sol
		local t = (now * (if entry.size > 5 then 1.1 else 1.8) + entry.phase) % 1
		local air = math.max(0, math.sin(t * math.pi * 1.25))
		lift = air * entry.size * 0.22
		pitch = math.cos(t * math.pi * 1.25) * 0.14 * math.sign(air)
	elseif entry.style == "Glide" then
		lift = math.abs(math.sin(now * 9 + entry.phase * 6)) * entry.size * 0.04
		roll = math.sin(now * 9 + entry.phase * 6) * 0.07
	else
		local s = math.sin(now * 3.2 + entry.phase * 6)
		lift = math.abs(s) * entry.size * 0.035
		roll = s * 0.05
	end
	if stride == nil then
		-- Avant = -Z : un angle X négatif penche en avant
		joint.Transform = CFrame.new(0, lift, 0) * CFrame.Angles(pitch - entry.lean * 0.2, 0, roll)
	end

	if (rushing or freed) and random:NextNumber() < dt * (if rushing then 14 else 5) then
		BattleFx.burst(root.Position + root.CFrame.LookVector * -entry.size * 0.8, entry.color, 1, entry.size * 0.12, 5)
	end
	if ability and ability.radius then
		if ability.kind == "Guard" then
			updateGuardZone(entry, root, ability.radius, GUARD_COLOR)
		elseif ability.kind == "Haste" or rallying then
			updateGuardZone(entry, root, ability.radius, if rallying then entry.color else HASTE_COLOR)
		elseif entry.guardZone then
			entry.guardZone:Destroy() -- appel aux armes terminé
			entry.guardZone = nil
		end
	end
	if entry.champion and random:NextNumber() < dt * 6 then
		BattleFx.burst(root.Position + Vector3.new(0, entry.size * 0.35, 0), GOLD, 1, entry.size * 0.07, 6)
	end
	local fuse = FUSES[entry.modelId]
	if fuse and random:NextNumber() < dt * 5 then
		local tip = root.CFrame * CFrame.new(fuse * entry.size)
		BattleFx.burst(tip.Position, SPARK_COLOR, 1, entry.size * 0.03, 4)
	end
end

local function onRenderStep(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local origin, limit = camera.CFrame.Position, QualityManager.getAnimationDistance()
	local now = os.clock()
	for _, entry in tracked do
		local root = entry.root
		if root == nil or (root.Position - origin).Magnitude <= limit then
			animate(entry, now, dt)
		else
			entry.lastPosition = nil -- trop loin : pas de gerbe à sa disparition
			if entry.guardZone then
				entry.guardZone:Destroy()
				entry.guardZone = nil
			end
		end
	end

	poisonTimer -= dt
	if poisonTimer <= 0 then
		poisonTimer = POISON_INTERVAL
		for _, base in CollectionService:GetTagged(Constants.TAGS.LANE_BASE) do
			if base:IsA("BasePart") and base:GetAttribute(ATTRIBUTES.POISONED) == true then
				BattleFx.bubble(base, POISON_COLOR)
			end
		end
	end
end

function EnemyVisualsController.init() end

function EnemyVisualsController.start()
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.BATTLE_ENEMY):Connect(track)
	CollectionService:GetInstanceRemovedSignal(Constants.TAGS.BATTLE_ENEMY):Connect(untrack)
	for _, instance in CollectionService:GetTagged(Constants.TAGS.BATTLE_ENEMY) do
		track(instance)
	end
	RunService.RenderStepped:Connect(onRenderStep)
end

return EnemyVisualsController
