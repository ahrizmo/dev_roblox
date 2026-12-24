--!strict
-- QualityManager : qualité visuelle locale (réglage « Effets » du joueur), pensée pour les téléphones.
-- Effets réduits : particules, feux et lumières dynamiques coupés DANS CE CLIENT seulement (le serveur et les
-- autres joueurs ne sont pas touchés), monstres animés de moins loin. Les cordes (Beam) restent visibles.
-- Performance (« minimal ») : en plus, ni ombres, ni effets d'écran (bloom, rayons du soleil).
-- L'herbe animée reste : Terrain.Decoration est refusé aux scripts en jeu, malgré la documentation.
-- En Auto, un téléphone commence en effets réduits et passe en Performance s'il rame (QualityConfig.observe).
-- Noms des monstres : étiquettes taguées NAME_TAG, affichées ou masquées localement.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)

local QualityManager = {}

QualityManager.NAME_TAG = "MonsterNameTag" -- tag LOCAL des étiquettes de nom (créées par le client)

local level: QualityConfig.Level = "full"
local effectsSetting = "auto"
local struggling = false -- appareil trop lent en effets réduits : gardé jusqu'à la fin de la session (pas de va-et-vient)
local low = false -- vrai en effets réduits ET en Performance
local restoreScene: (() -> ())? = nil -- rend ombres et effets d'écran ; nil = rien n'est coupé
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

-- Décidé une seule fois, au démarrage : brancher un clavier ou une manette sur un téléphone ne le rend pas plus
-- puissant (et KeyboardEnabled peut passer à vrai en cours de partie).
local touchDevice = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)

-- Vrai si le joueur a lancé le jeu sur un écran tactile (téléphone, tablette).
function QualityManager.isTouchDevice(): boolean
	return touchDevice
end

-- Coupe ce qui coûte le plus au GPU d'un téléphone et garde de quoi tout remettre en place.
local function simplifyScene(): () -> ()
	local shadows, ambient = Lighting.GlobalShadows, Lighting.Ambient
	-- Sans ombres, Roblox ignore OutdoorAmbient et éclaire tout avec Ambient : on la recopie, y compris pendant les
	-- fondus de lumière d'un monde à l'autre (SkyController), sinon la scène change de luminosité.
	local function syncAmbient()
		Lighting.Ambient = Lighting.OutdoorAmbient
	end
	local ambientConnection = Lighting:GetPropertyChangedSignal("OutdoorAmbient"):Connect(syncAmbient)
	syncAmbient()
	Lighting.GlobalShadows = false
	local cut: { PostEffect } = {}
	for _, effect in Lighting:GetChildren() do
		-- L'étalonnage des couleurs reste : il ne coûte presque rien et donne son ambiance à chaque monde
		if effect:IsA("PostEffect") and not effect:IsA("ColorCorrectionEffect") and effect.Enabled then
			effect.Enabled = false
			table.insert(cut, effect)
		end
	end
	return function()
		ambientConnection:Disconnect()
		Lighting.Ambient = ambient
		Lighting.GlobalShadows = shadows
		for _, effect in cut do
			effect.Enabled = true
		end
	end
end

local function setLow(wantLow: boolean)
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

local function applyLevel()
	level = QualityConfig.resolve(effectsSetting, QualityManager.isTouchDevice(), struggling)
	setLow(level ~= "full")
	local restore = restoreScene
	if level == "minimal" and restore == nil then
		restoreScene = simplifyScene()
	elseif level ~= "minimal" and restore then
		restore()
		restoreScene = nil
	end
end

-- effects : "auto" | "full" | "low" | "minimal"
function QualityManager.setEffects(effects: string)
	effectsSetting = effects
	applyLevel()
end

-- Surveille la fluidité en Auto sur écran tactile ; onSlow est appelé une fois, au passage en Performance.
function QualityManager.watchFrameRate(onSlow: () -> ())
	if not QualityManager.isTouchDevice() then
		return
	end
	local watch = QualityConfig.newWatch()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt: number)
		if effectsSetting ~= "auto" then
			watch = QualityConfig.newWatch() -- choix du joueur : jamais remplacé
		elseif QualityConfig.observe(watch, dt) then
			connection:Disconnect()
			struggling = true
			applyLevel()
			onSlow()
		end
	end)
end

-- Vrai en effets réduits et en Performance.
function QualityManager.isLow(): boolean
	return low
end

function QualityManager.getLevel(): QualityConfig.Level
	return level
end

-- Secondes entre deux mises à jour du décor animé (0 = à chaque image).
function QualityManager.getDecorInterval(): number
	return QualityConfig.LEVELS[level].decorInterval
end

-- Nombre de particules d'un éclat ponctuel. ParticleEmitter:Emit() émet même si l'émetteur est désactivé :
-- couper Enabled (voir setEffects) ne suffit pas pour les éclats, on en réduit donc le nombre ici.
-- Réduits plutôt que supprimés : ces éclats signalent une action de jeu (accroche, raté, téléportation).
function QualityManager.burstCount(count: number): number
	return math.max(1, math.ceil(count * QualityConfig.LEVELS[level].burstFactor))
end

function QualityManager.getAnimationDistance(): number
	return QualityConfig.LEVELS[level].animationDistance or MonsterConfig.ANIMATION_DISTANCE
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
