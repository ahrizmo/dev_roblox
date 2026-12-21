--!strict
-- QualityManager : qualité visuelle locale (réglage « Effets » du joueur), pensée pour les téléphones.
-- Effets réduits : particules, feux et lumières dynamiques coupés DANS CE CLIENT seulement (le serveur et les
-- autres joueurs ne sont pas touchés), monstres animés de moins loin. Les cordes (Beam) restent visibles.
-- Noms des monstres : étiquettes taguées NAME_TAG, affichées ou masquées localement.

local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MonsterConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MonsterConfig)

local QualityManager = {}

QualityManager.NAME_TAG = "MonsterNameTag" -- tag LOCAL des étiquettes de nom (créées par le client)

local LOW_ANIMATION_DISTANCE = 80
local LOW_BURST_FACTOR = 1 / 3 -- part des particules gardée pour un éclat en effets réduits

local low = false
local showNames = true
local disabled: { [Instance]: boolean } = {} -- effets coupés par nous (rallumés en repassant en qualité complète)
local addedConnection: RBXScriptConnection? = nil

local function isEffect(instance: Instance): boolean
	return instance:IsA("ParticleEmitter")
		or instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Light")
		or instance:IsA("Trail")
end

local function dim(instance: Instance)
	if isEffect(instance) and (instance :: any).Enabled == true then
		(instance :: any).Enabled = false
		disabled[instance] = true
	end
end

-- Vrai si l'appareil est un écran tactile sans clavier (téléphone, tablette).
function QualityManager.isTouchDevice(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- effects : "auto" | "full" | "low"
function QualityManager.setEffects(effects: string)
	local wantLow = effects == "low" or (effects == "auto" and QualityManager.isTouchDevice())
	if wantLow == low then
		return
	end
	low = wantLow
	if low then
		for _, instance in Workspace:GetDescendants() do
			dim(instance)
		end
		addedConnection = Workspace.DescendantAdded:Connect(function(instance)
			-- Attendre une frame : les propriétés (Enabled) sont réglées juste après la création
			task.defer(dim, instance)
		end)
	else
		local connection = addedConnection
		if connection then
			connection:Disconnect()
			addedConnection = nil
		end
		for instance in disabled do
			if instance.Parent then
				(instance :: any).Enabled = true
			end
		end
		table.clear(disabled)
	end
end

function QualityManager.isLow(): boolean
	return low
end

-- Nombre de particules d'un éclat ponctuel. ParticleEmitter:Emit() émet même si l'émetteur est désactivé :
-- couper Enabled (voir setEffects) ne suffit pas pour les éclats, on en réduit donc le nombre ici.
-- Réduits au tiers plutôt que supprimés : ces éclats signalent une action de jeu (accroche, raté, téléportation).
function QualityManager.burstCount(count: number): number
	return if low then math.max(1, math.ceil(count * LOW_BURST_FACTOR)) else count
end

function QualityManager.getAnimationDistance(): number
	return if low then LOW_ANIMATION_DISTANCE else MonsterConfig.ANIMATION_DISTANCE
end

function QualityManager.setShowNames(value: boolean)
	showNames = value
	for _, tag in CollectionService:GetTagged(QualityManager.NAME_TAG) do
		if tag:IsA("BillboardGui") then
			tag.Enabled = value
		end
	end
end

function QualityManager.getShowNames(): boolean
	return showNames
end

return QualityManager
