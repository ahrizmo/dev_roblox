--!strict
-- MonsterVisualsController : animations procédurales des monstres, nom au-dessus, effet de téléportation.
-- Purement visuel et local : le serveur déplace le Root, le client anime les Motor6D (Transform) autour.
-- Au-delà de ANIMATION_DISTANCE, un monstre n'est plus animé (économie de calcul sur mobile).
-- Trois états lus sur le Model (écrits par le serveur) : en marche (le Root bouge), accroché (IsHooked : se débat)
-- et réaction (après une fuite du mini-jeu ou une téléportation : flash, ailes / bras déployés, coup de queue).
-- Monstre posé au champ de bataille : `attack` joue son attaque (AttackConfig). Le Root ne bouge pas : c'est le corps,
-- déplacé par ses articulations, qui va jusqu'à la cible et revient.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AegisAttackFx = require(script.Parent.Parent.Effects.AegisAttackFx)
local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local AttackFx = require(script.Parent.Parent.Effects.AttackFx)
local AttackMotion = require(ReplicatedStorage.Shared.Modules.AttackMotion)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Culling = require(script.Parent.Parent.Effects.Culling)
local EscapeConfig = require(ReplicatedStorage.Shared.Config.EscapeConfig)
local EscapeFx = require(script.Parent.Parent.Effects.EscapeFx)
local GlacierAttackFx = require(script.Parent.Parent.Effects.GlacierAttackFx)
local IdleMotion = require(ReplicatedStorage.Shared.Modules.IdleMotion)
local KintsuAttackFx = require(script.Parent.Parent.Effects.KintsuAttackFx)
local KrakenAttackFx = require(script.Parent.Parent.Effects.KrakenAttackFx)
local MirageAttackFx = require(script.Parent.Parent.Effects.MirageAttackFx)
local MonsterAttackFx = require(script.Parent.Parent.Effects.MonsterAttackFx)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterGait = require(ReplicatedStorage.Shared.Modules.MonsterGait)
local MutationFx = require(script.Parent.Parent.Effects.MutationFx)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local NexusAttackFx = require(script.Parent.Parent.Effects.NexusAttackFx)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local SporeAttackFx = require(script.Parent.Parent.Effects.SporeAttackFx)
local SylvanAttackFx = require(script.Parent.Parent.Effects.SylvanAttackFx)
local TailMotion = require(ReplicatedStorage.Shared.Modules.TailMotion)
local Theme = require(script.Parent.Parent.UI.Theme)

