--!strict
-- EnemyRuntime : ennemis et boss d'une voie du champ de bataille (modèles voxel simples, déplacement, capacités des
-- boss, dégâts reçus, nettoyage). Commun aux deux modes. Les ennemis ne font qu'avancer vers la base : ils ne
-- ciblent ni n'attaquent jamais les monstres posés.
-- Modèles : une partie racine ancrée (déplacée en bloc par Workspace:BulkMoveTo) + décor soudé (boss).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)

type Lane = BattleTypes.Lane
type Enemy = BattleTypes.Enemy

local EnemyRuntime = {}

local folder: Instance? = nil
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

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
	label.Parent = billboard
	billboard.Parent = parent
	return label
end

local function frameAt(lane: Lane, progress: number, size: number): CFrame
	local position = lane.origin + lane.direction * progress + Vector3.new(0, size / 2, 0)
	return CFrame.lookAt(position, position + lane.direction)
end

local function labelText(enemy: Enemy): string
	local hp = math.max(0, math.ceil(enemy.hp))
	local marks = (if enemy.status.slowLeft > 0 then " ❄" else "")
		.. (if enemy.status.burnLeft > 0 then " 🔥" else "")
	if enemy.spec.boss then
		local family = BossConfig.get(enemy.spec.family)
		return `{if family then family.displayName else "Boss"}\n❤ {hp}{marks}`
	end
	return `❤ {hp}{marks}`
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

	local root: Part
	if spec.boss then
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
	else
		local kind = BattleConfig.ENEMY_KINDS[spec.kind] or BattleConfig.ENEMY_KINDS.Normal
		root = newPart("Body", Vector3.one * spec.size, rgb(kind.color), kind.neon)
		root.Anchored = true
		root.CFrame = cframe
		root.Parent = model
	end
	model.PrimaryPart = root

	local enemy: Enemy = {
		model = model,
		root = root,
		label = makeLabel(root, spec.size / 2 + (if spec.boss then 4 else 1.5), spec.boss),
		spec = spec,
		hp = spec.hp,
		maxHp = spec.hp,
		progress = start,
		alive = true,
		minionWave = minionWave or 1,
		abilityTimer = 0,
		abilityLeft = 0,
		status = MutationLogic.newStatus(),
	}
	if spec.boss then
		local family = BossConfig.get(spec.family) :: BossConfig.BossFamily
		enemy.abilityTimer = family.ability.every
	end
	enemy.label.Text = labelText(enemy)
	model.Parent = folder or Workspace
	table.insert(lane.enemies, enemy)
	return enemy
end

local function setShielded(enemy: Enemy, family: BossConfig.BossFamily, active: boolean)
	local kind = family.ability.kind
	if kind == "Armor" then
		enemy.root.Material = if active then Enum.Material.ForceField else Enum.Material.SmoothPlastic
	elseif kind == "Phase" then
		for _, part in enemy.model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Transparency = if active then 0.7 else 0
			end
		end
	elseif kind == "Rush" then
		enemy.root.Material = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- Capacité active d'un boss (armure, brume, charge) : affichée dans l'interface
function EnemyRuntime.isShielded(enemy: Enemy): boolean
	return enemy.abilityLeft > 0
end

-- Un boss intouchable (Phase) ne peut pas être ciblé
local function isTargetable(enemy: Enemy): boolean
	if not enemy.alive then
		return false
	end
	if enemy.spec.boss and enemy.abilityLeft > 0 then
		local family = BossConfig.get(enemy.spec.family)
		return not (family and family.ability.kind == "Phase")
	end
	return true
end

