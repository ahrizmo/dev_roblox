--!strict
-- EnemyRuntime : ennemis et boss d'une voie du champ de bataille (modèles voxel simples, déplacement, capacités des
-- boss, dégâts reçus, nettoyage). Commun aux deux modes. Les ennemis ne font qu'avancer vers la base : ils ne
-- ciblent ni n'attaquent jamais les monstres posés.
-- Modèles : une partie racine ancrée (déplacée en bloc par Workspace:BulkMoveTo) + décor soudé (boss), ou modèle voxel
-- de EnemyModelConfig (World/EnemyModelBuilder), animé par le client (EnemyVisualsController) grâce aux attributs
-- du Model : AbilityActive (capacité à durée en cours) et Pulse (compteur de capacités instantanées).
-- Règles des capacités : Modules/EnemyAbilities (pures, partagées avec le simulateur).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AttackShots = require(ReplicatedStorage.Shared.Modules.AttackShots)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EnemyAbilities = require(ReplicatedStorage.Shared.Modules.EnemyAbilities)
local EnemyModelBuilder = require(script.Parent.Parent.World.EnemyModelBuilder)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local ShortNumber = require(ReplicatedStorage.Shared.Modules.ShortNumber)

type Lane = BattleTypes.Lane
type Enemy = BattleTypes.Enemy

local ATTRIBUTES = Constants.ENEMY_ATTRIBUTES

local EnemyRuntime = {}

local folder: Instance? = nil
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