type Joint = {
	motor: Motor6D,
	c0: CFrame,
	c0Inverse: CFrame,
	role: string,
	pivot: Vector3, -- point autour duquel tourne la part pour son rôle (par défaut : son centre)
	chain: number?, -- rôle tail : rang dans la queue
	axis: Vector3?, -- rôle wheel : axe unitaire de la roue
	spin: number, -- rôle wheel : tours relatifs (longueur de l'axe)
	followRole: string?, -- rôle du groupe qui le porte, et son articulation
	followPivot: Vector3?,
	followGroup: string, -- son groupe Blender (attente propre)
	light: PointLight?,
	group: string, -- groupe Blender de la pièce (maillages), "" sinon
}

-- État d'animation d'un monstre à un instant donné.
type Pose = {
	t: number,
	speed: number, -- vitesse d'animation du monstre (MonsterDef.anim.speed)
	moving: number, -- 0..1
	hooked: number, -- 0..1 (lissé)
	react: number, -- 0..1 (enveloppe de la réaction)
	reactProgress: number, -- 0..1 pendant la réaction
	escape: string, -- méthode de fuite (EscapeConfig.Pose), "" = aucune
	escaping: number, -- 0..1 (lissé), nul quand il est accroché
	climb: number, -- vitesse verticale lissée (studs / s)
	-- Angles accumulés image par image : leur vitesse varie, `t × vitesse` les ferait sauter
	tailPhase: number,
	circlePhase: number,
	haloPhase: number, -- roue verticale (rôle halo)
	wheelPhase: number, -- roues d'horloge (rôle wheel)
	size: number, -- hauteur du Root (studs)
	bookPhase: number,
	spin: number, -- roulade ou toupie en cours (rad, 0 = droit)
	gait: string?, -- démarche propre (MonsterGait), nil = style d'animation seul
	gaitPhase: number,
	gaitWeight: number, -- 0 (arrêté, accroché) .. 1
	attack: string?, -- mouvement d'attaque en cours (AttackConfig.Move)
	attackProgress: number,
	idle: string?, -- attente propre (IdleMotion), nil = aucune
	rest: number, -- secondes de repos d'affilée
	idleWeight: number, -- 0 (occupé) .. 1
	attackWeight: number, -- 1, sauf une attaque longue interrompue, qui s'efface
}

-- Attaque en cours d'un monstre posé
type Attack = {
	def: AttackConfig.AttackDef,
	colors: { Color3 },
	power: number,
	start: number,
	duration: number,
	target: Vector3, -- centre de la cible
	part: BasePart?, -- ennemi visé : la cible avance pendant l'attaque
	impactAt: number, -- os.clock() des dégâts (délai donné par le serveur)
	ground: Vector3, -- sol sous la cible
	reach: Vector3, -- déplacement du corps jusqu'au contact (monde)
	released: boolean,
	lastTrail: Vector3,
}

-- Effets des attaques longues et de l'attente, par monstre. core : maillage d'où part l'énergie ; embers : maillages qui
-- laissent échapper des braises au repos.
local COMBO_FX: {
	[string]: {
		play: (NexusAttackFx.Cast) -> (),
		flourish: (string, BasePart, number) -> (),
		ember: (BasePart) -> (),
		warm: (BasePart) -> (),
		core: string,
		embers: { string },
	},
} =
	{
		AstralNexus = {
			play = NexusAttackFx.play,
			flourish = NexusAttackFx.flourish,
			ember = NexusAttackFx.ember,
			warm = NexusAttackFx.warm,
			core = "Torso_Glow",
			embers = { "WingL", "WingR" },
		},
		DailyChampion = {
			play = KrakenAttackFx.play,
			flourish = KrakenAttackFx.flourish,
			ember = KrakenAttackFx.ember,
			warm = KrakenAttackFx.warm,
			core = "Head",
			embers = { "ArmL", "ArmR", "LegFL", "LegFR", "LegBL", "LegBR" },
		},
		SporeSovereign = {
			play = SporeAttackFx.play,
			flourish = SporeAttackFx.flourish,
			ember = SporeAttackFx.ember,
			warm = SporeAttackFx.warm,
			core = "Torso_Glow",
			embers = { "Head" },
		},
		AegisCore = {
			play = AegisAttackFx.play,
			flourish = AegisAttackFx.flourish,
			ember = AegisAttackFx.ember,
			warm = AegisAttackFx.warm,
			core = "Torso_Glow",
			embers = { "WingL", "WingR", "LowL", "LowR" },
		},
		MirageSeraph = {
			play = MirageAttackFx.play,
			flourish = MirageAttackFx.flourish,
			ember = MirageAttackFx.ember,
			warm = MirageAttackFx.warm,
			core = "Torso_Glow",
			embers = { "WingL", "WingR" },
		},
		SylvanSovereign = {
			play = SylvanAttackFx.play,
			flourish = SylvanAttackFx.flourish,
			ember = SylvanAttackFx.ember,
			warm = SylvanAttackFx.warm,
			core = "Torso_Glow",
			embers = { "Head", "Head", "Tail2" },
		},
		GlacierWyrm = {
			play = GlacierAttackFx.play,
			flourish = GlacierAttackFx.flourish,
			ember = GlacierAttackFx.ember,
			warm = GlacierAttackFx.warm,
			core = "Head",
			embers = { "WingL", "WingR", "LowL", "LowR" },
		},
		KintsuRevenant = {
			play = KintsuAttackFx.play,
			flourish = KintsuAttackFx.flourish,
			ember = KintsuAttackFx.ember,
			warm = KintsuAttackFx.warm,
			core = "Torso_Glow",
			embers = { "WingL", "WingR", "Tail" },
		},
	}

-- Attaque longue d'un monstre posé, jouée sur plusieurs coups (AttackConfig.COMBOS)
type Combo = {
	def: AttackConfig.ComboDef,
	beat: number,
	at: number, -- os.clock() du dernier coup
	length: number, -- durée d'un coup (cadence)
	shown: number, -- avancée affichée (0..1), lissée : les coups n'arrivent pas à intervalle parfait
	weight: number,
}

type Animated = {
	model: Model,
	root: BasePart,
	def: MonsterConfig.MonsterDef,
	joints: { Joint },
	phase: number,
	lastPosition: Vector3,
	pending: number, -- s écoulées depuis la dernière image animée (monstre lointain : pas à chaque image)
	lastMoveAt: number, -- os.clock() du dernier changement de position reçu du serveur
	walking: boolean,
	tailPhase: number,
	circlePhase: number,
	haloPhase: number, -- roue verticale (rôle halo)
	wheelPhase: number, -- roues d'horloge (rôle wheel)
	gaitPhase: number,
	pace: number, -- vitesse lissée (studs / s)
	bookPhase: number,
	spin: number,
	rest: number, -- secondes de repos d'affilée (IdleMotion)
	idleWeight: number, -- 0 .. 1, lissé
	idleFlash: number, -- rang du dernier geste dont les effets sont partis
	nextEmber: number,
	haloCenter: Vector3?, -- centre du halo, tenu par la tête mais qui tourne sur lui-même
	moving: number, -- 0 (immobile) .. 1 (en marche), lissé
	hooked: number, -- 0 .. 1, lissé
	reactStart: number, -- os.clock() du début de la dernière réaction
	chainPivots: { [number]: Vector3 },
	chainLength: number,
	connections: { RBXScriptConnection },
	escape: string, -- dernière méthode de fuite (gardée le temps du fondu)
	escapeActive: boolean,
	escaping: number, -- 0 .. 1, lissé
	climb: number,
	escapeFx: EscapeFx.Instance_?,
	attack: Attack?,
	combo: Combo?,
	aim: number, -- lacet vers la dernière cible (rad, repère du Root), lissé
	aimTarget: number,
	aimUntil: number, -- os.clock() jusqu'auquel il garde sa cible des yeux
	fx: MonsterAttackFx.Instance_?, -- effets propres au monstre (rugissement, bourrasque...), nil sinon
}

local REACT_DURATION = 1.2 -- s
local IDLE_IN, IDLE_OUT = 1.1, 0.25 -- s : retour au repos, réveil
local HALO_SPIN = 0.35 -- rad / s
local AIM_HOLD = 2.5 -- s : le monstre posé reste tourné vers sa cible, puis reprend sa place
local AIM_SPEED = 14
local CONTACT_GAP = 1.5 -- studs entre le museau et le centre de la cible
local TRAIL_STEP = 2.5 -- studs entre deux morceaux de traînée
local SPIN_SPEED: { [string]: number } = { Roll = 13, Shell = 16 } -- rad / s
local WHEEL_REWIND = 2.4 -- rad : retour en arrière des roues d'horloge pendant la réaction
local MOVE_HOLD = 0.15 -- s sans nouvelle position avant de considérer le monstre arrêté
local SHELL_DROP = 0.16 -- Toupie-carapace : le corps descend de cette part de sa hauteur, les pattes rentrent d'autant
-- Tête de hibou : angles successifs (rad) d'une rotation par saccades, une étape toutes les TURN_STEP secondes.
local HEAD_TURN = { 0, 0, 0.9, 3.14, 3.14, 1.4, 0, 0, -1.1, 0 }
local TURN_STEP = 0.8
local LEG_PHASE: { [string]: number } = { legFL = 0, legFR = 0.8, legBL = math.pi, legBR = math.pi + 0.8 }

local MonsterVisualsController = {}

local animated: { [Model]: Animated } = {}
local RARE_DISTANCE = 80 -- studs : un monstre chargé de plus loin est annoncé quand le joueur approche
-- Monstres déjà annoncés : un monstre déchargé puis revenu (streaming) est la même instance
local announced: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function emitBurst(position: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = position
	anchor.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(QualityManager.burstCount(30))
	Debris:AddItem(anchor, 1.5)
	AttackFx.puff(position, { color }, 1)
end

local function createNameTag(root: BasePart, def: MonsterConfig.MonsterDef, mutation: string)
	-- Monstre déchargé par le streaming puis revenu : même instance, avec son ancienne étiquette
	local previous = root:FindFirstChild("NameTag")
	if previous then
		previous:Destroy()
	end
	local rarity = RarityConfig.get(def.rarity)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameTag"
	billboard.Adornee = root
	billboard.Size = UDim2.fromOffset(160, 36)
	billboard.StudsOffset = Vector3.new(0, root.Size.Y / 2 + 1.2, 0) -- taille réelle (mutation « géant »)
	billboard.MaxDistance = MonsterConfig.NAME_DISTANCE
	billboard.LightInfluence = 0
	billboard.Enabled = QualityManager.getShowNames()
	CollectionService:AddTag(billboard, QualityManager.NAME_TAG) -- tag local : réglage « noms des monstres »

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.RichText = true
	local info = MutationLogic.get(mutation)
	local name = if info
		then `<font color="#{MutationFx.color(mutation):ToHex()}">{info.icon} {info.displayName} {def.displayName}</font>`
		else def.displayName
	label.Text = `{name}\n<font color="#{rarity.color:ToHex()}">{rarity.displayName}</font>`
	label.TextColor3 = Color3.new(1, 1, 1)
	Theme.textOutline(label, 0.1)
	label.Font = Theme.FONT_BOLD
	label.TextScaled = true
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = billboard
	billboard.Parent = root
end

-- Assez près de la caméra pour jouer des effets
local function isNear(root: BasePart): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - root.Position).Magnitude <= QualityManager.getAnimationDistance()
end

-- Une articulation peut arriver avant sa pièce : son groupe, lu dans le nom de la pièce, serait alors perdu.
local function hasAllParts(root: BasePart): boolean
	for _, child in root:GetChildren() do
		if child:IsA("Motor6D") and child.Part1 == nil then
			return false
		end
	end
	return true
end

-- Monstre sauvage muté, Mythique ou Secret à portée d'oreille : une seule annonce par monstre
local function announceRare(entry: Animated)
	local model = entry.model
	if announced[model] then
		return
	end
	local mutation = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local rare = (typeof(mutation) == "string" and mutation ~= "")
		or RarityConfig.get(entry.def.rarity).order >= RarityConfig.get("Mythic").order
	if not rare or CollectionService:HasTag(model, Constants.TAGS.BATTLE_DEFENDER) then
		announced[model] = true
		return
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - entry.root.Position).Magnitude <= RARE_DISTANCE then
		announced[model] = true
		SoundPlayer.play("RareSpawn", entry.root)
	end
