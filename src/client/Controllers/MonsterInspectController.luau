--!strict
-- MonsterInspectController : fiche de stats d'un monstre du champ de bataille sous le curseur (tous les joueurs voient
-- les fiches de toutes les voies). Souris : survol ; tactile : toucher le monstre (fiche affichée quelques secondes).
-- Lecture seule : attributs écrits par le serveur (ENEMY_ATTRIBUTES, DEFENDER_LEVEL) et formules partagées
-- (BattleLogic.defenderStats), donc mêmes valeurs que le combat. Aucun remote.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local ExclusiveMonsterConfig = require(ReplicatedStorage.Shared.Config.ExclusiveMonsterConfig)
local MonsterCard = require(script.Parent.Parent.UI.MonsterCard)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RayBox = require(ReplicatedStorage.Shared.Modules.RayBox)
local ShortNumber = require(ReplicatedStorage.Shared.Modules.ShortNumber)

local ATTRIBUTES = Constants.ENEMY_ATTRIBUTES
local MAX_DISTANCE = 300
local REFRESH = 0.08 -- secondes entre deux recherches du monstre désigné (et mises à jour des PV)
local TOUCH_DURATION = 4 -- secondes d'affichage après un toucher
local AIM_MARGIN = 0.6 -- studs ajoutés autour du monstre : visée plus facile
local ENEMY_COLOR = Color3.fromRGB(255, 96, 96)
local BOSS_COLOR = Color3.fromRGB(196, 110, 255)

local MonsterInspectController = {}

local playerGui: PlayerGui
local highlight: Highlight
local target: Model? = nil
local touchPoint: Vector2? = nil
local touchUntil = 0
local timer = 0

local function numberOf(model: Model, name: string): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function decimal(value: number): string
	if value >= 1000 then
		return ShortNumber.format(value)
	end
	return (string.gsub(string.format("%.1f", value), "%.0$", ""))
end

local function enemyContent(model: Model): MonsterCard.Content?
	local id = model:GetAttribute(ATTRIBUTES.KIND)
	if typeof(id) ~= "string" then
		return nil
	end
	local family = BossConfig.get(id)
	local kind = BattleConfig.ENEMY_KINDS[id]
	if family == nil and kind == nil then
		return nil
	end
	local ability = if family then family.ability else kind.ability
	local damage = numberOf(model, ATTRIBUTES.DAMAGE)
	local champion = model:GetAttribute(ATTRIBUTES.CHAMPION) == true
	return {
		title = if family then family.displayName else kind.displayName,
		subtitle = if family then ":crown: Enemy boss" elseif champion then ":star: Champion" else "Enemy",
		color = if family then BOSS_COLOR else ENEMY_COLOR,
		hp = { current = numberOf(model, ATTRIBUTES.HP), max = numberOf(model, ATTRIBUTES.MAX_HP) },
		rows = {
			{ label = ":boot: Speed", value = decimal(numberOf(model, ATTRIBUTES.SPEED)) },
			{ label = ":shield: Armor", value = `{math.floor(numberOf(model, ATTRIBUTES.ARMOR) * 100 + 0.5)}%` },
			{ label = ":castle: Base damage", value = if family then "Destruction" else tostring(damage) },
		},
		note = if ability then `:sparkle: {ability.text}` else "",
	}
end

local function defenderContent(model: Model): MonsterCard.Content?
	local id = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local def = if typeof(id) == "string" then MonsterConfig.get(id) else nil
	if def == nil then
		return nil
	end
	local level = math.max(1, numberOf(model, Constants.DEFENDER_LEVEL))
	local rank = math.max(1, numberOf(model, Constants.DEFENDER_RANK))
	local mutation = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local info = MutationLogic.get(mutation)
	local stats = BattleLogic.defenderStats(def.rarity, level, if info then info.id else "", rank)
	local rarity = RarityConfig.get(def.rarity)
	local power = ExclusiveMonsterConfig.POWER[def.id]
	if power then
		stats = {
			damage = numberOf(model, Constants.DEFENDER_STATS.DAMAGE),
			range = numberOf(model, Constants.DEFENDER_STATS.RANGE),
			cooldown = math.max(0.01, numberOf(model, Constants.DEFENDER_STATS.COOLDOWN)),
		}
	end
	local area = AttackConfig.areaOf(def.id)
	return {
		title = def.displayName .. (if info then ` {info.displayName}` else ""),
		subtitle = if power
			then `{rarity.displayName} · {power * 100}% of its owner's best monster`
			else `{rarity.displayName} · level {level} · power ×{BattleLogic.zoneMultiplier(rank)}`,
		color = rarity.color,
		hp = nil,
		rows = {
			{ label = ":swords: Damage", value = decimal(stats.damage) },
			{ label = ":clock: Cooldown", value = `{string.format("%.2f", stats.cooldown)}s` },
			{ label = ":blast: Damage / s", value = decimal(stats.damage / stats.cooldown) },
			{ label = ":target: Range", value = decimal(stats.range) },
			{
				label = ":portal: Area damage",
				value = if area > 0
					then `{math.floor(AttackConfig.AREA_SHARE * 100 + 0.5)}% within {area} studs`
					else "No",
			},
		},
		note = if info then `{info.icon} Mutation: {info.effectText}` else "",
	}