local KILL_REMOVE_DELAY = 0.1 -- secondes

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function newPart(name: string, size: Vector3, color: Color3, neon: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local function makeLabel(parent: BasePart, height: number, boss: boolean): TextLabel
	local billboard = Instance.new("BillboardGui")
	billboard.Size = if boss then UDim2.fromOffset(160, 40) else UDim2.fromOffset(80, 24)
	billboard.StudsOffset = Vector3.new(0, height, 0)
	billboard.MaxDistance = if boss then 250 else 150
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = billboard
	billboard.Parent = parent
	return label
end

local function frameAt(lane: Lane, progress: number, size: number): CFrame
	local position = lane.origin + lane.direction * progress + Vector3.new(0, size / 2, 0)
	return CFrame.lookAt(position, position + lane.direction)
end

local function labelText(enemy: Enemy): string
	local hp = ShortNumber.format(math.max(0, math.ceil(enemy.hp)))
	local marks = (if enemy.status.slowLeft > 0 then " :snow:" else "")
		.. (if enemy.status.burnLeft > 0 then " :fire:" else "")
	if enemy.spec.boss then
		local family = BossConfig.get(enemy.spec.family)
		return `{if family then family.displayName else "Boss"}\n:heart: {hp}{marks}`
	end
	return `{if enemy.spec.champion then ":star:" else ":heart:"} {hp}{marks}`
end

-- PV affichés au-dessus de l'ennemi et dans sa fiche (survol)
local function showHp(enemy: Enemy)
	enemy.label.Text = labelText(enemy)
	enemy.model:SetAttribute(ATTRIBUTES.HP, math.max(0, math.ceil(enemy.hp)))
end

function EnemyRuntime.setFolder(parent: Instance)
	folder = parent
end

-- Fait apparaître un ennemi sur la voie, à `progress` studs de l'apparition (0 par défaut).
function EnemyRuntime.spawn(lane: Lane, spec: BattleDifficulty.EnemySpec, progress: number?, minionWave: number?): Enemy
	local model = Instance.new("Model")
	model.Name = if spec.boss then `Boss_{spec.family}` else `Enemy_{spec.kind}`
	local start = progress or 0
	local cframe = frameAt(lane, start, spec.size)

	local modelId = if spec.boss
		then (BossConfig.get(spec.family) :: BossConfig.BossFamily).model
		else (BattleConfig.ENEMY_KINDS[spec.kind] or BattleConfig.ENEMY_KINDS.Normal).model
	local root: BasePart
	local body: BasePart
	if modelId then
		root, body = EnemyModelBuilder.build(model, modelId, spec.size, cframe)
	elseif spec.boss then
		local family = BossConfig.get(spec.family) :: BossConfig.BossFamily
		root = newPart("Body", Vector3.one * spec.size, rgb(family.color))
		root.Anchored = true
		root.CFrame = cframe
		root.Parent = model
		for index, def in family.parts do
			local part =
				newPart(`Deco{index}`, Vector3.new(def.size[1], def.size[2], def.size[3]), rgb(def.color), def.neon)
			part.Anchored = false
			part.Massless = true
			part.CFrame = cframe * CFrame.new(def.offset[1], def.offset[2], def.offset[3])
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			part.Parent = model
		end
		body = root
	else
		local kind = BattleConfig.ENEMY_KINDS[spec.kind] or BattleConfig.ENEMY_KINDS.Normal
		root = newPart("Body", Vector3.one * spec.size, rgb(kind.color), kind.neon)
		root.Anchored = true
		root.CFrame = cframe
		root.Parent = model
		body = root
	end
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(ATTRIBUTES.KIND, if spec.boss then spec.family else spec.kind)
	model:SetAttribute(ATTRIBUTES.SIZE, spec.size)
	model:SetAttribute(ATTRIBUTES.CHAMPION, spec.champion)
	model:SetAttribute(ATTRIBUTES.MAX_HP, spec.hp)
	model:SetAttribute(ATTRIBUTES.SPEED, spec.speed)
	model:SetAttribute(ATTRIBUTES.ARMOR, spec.armor)
	model:SetAttribute(ATTRIBUTES.DAMAGE, spec.damage)
	CollectionService:AddTag(model, Constants.TAGS.BATTLE_ENEMY)

	local enemy: Enemy = {
		model = model,
		root = root,
		body = body,
		label = makeLabel(root, spec.size / 2 + (if spec.boss then 4 else 1.5), spec.boss),
		spec = spec,
		hp = spec.hp,
		maxHp = spec.hp,
		progress = start,
		alive = true,
		minionWave = minionWave or 1,
		abilityTimer = 0,
		abilityLeft = 0,
		blocks = EnemyAbilities.shieldHits(spec),
		charges = EnemyAbilities.charges(spec),
		frenzied = false,
		status = MutationLogic.newStatus(),
		court = {},
		pulses = 0,
	}
	local ability = EnemyAbilities.of(spec)
	if ability then
		enemy.abilityTimer = ability.every
	end
	if enemy.blocks > 0 or EnemyAbilities.isShelled(enemy :: any) then
		model:SetAttribute(ATTRIBUTES.ABILITY_ACTIVE, true) -- bouclier levé, coque entière
	end
	showHp(enemy)
	model.Parent = folder or Workspace
	table.insert(lane.enemies, enemy)
	return enemy
end

-- Modèle à membres articulés (joints « Joint_<membre> » de EnemyModelBuilder)
local function hasLimbs(enemy: Enemy): boolean
	for _, child in enemy.root:GetChildren() do
		if string.sub(child.Name, 1, 6) == "Joint_" then
			return true
		end
	end
	return false
end

-- Capacité à durée qui commence ou finit : attribut pour les effets du client + aspect du corps
local function setActive(enemy: Enemy, kind: string, active: boolean)
	enemy.model:SetAttribute(ATTRIBUTES.ABILITY_ACTIVE, active)
	if hasLimbs(enemy) then
		return -- modèle à membres : tout l'effet est dessiné par le client
	end
	if kind == "Armor" then
		enemy.body.Material = if active then Enum.Material.ForceField else Enum.Material.SmoothPlastic
	elseif kind == "Phase" then
		for _, part in enemy.model:GetDescendants() do
			-- Le Root d'un modèle voxel reste invisible
			if part:IsA("BasePart") and (part ~= enemy.root or enemy.root == enemy.body) then
				part.Transparency = if active then 0.7 else 0
			end
		end
	elseif kind == "Rush" then
		enemy.body.Material = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- Capacité instantanée (onde de vie, sbires) : le client joue l'effet quand le compteur change
local function pulse(enemy: Enemy)
	enemy.pulses += 1
	enemy.model:SetAttribute(ATTRIBUTES.PULSE, enemy.pulses)
end

-- Montre au client une capacité à usage unique qui vient de se déclencher (EnemyAbilities.afterHurt)
local function showReaction(enemy: Enemy)
	local ability = EnemyAbilities.of(enemy.spec)
	if ability and enemy.charges == 0 and not enemy.frenzied and EnemyAbilities.isOneShot(ability) then
		enemy.frenzied = true
		setActive(enemy, ability.kind, true)
		pulse(enemy)
	end
end

-- Boss protégé par sa capacité (armure, brume, relevée) : affiché dans l'interface
function EnemyRuntime.isShielded(enemy: Enemy): boolean
	local kind = EnemyAbilities.activeKind(enemy :: any)
	return kind == "Armor"
		or kind == "Phase"
		or kind == "Revive"
		or enemy.blocks > 0
		or EnemyAbilities.isShelled(enemy :: any)
end

-- Fin de la cour royale : le roi absorbe les sujets encore en vie et regagne des PV
local function absorbCourt(lane: Lane, king: Enemy, ability: BattleConfig.EnemyAbility)
	local absorbed = 0
	for _, courtier in king.court do
		local index = table.find(lane.enemies, courtier)
		if courtier.alive and index then
			courtier.alive = false
			courtier.model:Destroy()
			table.remove(lane.enemies, index)
			absorbed += 1
		end
	end
	table.clear(king.court)
	if absorbed > 0 then
		EnemyAbilities.absorb(king :: any, absorbed, ability)
		showHp(king)
		pulse(king)
	end
end

local function stepAbility(lane: Lane, enemy: Enemy, dt: number)
	local ability = EnemyAbilities.of(enemy.spec)
	if ability == nil then
		return
	end
	if ability.kind == "Regen" then
		enemy.hp = math.min(enemy.maxHp, enemy.hp + enemy.maxHp * ability.amount * dt)
		showHp(enemy)
		return
	end
	if enemy.abilityLeft > 0 then
		enemy.abilityLeft = math.max(0, enemy.abilityLeft - dt)
		if enemy.abilityLeft == 0 then
			setActive(enemy, ability.kind, false)
			if ability.kind == "Court" then
				absorbCourt(lane, enemy, ability)
			end
		end
		return
	end
	if ability.kind == "Frenzy" then
		local frenzied = EnemyAbilities.isFrenzied(enemy :: any)
		if frenzied ~= enemy.frenzied then
			enemy.frenzied = frenzied
			setActive(enemy, ability.kind, frenzied)
		end
		return
	end
	if ability.kind == "Shell" then
		if not enemy.frenzied and not EnemyAbilities.isShelled(enemy :: any) then
			enemy.frenzied = true
			setActive(enemy, ability.kind, false) -- la coque éclate
		end
		return
	end
	if ability.every <= 0 then
		return -- capacité passive (Split, Guard, Poison, Block, Explode, Haste) ou à usage unique
	end
	enemy.abilityTimer -= dt
	if enemy.abilityTimer > 0 then
		return
	end
	enemy.abilityTimer = ability.every
	if ability.kind == "Heal" then
		if EnemyAbilities.heal(enemy :: any, lane.enemies :: any, ability) > 0 then
			for _, other in lane.enemies do
				showHp(other)
			end
			pulse(enemy)
		end
		return
	end
	if EnemyAbilities.isCall(ability) then
		for i = 1, ability.count do
			if #lane.enemies >= BattleConfig.MAX_ENEMIES_PER_LANE then
				break
			end
			local spec = if ability.kind == "Court"
				then EnemyAbilities.courtier(enemy :: any, ability)
				else EnemyAbilities.minion(ability, enemy.minionWave, enemy.spec.hpScale)
			-- Sbires légèrement en avant, en file
			local minion = EnemyRuntime.spawn(lane, spec, EnemyAbilities.minionProgress(enemy :: any, i, lane.length))
			if ability.kind == "Court" then
				table.insert(enemy.court, minion)
			end
		end
		pulse(enemy)
	end
	if ability.duration > 0 and not EnemyAbilities.isOneShot(ability) then
		enemy.abilityLeft = ability.duration
		setActive(enemy, ability.kind, true)
	end
end

-- Avance les ennemis et applique leurs capacités. Renvoie les ennemis qui ont atteint la ligne de défense
-- (déjà retirés de la voie et détruits).
function EnemyRuntime.move(lane: Lane, dt: number): { Enemy }
	local leaked = {}
	-- Copie : une capacité peut ajouter (sbires) ou retirer (absorption) des ennemis
	for _, enemy in table.clone(lane.enemies) do
		if enemy.alive then
			stepAbility(lane, enemy, dt)
		end
	end
	local sources = EnemyAbilities.hasteSources(lane.enemies :: any)
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		enemy.progress += EnemyAbilities.speed(enemy :: any, sources) * MutationLogic.speedFactor(
			enemy.status,
			enemy.spec.boss
		) * dt
		if enemy.progress >= lane.length then
			enemy.alive = false
			enemy.model:Destroy()
			table.remove(lane.enemies, i)
			table.insert(leaked, enemy)
		else
			table.insert(movedParts, enemy.root)
			table.insert(movedFrames, frameAt(lane, enemy.progress, enemy.spec.size))
		end
	end
	return leaked
end

-- Déplace en une fois toutes les parties avancées pendant cette frame (toutes voies confondues)
function EnemyRuntime.flush()
	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.clear(movedParts)
	table.clear(movedFrames)
end

-- Candidats au ciblage des monstres posés (même ordre que lane.enemies) ; les ennemis que les coups en vol vont
-- éliminer sont écartés
function EnemyRuntime.candidates(lane: Lane): { BattleLogic.TargetCandidate }
	local list: { BattleLogic.TargetCandidate } = {}
	for index, enemy in lane.enemies do
		local position = lane.origin + lane.direction * enemy.progress
		list[index] = {
			x = position.X,
			z = position.Z,
			progress = enemy.progress,
			alive = EnemyAbilities.isTargetable(enemy :: any) and not AttackShots.isDoomed(lane.shots, enemy :: any),
		}
	end
	return list
end

-- Fait avancer les effets des mutations (ralentissement, brûlure). Renvoie les ennemis tués par la brûlure.
function EnemyRuntime.stepStatus(lane: Lane, dt: number): { Enemy }
	local killed = {}
	for _, enemy in lane.enemies do
		local status = enemy.status
		if enemy.alive and (status.slowLeft > 0 or status.burnLeft > 0) then
			enemy.hp -= MutationLogic.stepStatus(status, dt)
			if EnemyAbilities.afterHurt(enemy :: any) then
				table.insert(killed, enemy)
			else
				showReaction(enemy)
				showHp(enemy)
			end
		end
	end
	return killed
end

-- Inflige des dégâts (résistance appliquée, sauf mutation qui l'ignore) et l'effet de la mutation du monstre posé.
-- Renvoie vrai si l'ennemi meurt.
function EnemyRuntime.hit(lane: Lane, enemy: Enemy, damage: number, mutation: string): boolean
	if not enemy.alive then
		return false
	end
	local dealt = damage
	if not MutationLogic.ignoresArmor(mutation) then
		local shielded = enemy.blocks > 0
		dealt = BattleLogic.applyArmor(damage, EnemyAbilities.armor(enemy :: any, lane.enemies :: any))
			* EnemyAbilities.blockHit(enemy :: any)
		if shielded and enemy.blocks == 0 then
			setActive(enemy, "Block", false) -- le bouclier se brise
		end
	end
	enemy.hp -= dealt
	MutationLogic.applyHit(enemy.status, mutation, dealt)
	if EnemyAbilities.afterHurt(enemy :: any) then
		return true
	end
	showReaction(enemy)
	showHp(enemy)
	return false
end

-- Explosions des ennemis tués pendant cette frame ; leurs victimes sont ajoutées à `killed`
function EnemyRuntime.detonate(lane: Lane, killed: { Enemy })
	if EnemyAbilities.detonate(killed :: any, lane.enemies :: any) then
		for _, enemy in lane.enemies do
			if enemy.alive then
				showReaction(enemy)
				showHp(enemy)
			end
		end
	end
end

-- Retire de la voie les ennemis morts ; un slime qui se divise (Split) laisse ses morceaux sur place
function EnemyRuntime.sweep(lane: Lane)
	local dead: { Enemy } = {}
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		if not enemy.alive then
			if enemy.hp <= 0 then
				-- Tué, pas passé : le client joue le son de mort. Retrait différé, sinon l'attribut n'est jamais répliqué.
				enemy.model:SetAttribute(ATTRIBUTES.HP, 0)
				task.delay(KILL_REMOVE_DELAY, enemy.model.Destroy, enemy.model)
			else
				enemy.model:Destroy()
			end
			table.remove(lane.enemies, i)
			table.insert(dead, enemy)
		end
	end
	for _, enemy in dead do
		local pieces = EnemyAbilities.split(enemy :: any)
		for i, spec in pieces do
			if #lane.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
				EnemyRuntime.spawn(lane, spec, EnemyAbilities.splitProgress(enemy :: any, i, #pieces, lane.length))
			end
		end
	end
end

local function showPoison(lane: Lane)
	local active = lane.poison.left > 0
	if (lane.base:GetAttribute(ATTRIBUTES.POISONED) == true) ~= active then
		lane.base:SetAttribute(ATTRIBUTES.POISONED, active)
	end
end

-- Un ennemi a atteint la base : poison éventuel. Renvoie vrai si la base vient d'être empoisonnée.
function EnemyRuntime.leaked(lane: Lane, enemy: Enemy): boolean
	local fresh = lane.poison.left <= 0
	local applied = EnemyAbilities.applyLeak(lane.poison, enemy.spec)
	showPoison(lane)
	return applied and fresh
end

-- PV perdus par la base à cause du poison pendant `dt`
function EnemyRuntime.stepPoison(lane: Lane, dt: number): number
	local damage = EnemyAbilities.stepPoison(lane.poison, dt)
	showPoison(lane)
	return damage
end

function EnemyRuntime.clear(lane: Lane)
	for _, enemy in lane.enemies do
		enemy.alive = false
		enemy.model:Destroy()
	end
	table.clear(lane.enemies)
	table.clear(lane.shots)
	table.clear(lane.queue)
	lane.boss = nil
	lane.poison = EnemyAbilities.newPoison()
	showPoison(lane)
end

return EnemyRuntime