end

local function untrack(model: Model)
	local entry = animated[model]
	if entry == nil then
		return
	end
	animated[model] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	local fx = entry.fx
	if fx then
		fx:destroy()
	end
	local escapeFx = entry.escapeFx
	if escapeFx then
		escapeFx:destroy()
	end
end

local function track(instance: Instance)
	if not instance:IsA("Model") or animated[instance] then
		return
	end
	local model = instance
	local monsterId = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local def = if typeof(monsterId) == "string" then MonsterConfig.get(monsterId) else nil
	if def == nil then
		return
	end
	-- Les enfants peuvent arriver un peu après le Model (réplication).
	local root = model:WaitForChild("Root", 5)
	if root == nil or not root:IsA("BasePart") or model.Parent == nil then
		return
	end

	-- Les joints sont lus sur le Root (modèle Blender importé ou modèle en Parts) ; on attend qu'ils
	-- soient tous répliqués (JointCount, écrit par le serveur).
	local expected = root:GetAttribute("JointCount")
	local deadline = os.clock() + 5
	while
		(typeof(expected) == "number" and #root:GetChildren() < expected or not hasAllParts(root))
		and os.clock() < deadline
		and model.Parent ~= nil
	do
		task.wait(0.1)
	end
	if animated[model] or not model:IsDescendantOf(Workspace) then
		return -- déjà suivi, ou parti pendant l'attente (le tag le signalera à son retour)
	end

	local joints: { Joint } = {}
	local haloCenter: Vector3? = nil
	for _, child in root:GetChildren() do
		local role = child:GetAttribute("Role")
		if child:IsA("Motor6D") and typeof(role) == "string" then
			local part = child.Part1
			local pivot = child:GetAttribute("Pivot")
			local axis = child:GetAttribute("Axis")
			local followRole = child:GetAttribute("FollowRole")
			local followPivot = child:GetAttribute("FollowPivot")
			local followGroup = child:GetAttribute("FollowGroup")
			local group = if part then string.match(part.Name, `^{def.id}_(%a+)`) or "" else ""
			if group == "Halo" and part and not string.find(part.Name, "Glow") then
				haloCenter = child.C0.Position
			end
			table.insert(joints, {
				group = group,
				motor = child,
				c0 = child.C0,
				c0Inverse = child.C0:Inverse(),
				role = role,
				pivot = if typeof(pivot) == "Vector3" then pivot else child.C0.Position,
				chain = if typeof(child:GetAttribute("Chain")) == "number"
					then child:GetAttribute("Chain") :: number
					else nil,
				axis = if typeof(axis) == "Vector3" and axis.Magnitude > 0 then axis.Unit else nil,
				spin = if typeof(axis) == "Vector3" then axis.Magnitude else 0,
				followRole = if typeof(followRole) == "string" then followRole else nil,
				followPivot = if typeof(followPivot) == "Vector3" then followPivot else nil,
				followGroup = if typeof(followGroup) == "string" then followGroup else "",
				-- lumière directe ou portée par un Attachment (monstres en maillages)
				light = if part then part:FindFirstChildWhichIsA("PointLight", true) :: PointLight? else nil,
			})
		end
	end
	-- Articulation de chaque segment de queue (tous les blocs d'un segment partagent le même pivot).
	local chainPivots: { [number]: Vector3 } = {}
	local chainLength = 0
	for _, joint in joints do
		local chain = joint.chain
		if joint.role == "tail" and chain then
			chainPivots[chain] = joint.pivot
			chainLength = math.max(chainLength, chain + 1)
		end
	end

	local mutationValue = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local mutation = if typeof(mutationValue) == "string" then mutationValue else ""
	createNameTag(root, def, mutation)
	MutationFx.attach(root, mutation)
	local rarityColor = RarityConfig.get(def.rarity).color
	local entry: Animated = {
		model = model,
		root = root,
		def = def,
		joints = joints,
		phase = math.random() * 10,
		lastPosition = root.Position,
		pending = 0,
		lastMoveAt = 0,
		walking = false,
		tailPhase = 0,
		circlePhase = 0,
		haloPhase = 0,
		wheelPhase = 0,
		gaitPhase = 0,
		pace = 0,
		bookPhase = 0,
		spin = 0,
		rest = 0,
		idleWeight = 0,
		idleFlash = 0,
		nextEmber = 0,
		haloCenter = haloCenter,
		moving = 0,
		hooked = 0,
		reactStart = -math.huge,
		chainPivots = chainPivots,
		chainLength = chainLength,
		connections = {},
		escape = "",
		escapeActive = false,
		escaping = 0,
		climb = 0,
		attack = nil,
		combo = nil,
		aim = 0,
		aimTarget = 0,
		aimUntil = 0,
		escapeFx = EscapeFx.new(model, root, def),
		fx = MonsterAttackFx.new(model, root, def),
	}
	local comboFx = COMBO_FX[def.id]
	if comboFx and CollectionService:HasTag(model, Constants.TAGS.BATTLE_DEFENDER) then
		comboFx.warm(root)
	end
	local function onEscapeChanged()
		local value = model:GetAttribute(Constants.TARGET_ATTRIBUTES.ESCAPE)
		local escapeFx = entry.escapeFx
		entry.escapeActive = typeof(value) == "string"
		if typeof(value) == "string" then
			entry.escape = value
		end
		if escapeFx == nil then
			return
		end
		if typeof(value) == "string" and isNear(root) then
			escapeFx:start(value)
		else
			escapeFx:stop()
		end
	end
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.ESCAPE):Connect(onEscapeChanged)
	)
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.BLINK_FROM):Connect(function()
			local from = model:GetAttribute(Constants.TARGET_ATTRIBUTES.BLINK_FROM)
			if typeof(from) == "Vector3" then
				emitBurst(from, rarityColor)
				SoundPlayer.play("MonsterTeleport", from)
				local escapeFx = entry.escapeFx
				if escapeFx and isNear(root) then
					escapeFx:decoys(from)
				end
			end
			entry.reactStart = os.clock()
			if entry.fx then
				entry.fx:react()
			end
			task.defer(function() -- après réplication de la nouvelle position
				emitBurst(root.Position, rarityColor)
			end)
		end)
	)
	-- Fin de vie d'un monstre sauvage : éclat, le serveur le supprime juste après
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal(Constants.VANISHING):Connect(function()
			if isNear(root) then
				emitBurst(root.Position, rarityColor)
			end
		end)
	)
	-- Décroché sans être capturé (le Model reste) : le monstre réagit (flash, coup de queue...).
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.IS_HOOKED):Connect(function()
			if model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true then
				return
			end
			task.delay(0.15, function()
				if
					model:IsDescendantOf(Workspace)
					and model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true
				then
					entry.reactStart = os.clock()
					emitBurst(root.Position, rarityColor)
					if entry.fx then
						entry.fx:react()
					end
				end
			end)
		end)
	)
	table.insert(
		entry.connections,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				untrack(model)
			end
		end)
	)
	animated[model] = entry
end

-- Déplacement (part de la hauteur) et angles d'une démarche ou d'une attente
local function gaitFrame(offset: MonsterGait.Offset, size: number): CFrame
	return CFrame.new(offset.x * size, offset.y * size, offset.z * size)
		* CFrame.Angles(offset.pitch, offset.yaw, offset.roll)
end