end

-- Monstre le plus proche sous le point de l'écran (pixels du viewport), sans tenir compte des collisions
local function pick(camera: Camera, point: Vector2): Model?
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local best: Model? = nil
	local bestDistance = MAX_DISTANCE
	for _, tag in { Constants.TAGS.BATTLE_ENEMY, Constants.TAGS.BATTLE_DEFENDER } do
		for _, instance in CollectionService:GetTagged(tag) do
			local root = if instance:IsA("Model") then instance.PrimaryPart else nil
			if root and root:IsDescendantOf(Workspace) then
				local origin = root.CFrame:PointToObjectSpace(ray.Origin)
				local direction = root.CFrame:VectorToObjectSpace(ray.Direction)
				local half = root.Size / 2 + Vector3.one * AIM_MARGIN
				local distance = RayBox.hit(
					{ origin.X, origin.Y, origin.Z },
					{ direction.X, direction.Y, direction.Z },
					{ half.X, half.Y, half.Z }
				)
				if distance and distance < bestDistance then
					best = instance :: Model
					bestDistance = distance
				end
			end
		end
	end
	return best
end

-- Vrai si un élément visible de l'interface (fenêtre, bouton, bandeau) est sous le point
local function overInterface(point: Vector2, inset: Vector2): boolean
	for _, object in playerGui:GetGuiObjectsAtPosition(point.X - inset.X, point.Y - inset.Y) do
		if object.BackgroundTransparency < 1 and not object:FindFirstAncestor("MonsterCard") then
			return true
		end
	end
	return false
end

local function contentOf(model: Model): MonsterCard.Content?
	if CollectionService:HasTag(model, Constants.TAGS.BATTLE_ENEMY) then
		return enemyContent(model)
	end
	return defenderContent(model)
end

local function setTarget(model: Model?)
	local content = if model then contentOf(model) else nil
	if model == nil or content == nil then
		target = nil
		highlight.Enabled = false
		highlight.Adornee = nil
		MonsterCard.hide()
		return
	end
	target = model
	highlight.Adornee = model
	highlight.OutlineColor = content.color
	highlight.Enabled = true
	MonsterCard.show(content)
end

local function onRenderStep(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	timer -= dt
	local point = touchPoint
	if point then
		-- Tactile : la fiche reste sur le monstre touché, puis s'efface
		if timer <= 0 then
			timer = REFRESH
			local current = target
			if os.clock() > touchUntil or current == nil or current.Parent == nil then
				touchPoint = nil
				setTarget(nil)
				return
			end
			setTarget(current) -- PV à jour
		end
		MonsterCard.moveTo(point)
		return
	end
	if not UserInputService.MouseEnabled then
		return
	end
	local mouse = UserInputService:GetMouseLocation()
	if timer <= 0 then
		timer = REFRESH
		local found = pick(camera, mouse)
		if found and overInterface(mouse, game:GetService("GuiService"):GetGuiInset()) then
			found = nil
		end
		if found or target then
			setTarget(found)
		end
	end
	if target then
		MonsterCard.moveTo(mouse)
	end
end

function MonsterInspectController.init() end

function MonsterInspectController.start()
	playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	MonsterCard.mount(playerGui)
	highlight = Instance.new("Highlight")
	highlight.Name = "InspectHighlight"
	highlight.FillTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = Workspace -- créée par le client : reste locale

	-- Position déjà en pixels du viewport (barre du haut comprise) : ne pas y ajouter GetGuiInset
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processed: boolean)
		local camera = Workspace.CurrentCamera
		if processed or camera == nil then
			return
		end
		local found = pick(camera, position)
		touchPoint = if found then position else nil
		touchUntil = os.clock() + TOUCH_DURATION
		setTarget(found)
	end)
	RunService.RenderStepped:Connect(onRenderStep)
end

return MonsterInspectController