local function stepAbility(lane: Lane, enemy: Enemy, dt: number)
	local family = BossConfig.get(enemy.spec.family)
	if family == nil then
		return
	end
	local ability = family.ability
	if ability.kind == "Regen" then
		enemy.hp = math.min(enemy.maxHp, enemy.hp + enemy.maxHp * ability.amount * dt)
		enemy.label.Text = labelText(enemy)
		return
	end
	if enemy.abilityLeft > 0 then
		enemy.abilityLeft -= dt
		if enemy.abilityLeft <= 0 then
			enemy.abilityLeft = 0
			setShielded(enemy, family, false)
		end
		return
	end
	enemy.abilityTimer -= dt
	if enemy.abilityTimer > 0 then
		return
	end
	enemy.abilityTimer = ability.every
	if ability.kind == "Summon" then
		for i = 1, ability.count do
			if #lane.enemies >= BattleConfig.MAX_ENEMIES_PER_LANE then
				break
			end
			local spec = BattleDifficulty.enemy("Normal", enemy.minionWave)
			spec.hp = math.max(1, math.floor(spec.hp * ability.amount + 0.5))
			-- Sbires légèrement en avant du boss, en file
			EnemyRuntime.spawn(lane, spec, math.min(lane.length - 1, enemy.progress + enemy.spec.size / 2 + i * 2.5))
		end
	elseif ability.duration > 0 then
		enemy.abilityLeft = ability.duration
		setShielded(enemy, family, true)
	end
end

-- Résistance actuelle (armure de base + capacité Armor active)
local function currentArmor(enemy: Enemy): number
	local armor = enemy.spec.armor
	if enemy.spec.boss and enemy.abilityLeft > 0 then
		local family = BossConfig.get(enemy.spec.family)
		if family and family.ability.kind == "Armor" then
			armor += family.ability.amount
		end
	end
	return armor
end

local function currentSpeed(enemy: Enemy): number
	if enemy.spec.boss and enemy.abilityLeft > 0 then
		local family = BossConfig.get(enemy.spec.family)
		if family and family.ability.kind == "Rush" then
			return enemy.spec.speed * family.ability.amount
		end
	end
	return enemy.spec.speed
end

-- Avance les ennemis et applique les capacités des boss. Renvoie les ennemis qui ont atteint la ligne de défense
-- (déjà retirés de la voie et détruits).
function EnemyRuntime.move(lane: Lane, dt: number): { Enemy }
	local leaked = {}
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		if enemy.alive and enemy.spec.boss then
			stepAbility(lane, enemy, dt)
		end
	end
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		enemy.progress += currentSpeed(enemy) * MutationLogic.speedFactor(enemy.status, enemy.spec.boss) * dt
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

-- Candidats au ciblage des monstres posés (même ordre que lane.enemies)
function EnemyRuntime.candidates(lane: Lane): { BattleLogic.TargetCandidate }
	local list: { BattleLogic.TargetCandidate } = {}
	for index, enemy in lane.enemies do
		local position = lane.origin + lane.direction * enemy.progress
		list[index] = { x = position.X, z = position.Z, progress = enemy.progress, alive = isTargetable(enemy) }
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
			if enemy.hp <= 0 then
				enemy.alive = false
				table.insert(killed, enemy)
			else
				enemy.label.Text = labelText(enemy)
			end
		end
	end
	return killed
end

-- Inflige des dégâts (résistance appliquée, sauf mutation qui l'ignore) et l'effet de la mutation du monstre posé.
-- Renvoie vrai si l'ennemi meurt.
function EnemyRuntime.hit(enemy: Enemy, damage: number, mutation: string): boolean
	if not enemy.alive then
		return false
	end
	local armor = if MutationLogic.ignoresArmor(mutation) then 0 else currentArmor(enemy)
	local dealt = BattleLogic.applyArmor(damage, armor)
	enemy.hp -= dealt
	MutationLogic.applyHit(enemy.status, mutation, dealt)
	if enemy.hp <= 0 then
		enemy.alive = false
		return true
	end
	enemy.label.Text = labelText(enemy)
	return false
end

-- Retire de la voie les ennemis morts
function EnemyRuntime.sweep(lane: Lane)
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		if not enemy.alive then
			enemy.model:Destroy()
			table.remove(lane.enemies, i)
		end
	end
end

function EnemyRuntime.clear(lane: Lane)
	for _, enemy in lane.enemies do
		enemy.alive = false
		enemy.model:Destroy()
	end
	table.clear(lane.enemies)
	table.clear(lane.queue)
	lane.boss = nil
end

return EnemyRuntime