-- Posture du corps pendant une fuite spéciale (EscapeConfig.pose). L'avant du modèle regarde vers -Z.
local function escapeOffset(entry: Animated, pose: Pose): CFrame
	local e = pose.escaping
	if e < 0.01 and pose.spin == 0 then
		return CFrame.identity
	end
	local t = pose.t
	local kind = pose.escape
	local size = entry.root.Size
	if kind == "Roll" then
		return CFrame.Angles(-pose.spin, 0, 0) -- galipettes vers l'avant
	elseif kind == "Shell" then
		return CFrame.new(0, -size.Y * SHELL_DROP * e, 0) * CFrame.Angles(0, pose.spin, 0)
	elseif kind == "Burrow" then
		return CFrame.new(0, -size.Y * 1.1 * e, 0) * CFrame.Angles(-0.5 * math.sin(math.pi * e), 0, 0)
	elseif kind == "Zigzag" then
		return CFrame.Angles(0, 0, math.sin(t * 7) * 0.3 * e)
	elseif kind == "Charge" then
		return CFrame.Angles(-0.2 * e, 0, math.sin(t * 30) * 0.03 * e) -- tête baissée
	elseif kind == "Drift" then
		return CFrame.Angles(math.sin(t * 2.3) * 0.12 * e, 0, math.sin(t * 3) * 0.28 * e)
	elseif kind == "Leap" then
		return CFrame.Angles(math.clamp(pose.climb * 0.02, -0.5, 0.5) * e, 0, 0)
	elseif kind == "Soar" or kind == "Takeoff" then
		return CFrame.Angles(math.clamp(pose.climb * 0.025, -0.45, 0.45) * e, 0, math.sin(t * 2.4) * 0.16 * e)
	end
	return CFrame.identity
end

-- Mouvement global (rebond, flottement) selon le style d'animation du monstre, puis accroche et réaction.
local function bodyOffset(entry: Animated, pose: Pose): CFrame
	local anim = entry.def.anim
	local t, moving = pose.t, pose.moving
	local wave = math.sin(t * anim.speed)
	local base: CFrame
	if anim.style == "Hop" then
		local hop = math.abs(math.sin(t * anim.speed)) * anim.amplitude * moving
		local breathe = math.sin(t * 2) * anim.amplitude * 0.1 * (1 - moving)
		base = CFrame.new(0, hop + breathe, 0)
	elseif anim.style == "Bob" then
		local amount = 0.4 + 0.6 * moving
		base = CFrame.new(0, wave * anim.amplitude * amount, 0) * CFrame.Angles(0, 0, wave * 0.1 * moving)
	elseif anim.style == "Gallop" then
		local stride = t * anim.speed * 0.5
		local bounce = math.abs(math.sin(stride)) * anim.amplitude * moving
		local breathe = math.sin(t * 1.6) * 0.04 * (1 - moving)
		base = CFrame.new(0, bounce + breathe, 0) * CFrame.Angles(math.sin(stride * 2) * 0.06 * moving, 0, 0)
	elseif anim.style == "Fly" then
		local lift = anim.amplitude * moving * (1 + 0.15 * math.sin(t * anim.speed))
		local breathe = math.sin(t * 1.8) * 0.05 * (1 - moving)
		base = CFrame.new(0, lift + breathe, 0) * CFrame.Angles(0, 0, math.sin(t * anim.speed * 0.5) * 0.12 * moving)
	elseif anim.style == "Twitch" then
		-- Pantin : flotte, et change de posture d'un coup 4 fois par seconde (figé pendant la réaction)
		local step = math.floor(t * 4)
		local still = 1 - pose.react
		local tiltX = math.noise(step * 0.37, 1.7) * 0.5 * still
		local tiltZ = math.noise(step * 0.37, 4.2) * 0.7 * still
		base = CFrame.new(0, anim.amplitude + math.sin(t * anim.speed) * anim.amplitude * 0.3, 0)
			* CFrame.Angles(tiltX, 0, tiltZ)
	else -- Float
		base = CFrame.new(0, wave * anim.amplitude, 0) * CFrame.Angles(0, 0, math.sin(t * anim.speed * 0.5) * 0.08)
	end
	if pose.gait then
		base *= gaitFrame(MonsterGait.body(pose.gait, pose.gaitPhase, pose.gaitWeight), pose.size)
	end
	if pose.idle and pose.idleWeight > 0 then
		base *= gaitFrame(IdleMotion.body(pose.idle, t, pose.rest, pose.idleWeight), pose.size)
	end
	-- Accroché : se penche en arrière (loin du joueur) et tremble ; réaction : petit bond (ou charge en Gallop).
	local h, r = pose.hooked, pose.react
	local shake = CFrame.new(math.sin(t * 31) * 0.08 * h, 0, 0)
		* CFrame.Angles(0.14 * h, 0, math.sin(t * 23) * 0.05 * h)
	local lunge = if anim.style == "Gallop" then -1.5 * r else 0
	return CFrame.new(0, 0.4 * r, lunge) * base * shake * escapeOffset(entry, pose)
end

-- Ouverture (rad, > 0 = vers l'extérieur / le haut) d'une aile, selon l'état.
local function wingSpread(pose: Pose): number
	local t, h, r = pose.t, pose.hooked, pose.react
	local idle = 0.04 * math.sin(t * 2)
	local flap = (0.45 + 0.45 * math.sin(t * pose.speed * 3)) * pose.moving * (1 - h)
	local frantic = (0.25 + 0.55 * (1 + math.sin(t * 28))) * h
	local flying = if pose.escape == "Soar" or pose.escape == "Takeoff" then pose.escaping else 0
	local beat = 0.55 * (1 + math.sin(t * (if pose.escape == "Takeoff" then 7 else 14))) * flying -- grands battements
	return math.min(1.7, idle + flap * (1 - flying) + beat + frantic + 1.4 * r)
end

-- Rotation d'un segment de queue (rang i sur `count`).
local function tailRotation(i: number, count: number, pose: Pose): CFrame
	local yaw, pitch = TailMotion.angles(i, count, pose.tailPhase, pose.t, pose)
	if pose.gait then
		local gaitYaw, gaitPitch = MonsterGait.tail(pose.gait, i, count, pose.gaitPhase, pose.gaitWeight)
		yaw += gaitYaw
		pitch += gaitPitch
	end
	if pose.attack then
		local attackYaw, attackPitch = AttackMotion.tail(pose.attack, count, pose.attackProgress)
		yaw += attackYaw * pose.attackWeight
		pitch += attackPitch * pose.attackWeight
	end
	return CFrame.Angles(pitch, yaw, 0)
end

-- Rotation propre à un rôle, exprimée dans le repère du Root (autour de l'articulation de la part).
local function roleRotation(role: string, pose: Pose): CFrame
	local t, moving, h, r = pose.t, pose.moving, pose.hooked, pose.react
	if role == "head" then
		return CFrame.Angles(0.45 * r, math.sin(t * 18) * 0.25 * h, math.sin(t * 2.2) * 0.12)
	elseif role == "headTurn" then
		local step = math.floor(t / TURN_STEP) % #HEAD_TURN + 1
		local yaw = HEAD_TURN[step] * (1 - moving) * (1 - h) + math.sin(t * 20) * 0.3 * h
		return CFrame.Angles(0.35 * r, yaw, 0)
	elseif role == "wingL" then
		return CFrame.Angles(0, 0, math.sin(t * 25) * 0.5)
	elseif role == "wingR" then
		return CFrame.Angles(0, 0, -math.sin(t * 25) * 0.5)
	elseif role == "wingFoldL" then
		return CFrame.Angles(0, 0, -wingSpread(pose))
	elseif role == "wingFoldR" then
		return CFrame.Angles(0, 0, wingSpread(pose))
	elseif role == "legA" then
		return CFrame.Angles(math.sin(t * 10) * 0.5 * moving, 0, 0)
	elseif role == "legB" then
		return CFrame.Angles(-math.sin(t * 10) * 0.5 * moving, 0, 0)
	elseif role == "legFL" or role == "legFR" or role == "legBL" or role == "legBR" then
		local front = role == "legFL" or role == "legFR"
		local swing = math.sin(t * pose.speed * 0.5 + (LEG_PHASE[role] or 0))
			* (if pose.gait then 0 else 0.55) -- démarche propre : MonsterGait s'en charge
			* moving
			* (1 - h)
		-- accroché : pattes avant plantées devant, arrière en appui ; réaction : la patte avant gauche frappe
		local brace = (if front then 0.45 else -0.3) * h + math.sin(t * 30) * 0.04 * h
		local stomp = if role == "legFL" then 0.9 * r else 0
		-- bond : pattes avant tendues, arrière étirées
		local leap = if pose.escape == "Leap" then (if front then 0.9 else -0.9) * pose.escaping else 0
		return CFrame.Angles(swing * (1 - math.abs(leap)) + brace + stomp + leap, 0, 0)
	elseif role == "armL" or role == "armR" then
		local side = if role == "armL" then -1 else 1
		local idle = math.sin(t * 1.5) * 0.08
		local flail = (0.6 + 0.6 * math.sin(t * 22 + side)) * h
		local pitch = math.sin(t * 17 + side) * 0.7 * h
		return CFrame.Angles(pitch - 0.4 * r, 0, side * (idle + flail + 1.1 * r))
	elseif role == "circle" then
		return CFrame.Angles(0, pose.circlePhase, 0)
	elseif role == "halo" then -- roue face au joueur : plus lente que `circle`
		return CFrame.Angles(0, 0, pose.haloPhase)
	elseif role == "scytheL" or role == "scytheR" then
		-- faux de mante : garde qui respire ; accroché : fauche à gauche, à droite ; réaction : les deux s'abattent
		local side = if role == "scytheL" then -1 else 1
		local idle = math.sin(t * 1.8 + side) * 0.07 + math.sin(t * 6 + side) * 0.08 * moving
		local slash = math.max(0, math.sin(t * 9 + side * math.pi / 2))
		local chop = if pose.reactProgress > 0 then math.sin(2 * math.pi * pose.reactProgress) * 0.9 else 0
		return CFrame.Angles(idle * (1 - h) + (0.5 - 1.2 * slash) * h + chop, side * 0.35 * slash * h, side * 0.15 * r)
	elseif role == "hoverL" or role == "hoverR" then
		-- morceau détaché (poing, main, orbe) : flotte en décalé ; accroché : frappe devant ; réaction : se lève et s'abat
		local side = if role == "hoverL" then -1 else 1
		local size = pose.size
		local bob = math.sin(t * 1.9 + side * 0.9) * 0.03 * size
		local punch = math.max(0, math.sin(t * 10 + side * math.pi / 2)) * h
		local lift = if pose.reactProgress > 0 then math.sin(2 * math.pi * pose.reactProgress) * 0.16 * size else 0
		return CFrame.new(side * 0.04 * size * r, bob * (1 - h) + lift, -(0.18 * punch + 0.12 * r) * size)
			* CFrame.Angles(0, 0, math.sin(t * 1.3 + side) * 0.06)
	elseif role == "blink" then
		-- Clignement : les yeux rentrent dans le corps (vers +Z, l'arrière) 0,15 s toutes les 4 s.
		return if t % 4 < 0.15 then CFrame.new(0, 0, 0.15) else CFrame.identity
	elseif role == "swing" then
		return CFrame.Angles(math.sin(t * 2.6) * (0.12 + 0.18 * moving) + math.sin(t * 9) * 0.35 * h, 0, 0)
	end
	return CFrame.identity
end

-- Rotation d'un rôle, avec la démarche propre et l'attaque en cours.
local function fullRotation(role: string, pose: Pose): CFrame
	local rotation = roleRotation(role, pose)
	if pose.gait then
		local step = MonsterGait.role(pose.gait, role, pose.gaitPhase, pose.gaitWeight)
		if step then
			rotation = gaitFrame(step, pose.size) * rotation
		end
	end
	if pose.attack then
		local strike = AttackMotion.role(pose.attack, role, pose.attackProgress)
		if strike then
			local weight = pose.attackWeight
			rotation = CFrame.new(0, 0, -strike.reach * pose.size * weight)
				* CFrame.Angles(strike.pitch * weight, strike.yaw * weight, strike.roll * weight)
				* rotation
		end
	end
	return rotation
end

-- Attente propre du membre, en plus de sa rotation habituelle.
local function idleFrame(group: string, pose: Pose): CFrame
	if pose.idle == nil or pose.idleWeight <= 0 or group == "" then
		return CFrame.identity
	end
	local offset = IdleMotion.group(pose.idle, group, pose.t, pose.rest, pose.idleWeight)
	return if offset then gaitFrame(offset, pose.size) else CFrame.identity
end

-- Rotation autour de l'articulation `pivot` (repère du Root).
local function around(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

-- Toupie-carapace : pattes et queue rentrent dans la carapace, la tête recule. L'arbre de la tortue a aussi le rôle
-- `head`, mais son articulation est au milieu du dos : il ne bouge pas.
local function shellTuck(entry: Animated, joint: Joint, pose: Pose): CFrame
	if pose.escape ~= "Shell" or pose.escaping < 0.01 then
		return CFrame.identity
	end
	local size = entry.root.Size
	local role = joint.role
	if role == "legFL" or role == "legFR" or role == "legBL" or role == "legBR" then
		return CFrame.new(0, size.Y * SHELL_DROP * pose.escaping, 0)
	elseif role == "head" and joint.pivot.Z < -size.Z * 0.15 then
		return CFrame.new(0, 0, size.Z * 0.25 * pose.escaping)
	end
	return CFrame.identity
end

-- Mouvement du groupe qui porte cette part (VoxelRig.follow), identité si elle n'est portée par rien.
local function carried(joint: Joint, pose: Pose): CFrame
	local followRole, followPivot = joint.followRole, joint.followPivot
	if followRole == nil or followPivot == nil then
		return CFrame.identity
	end
	return around(followPivot, idleFrame(joint.followGroup, pose) * fullRotation(followRole, pose))
end

local function attackColors(def: MonsterConfig.MonsterDef, attack: AttackConfig.AttackDef): { Color3 }
	local escape = EscapeConfig.get(def.id)
	local source = attack.colors or (if escape then escape.colors else { "ffffff" })
	local colors = {}
	for _, hex in source do
		table.insert(colors, Color3.fromHex(hex))
	end
	return colors
end

-- Part d'où part la frappe (repli : tête, puis Root)
local ORIGIN_ROLES: { [string]: { string } } = {
	head = { "head", "headTurn" },
	tail = { "tail", "head", "headTurn" },
	arm = { "armR", "scytheR", "hoverR", "head", "headTurn" },
	ground = {},
}

local function originPart(entry: Animated, origin: string): BasePart
	for _, role in ORIGIN_ROLES[origin] do
		local best: Joint? = nil
		for _, joint in entry.joints do
			if joint.role == role and (best == nil or (joint.chain or 0) > (best.chain or 0)) then
				best = joint
			end
		end
		local part = if best then best.motor.Part1 else nil
		if part then
			return part
		end
	end
	return entry.root
end

-- Trajet du corps jusqu'au contact : il s'arrête juste devant la cible, pieds au même sol qu'elle
local function reachOf(root: BasePart, target: Vector3, drop: number): Vector3
	local flat = (target - root.Position) * Vector3.new(1, 0, 1)
	local distance = math.max(0, flat.Magnitude - root.Size.Z * 0.4 - CONTACT_GAP)
	local direction = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
	return direction * distance + Vector3.new(0, drop, 0)
end

-- Tant que le coup n'est pas parti, l'attaque suit l'ennemi visé (la route est plate : même hauteur de sol)
local function followTarget(root: BasePart, attack: Attack)
	local part = attack.part
	if part == nil or part.Parent == nil then
		return
	end
	local position = part.Position
	attack.target = position
	attack.ground = Vector3.new(position.X, attack.ground.Y, position.Z)
	attack.reach = reachOf(root, position, attack.reach.Y)
end

local COMBO_WAIT = 0.35 -- s : attente du coup suivant avant de considérer l'attaque interrompue
local COMBO_FADE = 0.25 -- s

-- Corps pendant une attaque longue : sa courbe est étalée sur tous ses coups
local function comboFrame(entry: Animated, combo: Combo, now: number, dt: number): (CFrame, string?, number, number)
	local since = (now - combo.at) / combo.length
	local wanted = (combo.beat - 1 + math.min(1, since)) / combo.def.beats
	combo.shown += (wanted - combo.shown) * math.min(1, dt * 22)
	local last = combo.beat == combo.def.beats
	if last and since >= 1 then
		combo.shown = 1
	elseif now - combo.at > combo.length + COMBO_WAIT then
		combo.weight -= dt / COMBO_FADE
	end
	if combo.shown >= 1 or combo.weight <= 0 then
		entry.combo = nil
		return CFrame.Angles(0, entry.aim, 0), nil, 0, 1
	end
	local root, weight = entry.root, combo.weight
	local pose = AttackMotion.body(combo.def.move, combo.shown)
	local size = root.Size
	local forward = CFrame.Angles(0, entry.aim, 0).LookVector * size.Y * pose.travel -- recul et avancée, en part de sa taille
	local frame = CFrame.new((forward + Vector3.new(0, pose.lift * size.Y, 0)) * weight)
		* CFrame.Angles(0, entry.aim + pose.yaw * weight, 0)
		* CFrame.Angles(pose.pitch * weight, 0, pose.roll * weight)
	return frame, combo.def.move, combo.shown, weight
end

-- Déplacement du corps pendant l'attaque (repère du Root) ; déclenche aussi ses effets au bon moment.
local function attackFrame(entry: Animated, now: number, dt: number): (CFrame, string?, number, number)
	-- Regard : par le plus court chemin, puis retour à sa place
	local aimTarget = if now < entry.aimUntil then entry.aimTarget else 0
	local turn = (aimTarget - entry.aim + math.pi) % (2 * math.pi) - math.pi
	entry.aim += turn * math.min(1, dt * AIM_SPEED)

	local combo = entry.combo
	if combo then
		return comboFrame(entry, combo, now, dt)
	end
	local attack = entry.attack
	if attack == nil then
		return CFrame.Angles(0, entry.aim, 0), nil, 0, 1
	end
	local progress = (now - attack.start) / attack.duration
	if progress >= 1 then
		entry.attack = nil
		return CFrame.Angles(0, entry.aim, 0), nil, 0, 1
	end
	local move = attack.def.move
	local motion = AttackMotion.MOVES[move]
	local root = entry.root
	local size = root.Size
	if not attack.released then
		followTarget(root, attack)
	end
	local pose = AttackMotion.body(move, progress)
	local offset = root.CFrame:VectorToObjectSpace(attack.reach) * pose.travel + Vector3.new(0, pose.lift * size.Y, 0)
	local frame = CFrame.new(offset)
		* CFrame.Angles(0, entry.aim + pose.yaw, 0)
		* CFrame.Angles(pose.pitch, 0, pose.roll)

	local colors, power = attack.colors, attack.power
	local center = root.CFrame:PointToWorldSpace(offset)
	if motion.melee then
		local step = (center - attack.lastTrail).Magnitude
		if step > TRAIL_STEP then
			if move == "Blink" and step > 6 then
				AttackFx.puff(attack.lastTrail, colors, power)
				AttackFx.puff(center, colors, power)
			end
			attack.lastTrail = center
			AttackFx.trail(center, colors, math.min(size.Y, 8))
		end
	end
	if not attack.released and progress >= motion.release then
		attack.released = true
		local from = originPart(entry, motion.origin).Position
		if motion.origin == "ground" then
			local front = if motion.melee then Vector3.zero else (attack.target - center) * Vector3.new(1, 0, 1)
			local ahead = if front.Magnitude > 0.1 then front.Unit * size.Z * 0.5 else Vector3.zero
			from = center + ahead - Vector3.new(0, size.Y * 0.4, 0)
		end
		AttackFx.strike({
			def = attack.def,
			colors = colors,
			from = from,
			to = attack.target,
			ground = attack.ground,
			power = power,
			target = attack.part,
			time = attack.impactAt - now,
			area = AttackConfig.areaOf(entry.def.id),
		})
	end
	return frame, move, progress, 1
end

local function partNamed(entry: Animated, suffix: string): BasePart
	local part = entry.model:FindFirstChild(`{entry.def.id}_{suffix}`, true)
	return if part and part:IsA("BasePart") then part else entry.root
end

-- Temps de repos et effets des gestes d'attente. Le moindre événement (coup, marche, capture) remet le repos à zéro.
local function updateIdle(entry: Animated, idle: string, busy: boolean, now: number, dt: number)
	local step = if busy then -dt / IDLE_OUT else dt / IDLE_IN
	entry.idleWeight = math.clamp(entry.idleWeight + step, 0, 1)
	if busy then
		if entry.idleWeight == 0 then
			entry.rest, entry.idleFlash = 0, 0
		end
		return -- le geste en cours reste figé et s'efface
	end
	entry.rest += dt
	local gesture, progress, rank = IdleMotion.gesture(idle, entry.rest)
	if gesture and gesture.flash and progress >= gesture.flash and rank > entry.idleFlash then
		entry.idleFlash = rank
		if progress < gesture.flash + 0.1 then -- vu en retard (monstre hors champ) : pas d'effet décalé
			local feet = entry.root.Position.Y - entry.root.Size.Y / 2
			local comboFx = COMBO_FX[entry.def.id]
			if comboFx then
				comboFx.flourish(gesture.name, partNamed(entry, comboFx.core), feet)
			end
		end
	end
	if now >= entry.nextEmber then
		entry.nextEmber = now + 0.28 + math.random() * 0.3
		local comboFx = COMBO_FX[entry.def.id]
		if comboFx then
			comboFx.ember(partNamed(entry, comboFx.embers[math.random(#comboFx.embers)]))
		end
	end
end

local function animate(entry: Animated, now: number, dt: number)
	announceRare(entry)
	local position = entry.root.Position
	local speed = if dt > 0 then (position - entry.lastPosition).Magnitude / dt else 0
	if dt > 0 and speed < 60 then
		local climb = (position.Y - entry.lastPosition.Y) / dt
		entry.climb += (climb - entry.climb) * math.min(1, dt * 10)
	end
	-- Le serveur n'envoie pas une position à chaque image : la vitesse se mesure entre deux positions reçues, et le
	-- monstre reste « en marche » dans l'intervalle (sinon l'animation s'allume et s'éteint à chaque image).
	if position ~= entry.lastPosition then
		local travelled = (position - entry.lastPosition).Magnitude
		local walkSpeed = travelled / math.clamp(now - entry.lastMoveAt, 1 / 60, MOVE_HOLD)
		entry.walking = walkSpeed > 0.5 and walkSpeed < 60 -- > 60 : téléportation, pas de la marche
		if entry.walking then
			entry.pace += (walkSpeed - entry.pace) * math.min(1, dt * 6)
		end
		entry.lastMoveAt = now
	elseif now - entry.lastMoveAt > MOVE_HOLD then
		entry.walking = false
	end
	entry.lastPosition = position
	local target = if entry.walking then 1 else 0
	entry.moving += (target - entry.moving) * math.min(1, dt * 8)
	local hookedTarget = if entry.model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true then 1 else 0
	entry.hooked += (hookedTarget - entry.hooked) * math.min(1, dt * 6)

	local gait = entry.def.anim.gait
	if gait then
		local advance = MonsterGait.advance(gait, entry.pace, entry.root.Size.Y, dt)
		entry.gaitPhase = (entry.gaitPhase + advance) % (2 * math.pi)
	end

	local escapeTarget = if entry.escapeActive then 1 - hookedTarget else 0
	entry.escaping += (escapeTarget - entry.escaping) * math.min(1, dt * 9)

	local idle = entry.def.anim.idle
	local rush = if idle then IdleMotion.rush(idle, entry.rest) * entry.idleWeight else 0
	entry.tailPhase = (entry.tailPhase + dt * TailMotion.speed(entry.moving)) % (2 * math.pi)
	entry.circlePhase = (entry.circlePhase + dt * (1.2 + 3 * entry.hooked + (if entry.combo then 5 else 0) + rush))
		% (2 * math.pi)
	entry.haloPhase = (entry.haloPhase + dt * (0.4 + 2 * entry.hooked + rush * 0.5)) % (2 * math.pi)
	-- Jamais ramenée à 0 : les roues tournent à des vitesses différentes, un modulo les ferait sauter
	entry.wheelPhase += dt * (0.55 + 5 * entry.hooked + (if entry.combo then 4 else 0) + rush * 0.7)
	entry.bookPhase = (entry.bookPhase + dt * (0.6 + 2.4 * entry.hooked)) % (2 * math.pi)

	-- Roulade / toupie : une fois la fuite finie, le tour en cours se termine (jamais de retour en arrière brusque).
	local spinSpeed = SPIN_SPEED[entry.escape]
	if spinSpeed and (escapeTarget > 0 or entry.spin > 0) then
		local spin = entry.spin + dt * spinSpeed
		if spin >= 2 * math.pi then
			spin = if escapeTarget > 0 then spin % (2 * math.pi) else 0
		end
		entry.spin = spin
	else
		entry.spin = 0
	end

	local age = now - entry.reactStart
	local progress = if age >= 0 and age < REACT_DURATION then age / REACT_DURATION else 0
	local strikeFrame, strikeMove, strikeProgress, strikeWeight = attackFrame(entry, now, dt)
	if idle then
		local busy = strikeMove ~= nil or entry.walking or hookedTarget > 0 or progress > 0 or entry.escapeActive
		updateIdle(entry, idle, busy, now, dt)
	end
	local pose: Pose = {
		t = now + entry.phase,
		speed = entry.def.anim.speed,
		moving = entry.moving,
		hooked = entry.hooked,
		react = if progress > 0 then math.sin(math.pi * progress) else 0,
		reactProgress = progress,
		escape = entry.escape,
		escaping = entry.escaping,
		climb = entry.climb,
		tailPhase = entry.tailPhase,
		circlePhase = entry.circlePhase,
		haloPhase = entry.haloPhase,
		wheelPhase = entry.wheelPhase,
		bookPhase = entry.bookPhase,
		size = entry.root.Size.Y,
		spin = entry.spin,
		gait = gait,
		gaitPhase = entry.gaitPhase,
		gaitWeight = entry.moving * (1 - entry.hooked),
		attack = strikeMove,
		attackProgress = strikeProgress,
		idle = idle,
		rest = entry.rest,
		idleWeight = entry.idleWeight,
		attackWeight = strikeWeight,
	}
	local t = pose.t
	local body = strikeFrame * bodyOffset(entry, pose)
	local fx = entry.fx
	if fx then
		fx:update(now, entry.hooked)
	end
	local escapeFx = entry.escapeFx
	if escapeFx then
		escapeFx:update(now, entry.hooked)
	end

	-- Queue articulée : chaque segment suit les rotations de ceux qui le précèdent.
	local chainFrames: { [number]: CFrame } = {}
	local frame = CFrame.identity
	for i = 0, entry.chainLength - 1 do
		local pivot = entry.chainPivots[i]
		if pivot then
			frame *= around(pivot, tailRotation(i, entry.chainLength, pose))
		end
		chainFrames[i] = frame
	end

	for _, joint in entry.joints do
		local desired: CFrame
		local role = joint.role
		if role == "orbit" then
			desired = body * CFrame.Angles(0, t * 1.6, 0) * joint.c0 * CFrame.Angles(0, t * 3, 0)
		elseif role == "tail" and joint.chain then
			desired = body
				* (chainFrames[joint.chain] or CFrame.identity)
				* around(joint.pivot, idleFrame(joint.group, pose))
				* joint.c0
		elseif role == "wheel" then
			-- roue d'horloge : portée par la queue ou par la tête ; réaction : le temps rembobine d'un coup
			local axis = joint.axis or Vector3.zAxis
			local carrier = if joint.chain then chainFrames[joint.chain] or CFrame.identity else carried(joint, pose)
			local angle = (pose.wheelPhase - pose.react * WHEEL_REWIND) * joint.spin
			desired = body * carrier * around(joint.pivot, CFrame.fromAxisAngle(axis, angle)) * joint.c0
		elseif role == "pageL" or role == "pageR" then
			-- grimoire : tourne autour du monstre et s'ouvre / se ferme sur sa reliure (s'affole si accroché)
			local orbit = CFrame.Angles(0, pose.bookPhase, 0)
			local open = 0.5 * (0.5 + 0.5 * math.sin(t * 1.5)) * (1 - pose.hooked)
				+ 0.8 * (0.5 + 0.5 * math.sin(t * 20)) * pose.hooked
				- 0.5 * pose.react
			local side = if role == "pageL" then -1 else 1
			desired = body * orbit * around(joint.pivot, CFrame.Angles(0, side * open, 0)) * joint.c0
		else
			local own = CFrame.identity
			local group = joint.group
			local center = entry.haloCenter
			if idle and group == "Halo" and center then
				-- tenu par la tête, il tourne en plus autour de son centre
				own = around(center, idleFrame("Halo", pose) * CFrame.Angles(0, pose.t * HALO_SPIN, 0))
				group = "Head"
			end
			-- Rotation du rôle autour de l'articulation (pivot), puis la part à sa place (C0)
			desired = body
				* shellTuck(entry, joint, pose)
				* carried(joint, pose)
				* around(joint.pivot, idleFrame(group, pose) * fullRotation(role, pose))
				* own
				* joint.c0
		end
		-- Part1 = Part0 * C0 * Transform : on en déduit le Transform qui donne la position voulue.
		joint.motor.Transform = joint.c0Inverse * desired
		local light = joint.light
		if light then
			light.Brightness = (1.3 + 0.7 * math.sin(t * 3)) * (1 + 3 * pose.react)
		end
	end
end

-- Monstre animé par la scène de capture (nil = aucun) : ce contrôleur n'y touche plus.
local stagedModel: Model? = nil

function MonsterVisualsController.setStaged(model: Model?)
	stagedModel = model
end

-- Sol sous la cible (sans les monstres ni les ennemis)
local function groundUnder(position: Vector3, fallbackY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local runtime = Workspace:FindFirstChild("BattleRuntime")
	params.FilterDescendantsInstances = if runtime then { runtime } else {}
	params.RespectCanCollide = true -- ni effets ni décor traversable
	local hit = Workspace:Raycast(position, Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else Vector3.new(position.X, fallbackY, position.Z)
end

-- Un coup d'une attaque longue. Un message perdu n'est pas grave : chaque coup dit où en est l'attaque.
local function playCombo(
	entry: Animated,
	def: AttackConfig.ComboDef,
	beat: number,
	target: Vector3,
	part: BasePart?,
	ground: Vector3,
	delay: number,
	cooldown: number
)
	local now = os.clock()
	local current = entry.combo
	if current and current.def == def and beat == current.beat + 1 then
		current.beat, current.at, current.length, current.weight = beat, now, cooldown, 1
	else
		entry.combo = {
			def = def,
			beat = beat,
			at = now,
			length = cooldown,
			shown = (beat - 1) / def.beats,
			weight = 1,
		}
	end
	local comboFx = COMBO_FX[entry.def.id]
	if comboFx == nil then
		return
	end
	comboFx.play({
		owner = entry.model,
		core = partNamed(entry, comboFx.core),
		handL = partNamed(entry, "ArmL"),
		handR = partNamed(entry, "ArmR"),
		combo = def.id,
		beat = beat,
		beats = def.beats,
		area = AttackConfig.areaOf(entry.def.id),
		length = cooldown,
		hit = delay,
		target = part,
		to = target,
		ground = ground,
		start = now,
	})
end

-- Joue l'attaque d'un monstre posé sur l'ennemi `part` (en `target` au départ), qui touche dans `delay` s. Renvoie false s'il n'est pas animé ici (trop loin, pas encore chargé).
function MonsterVisualsController.attack(
	model: Model,
	target: Vector3,
	part: BasePart?,
	delay: number,
	comboIndex: number?,
	beat: number?
): boolean
	local entry = animated[model]
	local def = if entry then AttackConfig.get(entry.def.id) else nil
	if entry == nil or def == nil or not isNear(entry.root) then
		return false
	end
	local root = entry.root
	local size = root.Size
	local level = model:GetAttribute(Constants.DEFENDER_LEVEL)
	local mutation = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local stats = BattleLogic.defenderStats( -- cadence seulement : le rang de zone ne la change pas
		entry.def.rarity,
		if typeof(level) == "number" then level else 1,
		if typeof(mutation) == "string" then mutation else nil
	)
	local ownCooldown = model:GetAttribute(Constants.DEFENDER_STATS.COOLDOWN) -- monstre payant
	local cooldown = if typeof(ownCooldown) == "number" then ownCooldown else stats.cooldown
	local feet = root.Position.Y - entry.def.rootHeight * size.Y / entry.def.hitbox.Y
	local ground = groundUnder(target, feet)
	local flat = (target - root.Position) * Vector3.new(1, 0, 1)
	local direction = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
	local motion = AttackMotion.MOVES[def.move]
	local drop = if motion.melee then ground.Y - feet else 0
	local now = os.clock()
	local localDirection = root.CFrame:VectorToObjectSpace(direction)
	entry.aimTarget = math.atan2(-localDirection.X, -localDirection.Z)
	entry.aimUntil = now + AIM_HOLD
	local combos = AttackConfig.COMBOS[entry.def.id]
	local combo = if combos and comboIndex then combos[comboIndex] else nil
	if combo and beat and beat >= 1 and beat <= combo.beats then
		playCombo(entry, combo, beat, target, part, ground, delay, cooldown)
		return true
	end
	local attack: Attack = {
		def = def,
		colors = attackColors(entry.def, def),
		power = AttackConfig.POWER[entry.def.rarity] or 1,
		start = now,
		duration = AttackConfig.duration(cooldown),
		target = target,
		part = part,
		impactAt = now + delay,
		ground = ground,
		reach = reachOf(root, target, drop),
		released = false,
		lastTrail = root.Position,
	}
	entry.attack = attack
	if not motion.melee then
		AttackFx.charge(originPart(entry, motion.origin), attack.colors, attack.power, motion.release * attack.duration)
	end
	return true
end

-- Rythme d'animation d'un monstre au calme : invisible = figé ; plus il est loin, moins il est recalculé.
local ALWAYS_DISTANCE = 40 -- studs : animé même hors du champ (il peut y entrer d'un coup)
local PACE = { { distance = 110, interval = 1 / 20 }, { distance = 60, interval = 1 / 30 } }

-- En pleine action (attaque, capture, fuite, réaction) : toujours animé, ses effets sont datés
local function isBusy(entry: Animated, now: number): boolean
	return entry.attack ~= nil
		or entry.combo ~= nil
		or entry.escapeActive
		or entry.escaping > 0.01
		or entry.hooked > 0.01
		or entry.model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true
		or now - entry.reactStart < REACT_DURATION
end

local function intervalAt(distance: number): number
	for _, step in PACE do
		if distance > step.distance then
			return step.interval
		end
	end
	return 0
end

local function onRenderStep(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local view = Culling.view(camera)
	local now = os.clock()
	local animationDistance = QualityManager.getAnimationDistance()
	for _, entry in animated do
		-- Monstre en scène de capture : ses articulations sont écrites par CaptureSceneController
		local staged = entry.model == stagedModel
		-- Attaque commencée : jouée jusqu'au bout même si la caméra s'éloigne (sinon le corps resterait sur la cible)
		local position = entry.root.Position
		local distance = (position - view.position).Magnitude
		local near = distance <= animationDistance or entry.attack ~= nil or entry.combo ~= nil
		local busy = near and isBusy(entry, now)
		local visible = busy
			or distance <= ALWAYS_DISTANCE
			or Culling.isInView(view, position, entry.root.Size.Magnitude)
		if not staged and near and visible then
			entry.pending += dt
			if busy or entry.pending + dt / 2 >= intervalAt(distance) then
				local elapsed = entry.pending
				entry.pending = 0
				animate(entry, now, elapsed)
			end
		else
			if near and not staged then
				announceRare(entry) -- le son d'un monstre rare s'entend aussi dans le dos
			end
			entry.pending = 0
			entry.lastPosition = entry.root.Position
			local fx = entry.fx
			if fx then
				fx:update(now, 0) -- trop loin ou en scène : pas de bourrasque figée sur place
			end
		end
	end
end

function MonsterVisualsController.init() end

function MonsterVisualsController.start()
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.MONSTER):Connect(function(instance)
		task.spawn(track, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(Constants.TAGS.MONSTER):Connect(function(instance)
		if instance:IsA("Model") then
			untrack(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Constants.TAGS.MONSTER) do
		task.spawn(track, instance)
	end
	RunService.RenderStepped:Connect(onRenderStep)
end

return MonsterVisualsController
