--!strict
-- HubDecorController : anime localement le décor de la map faite à la main (Workspace.Map), sans rien répliquer.
-- - DecorSpin : rotation lente autour du pivot (SpinSpeed en °/s) et flottement (BobHeight, BobSpeed en tours/s).
--   SpinDistance (facultatif) : visible et animé de plus loin que le reste (grande éolienne), sauf en effets réduits.
-- - DecorSway : palmes, toiles… bercées par le vent (SwayAngle, SwaySpeed) ; la vague traverse le décor.
-- - PodiumSpot : avatars des trois meilleurs chasseurs (Effects/PodiumStars).
-- - ShopCounter : bruits de métier des boutiques (Effects/ShopAmbience).
-- - TitanEye : œil de la tortue géante, il suit le joueur et cligne (Effects/TitanEye).
-- - EnergyLine : une impulsion claire parcourt un câble lumineux, morceau par morceau (Order, Speed).
-- - SummonCircle : à l'approche du cercle d'invocation, il pulse, une lumière s'allume et des étincelles montent.
-- - GrappleDisplay : en s'approchant d'un grappin exposé, ses stats (niveau 1) s'affichent. Lecture seule.
-- - EquippedGrappleShowcase : la vitrine montre le grappin équipé du joueur (copie locale d'un grappin exposé).
-- - ModelShowcase : modèle publié par le serveur (monstre exclusif, skin) exposé au stand de la Boutique, avec son prix.
-- - DecorPiston : vérin qui frappe en boucle (Stroke, Period) ; la pièce FlashTarget s'éclaire et crache des étincelles.
-- - UpgradeSparkPoint : gerbe d'étincelles quand le serveur annonce une amélioration réussie (ProgressEvent).
-- - MarqueeLights : les ampoules d'une enseigne s'allument en vague, dans l'ordre de leur attribut Order.
-- - StylePreview : cabine d'essayage ; le grappin équipé s'affiche avec chaque style de corde, tour à tour.
--   Aperçu seulement : rien n'est acheté ni équipé (la boutique reste la seule voie, côté serveur).
--   Les styles à traînée ont en plus une comète qui tourne autour du grappin.
-- - DecorPulseLight : la lumière d'une pièce pulse doucement (statue du 1er du monument des Classements).
-- - ConfettiZone : entrer dans le volume (podium) lance une gerbe de confettis, une fois par passage.
-- - WavingNpc : le PNJ lève le bras et salue quand on s'approche (une fois par passage) ; s'il a un attribut
--   Greeting, une bulle affiche sa phrase pendant le salut.
-- - FireworkLauncher : feux d'artifice locaux à intervalle régulier (Interval, Height), coupés en effets réduits.
-- - PortalGlowTile : dalles du quartier des portails ; celles d'un monde s'allument quand on est sur l'esplanade
--   (PortalPad) de son arche.
-- Purement visuel : rien n'est envoyé au serveur (seul ProgressEvent, déjà existant, est écouté).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Culling = require(script.Parent.Parent.Effects.Culling)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local IdlePoser = require(script.Parent.Parent.Effects.IdlePoser)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PaidMonster = require(ReplicatedStorage.Shared.Modules.PaidMonster)
local PaidMonsterConfig = require(ReplicatedStorage.Shared.Config.PaidMonsterConfig)
local PodiumStars = require(script.Parent.Parent.Effects.PodiumStars)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RopeFx = require(script.Parent.Parent.Effects.RopeFx)
local ShopAmbience = require(script.Parent.Parent.Effects.ShopAmbience)
local Theme = require(script.Parent.Parent.UI.Theme)
local TitanEye = require(script.Parent.Parent.Effects.TitanEye)

local HubDecorController = {}

local TAGS = Constants.TAGS
local STATS_DISTANCE = 7 -- studs : distance à laquelle les stats d'un grappin exposé apparaissent
local CHECK_INTERVAL = 0.25 -- s : vérification des distances (cercle, stats), inutile à chaque frame
local CIRCLE_HEIGHT = 6 -- studs : tolérance verticale pour être « sur » le cercle
local MARQUEE_GROUP = 4 -- vague des ampoules : 2 allumées puis 2 éteintes
local PREVIEW_DISTANCE = 10 -- studs : l'aperçu de la cabine d'essayage s'affiche en deçà
local PREVIEW_CYCLE = 3 -- s : passage automatique au style suivant
local CONFETTI_COOLDOWN = 3 -- s : délai minimal entre deux gerbes d'une même zone
local WAVE_DISTANCE = 9 -- studs : distance (horizontale) à laquelle un PNJ salue
local WAVE_DURATION = 2.2 -- s
local WAVE_COOLDOWN = 6 -- s : délai minimal entre deux saluts d'un même PNJ
local WAVE_ANGLE = math.rad(150) -- bras levé
local WAVE_SWING = math.rad(18) -- amplitude du geste de la main
local BUBBLE_EXTRA = 1.5 -- s : la bulle reste un peu après la fin du salut
local PORTAL_PAD_HEIGHT = 6 -- studs : tolérance verticale pour être « sur » l'esplanade d'un portail
local FIREWORK_DISTANCE = 300 -- studs : au-delà, pas de feu d'artifice (inutile de le calculer)
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 77, 109),
	Color3.fromRGB(255, 211, 77),
	Color3.fromRGB(77, 210, 255),
	Color3.fromRGB(125, 255, 106),
	Color3.fromRGB(199, 125, 255),
}

local player = Players.LocalPlayer

-- Monstre exposé qui joue son attente : origin = origine du modèle publié depuis l'ancre
type Idle = { poser: IdlePoser.Poser, origin: CFrame, scale: number, last: number }

type Spinner = {
	model: PVInstance,
	base: CFrame,
	speed: number,
	bob: number,
	bobSpeed: number,
	farDistance: number, -- 0 = distance d'animation habituelle
	radius: number,
	phase: number,
	idle: Idle?,
}
local spinners: { [Instance]: Spinner } = {}

type Sway = { model: Model, base: CFrame, angle: number, speed: number, phase: number, radius: number }
local sways: { [Instance]: Sway } = {}

type EnergyLine = {
	parts: { BasePart },
	sizes: { Vector3 },
	color: Color3,
	center: Vector3,
	speed: number,
	lit: number,
	light: PointLight,
}
local energyLines: { [Instance]: EnergyLine } = {}

type StatsCard = { model: Model, gui: BillboardGui, refresh: () -> () }
local cards: { [Instance]: StatsCard } = {}

type Circle = { part: BasePart, baseColor: Color3, light: PointLight?, emitter: ParticleEmitter?, active: boolean }
local circles: { [Instance]: Circle } = {}

local showcaseClones: { [Instance]: Model } = {}

type Bulb = { part: BasePart, on: Color3, off: Color3 }
type Marquee = { model: Model, bulbs: { Bulb }, speed: number, step: number }
local marquees: { [Instance]: Marquee } = {}

type Preview = {
	anchor: BasePart,
	index: number,
	switchedAt: number,
	clone: Model?,
	ball: BasePart?,
	beam: Beam?,
	label: TextLabel?,
	ropeTop: Attachment?,
	ropeFx: RopeFx.RopeFx?,
}
local previews: { [Instance]: Preview } = {}

type PulseLight = { part: BasePart, light: Light, min: number, max: number, period: number }
local pulseLights: { [Instance]: PulseLight } = {}

type ConfettiZone = { part: BasePart, emitter: ParticleEmitter, inside: boolean, lastBurst: number }
local confettiZones: { [Instance]: ConfettiZone } = {}

type WavingNpc = {
	model: Model,
	parts: { BasePart },
	bases: { CFrame },
	shoulder: Vector3,
	forward: Vector3,
	side: number,
	near: boolean,
	lastWave: number,
	startedAt: number?,
	bubble: BillboardGui?,
}
local wavingNpcs: { [Instance]: WavingNpc } = {}

type Launcher = { part: BasePart, interval: number, height: number, nextAt: number }
local launchers: { [Instance]: Launcher } = {}

type GlowTile = { part: BasePart, worldId: string, material: Enum.Material, transparency: number, lit: boolean }
local glowTiles: { [Instance]: GlowTile } = {}

-- Styles de corde du moins cher au plus cher (ordre stable : prix puis id), puis ceux qui se gagnent
local STYLE_ORDER: { string } = {}
for id in PremiumConfig.STYLES do
	table.insert(STYLE_ORDER, id)
end
table.sort(STYLE_ORDER, function(a: string, b: string): boolean
	local first, second = PremiumConfig.STYLES[a], PremiumConfig.STYLES[b]
	local pa = if PremiumConfig.isEarned(first) then math.huge else first.directPrice
	local pb = if PremiumConfig.isEarned(second) then math.huge else second.directPrice
	return if pa == pb then a < b else pa < pb
end)

local function num(value: unknown, default: number): number
	return if typeof(value) == "number" and value == value then value else default
end

local function fr(value: number, decimals: number): string
	return string.format(`%.{decimals}f`, value)
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- Rotation / flottement -----------------------------------------------------------------------------------

-- Un Model peut être vu avant ses pièces (les meshes arrivent après) : on rappelle `retry` dès qu'une pièce
-- arrive. Vrai si le modèle est encore vide (rien à faire maintenant).
local waiting: { [Instance]: { (Instance) -> () } } = {}
local function whenPartsArrive(instance: Instance, retry: (Instance) -> ()): boolean
	if not instance:IsA("Model") or instance:FindFirstChildWhichIsA("BasePart") then
		return false
	end
	local existing = waiting[instance]
	if existing then
		table.insert(existing, retry)
		return true
	end
	local retries: { (Instance) -> () } = { retry }
	waiting[instance] = retries
	do
		local connection: RBXScriptConnection
		connection = instance.ChildAdded:Connect(function(child)
			if child:IsA("BasePart") then
				connection:Disconnect()
				waiting[instance] = nil
				task.wait(1) -- laisser arriver les autres pièces du modèle
				for _, callback in retries do
					callback(instance)
				end
			end
		end)
	end
	return true
end

-- Décor hors du champ de la caméra : pas déplacé. Décor lointain : environ 20 fois par seconde.
local FAR_DECOR = 140 -- studs
local FAR_INTERVAL = 1 / 20
local VIEW_MARGIN = 20 -- studs : ombres, pièces pas encore arrivées
local farElapsed = 0
local farTurn = true

local function radiusOf(instance: PVInstance): number
	local size = if instance:IsA("Model")
		then instance:GetExtentsSize()
		elseif instance:IsA("BasePart") then instance.Size
		else Vector3.zero
	return size.Magnitude / 2 + VIEW_MARGIN
end

local function shouldMove(view: Culling.View, position: Vector3, radius: number, maxDistance: number): boolean
	local distance = (position - view.position).Magnitude
	return distance <= maxDistance and (farTurn or distance <= FAR_DECOR) and Culling.isInView(view, position, radius)
end

local function addSpinner(instance: Instance, base: CFrame?, idle: Idle?)
	if not instance:IsA("PVInstance") then
		return
	end
	if base == nil and whenPartsArrive(instance, function(model)
		addSpinner(model)
	end) then
		return
	end
	spinners[instance] = {
		model = instance,
		base = base or instance:GetPivot(),
		speed = math.rad(num(instance:GetAttribute("SpinSpeed"), 0)),
		bob = num(instance:GetAttribute("BobHeight"), 0),
		bobSpeed = num(instance:GetAttribute("BobSpeed"), 0) * 2 * math.pi,
		farDistance = num(instance:GetAttribute("SpinDistance"), 0),
		radius = radiusOf(instance),
		phase = math.random() * 2 * math.pi, -- pour que deux objets voisins ne bougent pas en même temps
		idle = idle,
	}
end

local function removeSpinner(instance: Instance)
	spinners[instance] = nil
end

local function updateSpinners()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local view = Culling.view(camera)
	local maxDistance = QualityManager.getAnimationDistance()
	local t = os.clock()
	for instance, spinner in spinners do
		if instance.Parent == nil then
			spinners[instance] = nil
			continue
		end
		local distance = if not QualityManager.isLow() then math.max(maxDistance, spinner.farDistance) else maxDistance
		if not shouldMove(view, spinner.base.Position, spinner.radius + spinner.bob, distance) then
			continue
		end
		local lift = if spinner.bob > 0 then math.sin(t * spinner.bobSpeed + spinner.phase) * spinner.bob else 0
		local frame = spinner.base * CFrame.new(0, lift, 0) * CFrame.Angles(0, t * spinner.speed, 0)
		local idle = spinner.idle
		if idle then
			idle.poser:update(math.min(t - idle.last, 0.1), frame * idle.origin, idle.scale) -- reprend où il en était
			idle.last = t
		else
			spinner.model:PivotTo(frame)
		end
	end
end

-- Vent et câbles lumineux ------------------------------------------------------------------------------------

local SWAY_WAVE = 0.03 -- rad par stud : décalage entre deux objets voisins, comme une rafale qui passe
local ENERGY_GAP = 6 -- morceaux « vides » entre deux passages de l'impulsion
local ENERGY_COLOR = Color3.fromRGB(255, 255, 255)
local ENERGY_TAIL = 3 -- morceaux éclairés, de la tête (large et blanche) à la queue
local ENERGY_SWELL = 1.4 -- la tête est plus épaisse de 140 %

local function addSway(instance: Instance)
	if not instance:IsA("Model") or sways[instance] then
		return
	end
	if whenPartsArrive(instance, addSway) then
		return
	end
	local base = instance:GetPivot()
	sways[instance] = {
		model = instance,
		base = base,
		angle = math.rad(num(instance:GetAttribute("SwayAngle"), 2)),
		speed = num(instance:GetAttribute("SwaySpeed"), 0.2) * 2 * math.pi,
		phase = (base.Position.X + base.Position.Z) * SWAY_WAVE,
		radius = radiusOf(instance),
	}
end

local function updateSways()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local view = Culling.view(camera)
	local maxDistance = QualityManager.getAnimationDistance()
	local t = os.clock()
	for instance, sway in sways do
		if instance.Parent == nil then
			sways[instance] = nil
		elseif shouldMove(view, sway.base.Position, sway.radius, maxDistance) then
			local a = t * sway.speed + sway.phase
			-- Deux rythmes mélangés : le vent n'est jamais régulier
			local pitch = (math.sin(a) * 0.7 + math.sin(a * 2.3) * 0.3) * sway.angle
			local roll = math.sin(a * 0.8 + 1.3) * sway.angle * 0.6
			sway.model:PivotTo(sway.base * CFrame.Angles(pitch, 0, roll))
		end
	end
end

local function addEnergyLine(instance: Instance)
	if not instance:IsA("Model") or energyLines[instance] then
		return
	end
	if whenPartsArrive(instance, addEnergyLine) then
		return
	end
	local parts: { BasePart } = {}
	for _, child in instance:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	if #parts == 0 then
		return
	end
	table.sort(parts, function(a: BasePart, b: BasePart): boolean
		return num(a:GetAttribute("Order"), 0) < num(b:GetAttribute("Order"), 0)
	end)
	local sizes: { Vector3 } = {}
	for _, part in parts do
		table.insert(sizes, part.Size)
	end
	local light = Instance.new("PointLight") -- suit la tête de l'impulsion
	light.Name = "EnergyLight"
	light.Color = parts[1].Color
	light.Range = 18
	light.Brightness = 2.5
	light.Shadows = false
	energyLines[instance] = {
		parts = parts,
		sizes = sizes,
		light = light,
		color = parts[1].Color,
		center = parts[math.ceil(#parts / 2)].Position,
		speed = num(instance:GetAttribute("Speed"), 9),
		lit = 0,
	}
end

local function updateEnergyLines()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local maxDistance = QualityManager.getAnimationDistance()
	for instance, energy in energyLines do
		if instance.Parent == nil then
			energyLines[instance] = nil
			continue
		end
		local lit = 0 -- trop loin : câble au repos
		if (energy.center - eye).Magnitude <= maxDistance then
			lit = math.floor(os.clock() * energy.speed) % (#energy.parts + ENERGY_GAP) + 1
		end
		if lit ~= energy.lit then
			for i, part in energy.parts do
				-- 1 sur la tête, puis dégradé vers la queue, 0 ailleurs
				local behind = lit - i
				local glow = if lit > 0 and behind >= 0 and behind < ENERGY_TAIL then 1 - behind / ENERGY_TAIL else 0
				local size = energy.sizes[i]
				local width = size.X * (1 + ENERGY_SWELL * glow)
				part.Color = energy.color:Lerp(ENERGY_COLOR, glow)
				part.Size = Vector3.new(width, width, size.Z)
			end
			energy.light.Parent = energy.parts[lit]
			energy.lit = lit
		end
	end
end

-- Fiches de stats des grappins exposés ---------------------------------------------------------------------

local function line(parent: Instance, text: string, order: number, color: Color3?, font: Enum.Font?, size: number?)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, size or 16)
	label.Font = font or Theme.FONT_BODY
	label.TextSize = size or 16
	label.TextColor3 = color or Theme.COLORS.TEXT
	label.Text = text
	label.LayoutOrder = order
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

-- Remplit la fiche d'un grappin ; level = nil pour un grappin exposé (niveau 1), sinon le niveau du joueur.
local function fillCard(content: Frame, grappleId: string, title: string?, level: number?)
	for _, child in content:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	if GrappleConfig.GRAPPLES[grappleId] == nil then
		return
	end
	local stats = GrappleConfig.getStats(grappleId, level)
	local rarity = RarityConfig.get(stats.rarity)
	local header = if title then title else stats.displayName
	line(content, header, 1, rarity.color, Theme.FONT_BOLD, 20)
	local sub = if title then `{stats.displayName} · level {level or 1}` else `{rarity.displayName} · level 1`
	line(content, sub, 2, Theme.COLORS.MUTED, nil, 14)
	line(content, `Range: {fr(stats.range, 0)} studs`, 3)
	line(content, `Cooldown: {fr(stats.cooldown, 1)}s`, 4)
	line(content, `Shot speed: {fr(stats.projectileSpeed, 0)}`, 5)
	line(content, `Pull: ×{fr(stats.pullPower, 2)}`, 6)
	line(content, `Clicks: ×{fr(stats.clickPower, 2)}`, 7)
end

local function makeCard(model: Model): (BillboardGui, Frame)
	local anchorPart = model:FindFirstChildWhichIsA("BasePart")
	local attachment = Instance.new("Attachment")
	attachment.Name = "StatsAnchor"
	attachment.Parent = anchorPart
	-- Au-dessus du sommet du grappin, sur l'axe du pivot (un grappin qui tourne ne fait pas bouger la fiche)
	local boxCFrame, boxSize = model:GetBoundingBox()
	local pivot = model:GetPivot().Position
	attachment.WorldCFrame = CFrame.new(pivot.X, boxCFrame.Position.Y + boxSize.Y / 2 + 0.4, pivot.Z)

	local gui = Instance.new("BillboardGui")
	gui.Name = "GrappleStats"
	gui.Size = UDim2.fromOffset(210, 150)
	gui.LightInfluence = 0
	gui.MaxDistance = STATS_DISTANCE * 3
	gui.SizeOffset = Vector2.new(0, 0.5) -- le bas de la fiche est sur le point d'ancrage : elle ne coupe pas le grappin
	gui.AlwaysOnTop = true -- jamais traversée par le modèle (la fiche n'apparaît qu'à moins de STATS_DISTANCE)
	gui.Enabled = false
	gui.Adornee = attachment
	gui.Parent = attachment

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.COLORS.BG
	frame.BackgroundTransparency = 0.1
	frame.Parent = gui
	Theme.corner(frame)
	Theme.outline(frame)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = frame
	return gui, frame
end

local function addDisplay(instance: Instance)
	if not instance:IsA("Model") or cards[instance] then
		return
	end
	local grappleId = instance:GetAttribute("DisplayGrapple")
	if typeof(grappleId) ~= "string" then
		return
	end
	if whenPartsArrive(instance, addDisplay) then
		return
	end
	local gui, content = makeCard(instance)
	cards[instance] = {
		model = instance,
		gui = gui,
		refresh = function()
			fillCard(content, grappleId)
		end,
	}
	cards[instance].refresh()
end

local function removeDisplay(instance: Instance)
	local card = cards[instance]
	if card then
		card.gui:Destroy()
		cards[instance] = nil
	end
end

-- Vitrine « Ton grappin » -----------------------------------------------------------------------------------

local function findDisplayModel(grappleId: string): Model?
	for _, instance in CollectionService:GetTagged(TAGS.GRAPPLE_DISPLAY) do
		if instance:IsA("Model") and instance:GetAttribute("DisplayGrapple") == grappleId then
			return instance
		end
	end
	return nil
end

local function equippedGrappleId(): string
	local equipped = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	return if typeof(equipped) == "string" then equipped else GrappleConfig.DEFAULT_GRAPPLE
end

-- Copie locale d'un grappin exposé. Les tags sont copiés avec l'objet : sans ce nettoyage, la copie serait prise
-- pour un grappin exposé (et aurait sa propre fiche de stats).
local function cloneDisplay(source: Model, scale: number): Model
	local clone = source:Clone()
	local everything: { Instance } = clone:GetDescendants()
	table.insert(everything, clone)
	for _, instance in everything do
		for _, tag in CollectionService:GetTags(instance) do
			CollectionService:RemoveTag(instance, tag)
		end
		if instance:IsA("Attachment") and instance.Name == "StatsAnchor" then
			instance:Destroy()
		end
	end
	clone:ScaleTo(scale / num(source:GetAttribute("DisplayScale"), 1))
	return clone
end

local function refreshShowcase(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	local old = showcaseClones[anchor]
	if old then
		removeSpinner(old)
		old:Destroy()
		showcaseClones[anchor] = nil
	end
	local grappleId = equippedGrappleId()
	local source = findDisplayModel(grappleId)
	if source == nil then
		return
	end
	if whenPartsArrive(source, function()
		refreshShowcase(anchor)
	end) then
		return
	end
	local clone = cloneDisplay(source, num(anchor:GetAttribute("Scale"), 1.7))
	clone.Name = "EquippedShowcaseGrapple"
	clone:PivotTo(anchor.CFrame)
	clone:SetAttribute("SpinSpeed", num(anchor:GetAttribute("SpinSpeed"), 15))
	clone.Parent = anchor.Parent
	showcaseClones[anchor] = clone
	addSpinner(clone, anchor.CFrame)

	local level = num(player:GetAttribute(Constants.ATTRIBUTES.GRAPPLE_LEVEL), 1)
	local gui, content = makeCard(clone)
	cards[clone] = {
		model = clone,
		gui = gui,
		refresh = function()
			fillCard(content, grappleId, "Your grapple", level)
		end,
	}
	cards[clone].refresh()
end

local function refreshAllShowcases()
	for _, anchor in CollectionService:GetTagged(TAGS.EQUIPPED_GRAPPLE_SHOWCASE) do
		refreshShowcase(anchor)
	end
end

-- Stand de la Boutique -----------------------------------------------------------------------------------------

local exhibits: { [Instance]: Model } = {}
local PRICE_REFRESH = 30 -- s : le stand suit la rotation des offres
local PREVIEW_TIMEOUT = 60 -- s : modèles publiés quelques secondes après le démarrage du serveur

local function removeExhibit(anchor: Instance)
	local model = exhibits[anchor]
	if model then
		exhibits[anchor] = nil
		removeSpinner(model)
		model:Destroy()
	end
end

-- Modèle publié `modelName` posé sur l'ancre, dès qu'il est arrivé
local function showExhibit(anchor: BasePart, folderName: string, modelName: string)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(folderName, PREVIEW_TIMEOUT)
		local source = folder and folder:WaitForChild(modelName, PREVIEW_TIMEOUT)
		if source == nil or not source:IsA("Model") or not anchor:IsDescendantOf(Workspace) or exhibits[anchor] then
			return
		end
		task.wait(1) -- toutes les pièces du modèle sont arrivées
		if not anchor:IsDescendantOf(Workspace) or exhibits[anchor] then
			return
		end
		local clone = source:Clone()
		local published, size = clone:GetBoundingBox()
		if size.Y <= 0 then
			return
		end
		local poser = IdlePoser.new(clone, modelName, true)
		local ratio = num(anchor:GetAttribute("PreviewHeight"), 4) / size.Y
		local idle: Idle? = if poser
			then {
				poser = poser,
				origin = CFrame.new((Vector3.new(0, size.Y / 2, 0) - published.Position) * ratio),
				scale = ratio,
				last = os.clock(),
			}
			else nil
		clone:ScaleTo(clone:GetScale() * ratio)
		-- Pivot au centre du bas : l'ancre est le dessus du socle
		local box, scaled = clone:GetBoundingBox()
		clone.PrimaryPart = nil
		clone.WorldPivot = CFrame.new(box.Position - Vector3.new(0, scaled.Y / 2, 0))
		for _, part in clone:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		for _, name in { "SpinSpeed", "BobHeight", "BobSpeed" } do
			clone:SetAttribute(name, anchor:GetAttribute(name))
		end
		clone:PivotTo(anchor.CFrame)
		clone.Parent = anchor.Parent
		exhibits[anchor] = clone
		addSpinner(clone, anchor.CFrame, idle)
	end)
end

-- Stand des monstres payants : celui de l'offre du moment, son nom et son prix (mêmes règles que la Boutique et le serveur)
local function keepOffer(anchor: BasePart, folderName: string, signName: string)
	local function label(name: string): TextLabel?
		local board = anchor.Parent and anchor.Parent:FindFirstChild(name)
		return board and board:FindFirstChildWhichIsA("TextLabel", true)
	end
	local shown = ""
	while anchor:IsDescendantOf(Workspace) do
		local now = Workspace:GetServerTimeNow()
		local offer = PaidMonster.offer(now)
		local def, price = MonsterConfig.get(offer.id), PaidMonster.priceAt(offer.id, now)
		local title, cost = label("MonsterName"), label(signName)
		if def and price and title and cost then
			title.Text = def.displayName:upper()
			cost.Text =
				`EXCLUSIVE · {PremiumConfig.CURRENCY_ICON} {Theme.number(price)} (-{PaidMonsterConfig.OFFER_DISCOUNT}%)`
		end
		if shown ~= offer.id then
			shown = offer.id
			removeExhibit(anchor)
			showExhibit(anchor, folderName, offer.id)
		end
		task.wait(if title and cost then math.clamp(offer.endsAt - now, 1, PRICE_REFRESH) else 1)
	end
end

local function addExhibit(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	local folderName, modelName = anchor:GetAttribute("PreviewFolder"), anchor:GetAttribute("PreviewModel")
	local priceSign = anchor:GetAttribute("PriceSign")
	if typeof(folderName) ~= "string" or typeof(modelName) ~= "string" then
		return
	end
	if typeof(priceSign) == "string" then
		task.spawn(keepOffer, anchor, folderName, priceSign)
	else
		showExhibit(anchor, folderName, modelName)
	end
end

-- Cercle d'invocation ---------------------------------------------------------------------------------------

local function addCircle(instance: Instance)
	if not instance:IsA("BasePart") or circles[instance] then
		return
	end
	local holder = instance.Parent and instance.Parent:FindFirstChild("SummonParticles")
	local emitter = holder and holder:FindFirstChildOfClass("ParticleEmitter")
	circles[instance] = { part = instance, baseColor = instance.Color, light = nil, emitter = emitter, active = false }
end

local function setCircleActive(circle: Circle, active: boolean)
	if circle.active == active then
		return
	end
	circle.active = active
	local emitter = circle.emitter
	if emitter then
		emitter.Enabled = active and not QualityManager.isLow()
	end
	if active and circle.light == nil and not QualityManager.isLow() then
		local light = Instance.new("PointLight")
		light.Color = circle.baseColor
		light.Range = 14
		light.Brightness = 0
		light.Shadows = false
		light.Parent = circle.part
		circle.light = light
	end
	if not active then
		circle.part.Color = circle.baseColor
		local light = circle.light
		if light then
			light:Destroy()
			circle.light = nil
		end
	end
end

local function updateCirclePulse()
	local t = os.clock()
	for instance, circle in circles do
		if instance.Parent == nil then
			circles[instance] = nil
			continue
		end
		if circle.active then
			local pulse = (math.sin(t * 4) + 1) / 2
			circle.part.Color = circle.baseColor:Lerp(Color3.new(1, 1, 1), pulse * 0.45)
			local light = circle.light
			if light then
				light.Brightness = 0.4 + pulse * 1.1
			end
		end
	end
end

-- Presse de l'atelier et étincelles d'amélioration ------------------------------------------------------------

type Piston = {
	model: Model,
	base: CFrame,
	stroke: number,
	period: number,
	flash: BasePart?,
	flashColor: Color3,
	sparks: ParticleEmitter?,
	lastCycle: number,
}
local pistons: { [Instance]: Piston } = {}
local sparkPoints: { [Instance]: BasePart } = {}

local PISTON_DOWN = 0.12 -- part du cycle pour descendre (rapide)
local PISTON_HOLD = 0.22 -- fin de la pause en bas ; ensuite remontée lente
local FLASH_TIME = 0.3 -- s

local function flashPart(part: BasePart, baseColor: Color3)
	part.Color = Color3.new(1, 1, 1)
	task.delay(FLASH_TIME, function()
		part.Color = baseColor
	end)
end

local function addPiston(instance: Instance)
	if not instance:IsA("Model") or pistons[instance] then
		return
	end
	if whenPartsArrive(instance, addPiston) then
		return
	end
	local target = instance.Parent and instance.Parent:FindFirstChild(tostring(instance:GetAttribute("FlashTarget")))
	local flash = if target and target:IsA("BasePart") then target else nil
	pistons[instance] = {
		model = instance,
		base = instance:GetPivot(),
		stroke = num(instance:GetAttribute("Stroke"), 2),
		period = math.max(num(instance:GetAttribute("Period"), 3), 0.5),
		flash = flash,
		flashColor = if flash then flash.Color else Color3.new(1, 1, 1),
		sparks = if flash then flash:FindFirstChildOfClass("ParticleEmitter") else nil,
		lastCycle = -1,
	}
end

local function updatePistons()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local maxDistance = QualityManager.getAnimationDistance()
	local t = os.clock()
	for instance, piston in pistons do
		if instance.Parent == nil then
			pistons[instance] = nil
			continue
		end
		if (piston.base.Position - eye).Magnitude > maxDistance then
			continue
		end
		local cycle = t / piston.period
		local phase = cycle % 1
		local down
		if phase < PISTON_DOWN then
			down = (phase / PISTON_DOWN) ^ 2 -- accélère jusqu'au coup
		elseif phase < PISTON_HOLD then
			down = 1
		else
			down = 1 - (phase - PISTON_HOLD) / (1 - PISTON_HOLD)
		end
		piston.model:PivotTo(piston.base * CFrame.new(0, -piston.stroke * down, 0))
		-- Un coup par cycle, au moment où le vérin touche le bas
		local index = math.floor(cycle)
		if phase >= PISTON_DOWN and index ~= piston.lastCycle then
			piston.lastCycle = index
			local flash = piston.flash
			if flash then
				flashPart(flash, piston.flashColor)
			end
			local sparks = piston.sparks
			if sparks and not QualityManager.isLow() then
				sparks:Emit(12)
			end
		end
	end
end

local function addSparkPoint(instance: Instance)
	if instance:IsA("BasePart") then
		sparkPoints[instance] = instance
	end
end

-- Amélioration réussie (annoncée par le serveur) : gerbe d'étincelles sur l'enclume et coup de presse lumineux
local function onUpgraded()
	if QualityManager.isLow() then
		return
	end
	for instance, part in sparkPoints do
		if instance.Parent == nil then
			sparkPoints[instance] = nil
			continue
		end
		local emitter = part:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter:Emit(60)
		end
	end
	for _, piston in pistons do
		local flash = piston.flash
		if flash then
			flashPart(flash, piston.flashColor)
		end
	end
end

-- Enseigne à ampoules ---------------------------------------------------------------------------------------

local function addMarquee(instance: Instance)
	if not instance:IsA("Model") or marquees[instance] then
		return
	end
	if whenPartsArrive(instance, addMarquee) then
		return
	end
	local parts: { BasePart } = {}
	for _, child in instance:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	table.sort(parts, function(a: BasePart, b: BasePart): boolean
		return num(a:GetAttribute("Order"), 0) < num(b:GetAttribute("Order"), 0)
	end)
	local bulbs: { Bulb } = {}
	for _, part in parts do
		table.insert(bulbs, { part = part, on = part.Color, off = part.Color:Lerp(Color3.fromRGB(70, 50, 70), 0.7) })
	end
	marquees[instance] = { model = instance, bulbs = bulbs, speed = num(instance:GetAttribute("Speed"), 6), step = -1 }
end

local function updateMarquees()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local maxDistance = QualityManager.getAnimationDistance()
	for instance, marquee in marquees do
		if instance.Parent == nil then
			marquees[instance] = nil
			continue
		end
		if (marquee.model:GetPivot().Position - eye).Magnitude > maxDistance then
			continue
		end
		-- On ne repeint que quand la vague avance d'un cran (pas à chaque frame)
		local step = math.floor(os.clock() * marquee.speed)
		if step == marquee.step then
			continue
		end
		marquee.step = step
		for i, bulb in marquee.bulbs do
			bulb.part.Color = if (i - step) % MARQUEE_GROUP < 2 then bulb.on else bulb.off
		end
	end
end

-- Cabine d'essayage (aperçu des styles de corde) -------------------------------------------------------------

local function showPreviewStyle(preview: Preview)
	local style = PremiumConfig.STYLES[STYLE_ORDER[preview.index]]
	if style == nil then
		return
	end
	local rope = Color3.fromRGB(style.rope[1], style.rope[2], style.rope[3])
	local projectile = Color3.fromRGB(style.projectile[1], style.projectile[2], style.projectile[3])
	if preview.beam then
		preview.beam.Color = ColorSequence.new(rope)
	end
	if preview.ball then
		preview.ball.Color = projectile
	end
	if preview.ropeFx then
		preview.ropeFx:destroy()
	end
	preview.ropeFx = RopeFx.new(preview.anchor.Parent or Workspace, style.id)
	if preview.label then
		local rarity = RarityConfig.get(style.rarity)
		preview.label.Text = `{style.displayName}\n{rarity.displayName} · {style.effect}`
		preview.label.TextColor3 = rarity.color
	end
end

local function closePreview(preview: Preview)
	if preview.clone then
		removeSpinner(preview.clone)
		preview.clone:Destroy()
		preview.clone = nil
	end
	if preview.ball then
		preview.ball:Destroy() -- emporte le faisceau et l'étiquette
		preview.ball = nil
		preview.beam = nil
		preview.label = nil
	end
	if preview.ropeFx then
		preview.ropeFx:destroy()
		preview.ropeFx = nil
	end
end

local function openPreview(preview: Preview)
	local anchor = preview.anchor
	local source = findDisplayModel(equippedGrappleId())
	if source == nil or source:FindFirstChildWhichIsA("BasePart") == nil then
		return -- grappin pas encore arrivé : on réessaiera au prochain contrôle des distances
	end
	local scale = num(anchor:GetAttribute("Scale"), 1.3)
	local clone = cloneDisplay(source, scale)
	clone.Name = "StylePreviewGrapple"
	clone:PivotTo(anchor.CFrame)
	clone:SetAttribute("SpinSpeed", 25)
	clone.Parent = anchor.Parent
	addSpinner(clone, anchor.CFrame)
	preview.clone = clone

	-- Projectile suspendu sous le crochet, relié à la tête du grappin par la corde
	local topName = anchor:GetAttribute("RopeTop")
	local top = if typeof(topName) == "string" and anchor.Parent then anchor.Parent:FindFirstChild(topName) else nil
	local topPosition = if top and top:IsA("BasePart") then top.Position else anchor.Position + Vector3.new(0, 5, 0)
	local ball = Instance.new("Part")
	ball.Name = "StylePreviewProjectile"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(0.7, 0.7, 0.7)
	ball.Material = Enum.Material.Neon
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Position = topPosition - Vector3.new(0, 0.6, 0)
	ball.Parent = anchor.Parent
	local ballAttachment = Instance.new("Attachment")
	ballAttachment.Parent = ball
	local headAttachment = Instance.new("Attachment")
	headAttachment.Parent = ball
	headAttachment.WorldPosition = anchor.Position + Vector3.new(0, 2.2 * scale / 1.3, 0)
	local beam = Instance.new("Beam")
	beam.Attachment0 = headAttachment
	beam.Attachment1 = ballAttachment
	beam.Width0 = 0.18
	beam.Width1 = 0.18
	beam.FaceCamera = true
	beam.LightEmission = 0.6
	beam.Parent = ball

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 54)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.1, 0)
	gui.LightInfluence = 0
	gui.Adornee = ball
	gui.Parent = ball
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_BOLD
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3
	label.Parent = gui

	preview.ball = ball
	preview.beam = beam
	preview.label = label
	preview.ropeTop = headAttachment
	showPreviewStyle(preview)
end

local function nextPreviewStyle(preview: Preview)
	preview.index = preview.index % #STYLE_ORDER + 1
	preview.switchedAt = os.clock()
	showPreviewStyle(preview)
end

local function addPreview(instance: Instance)
	if not instance:IsA("BasePart") or previews[instance] or #STYLE_ORDER == 0 then
		return
	end
	local preview: Preview = { anchor = instance, index = 1, switchedAt = os.clock() }
	previews[instance] = preview
	-- Invite locale (jamais vue par le serveur) : passer au style suivant sans attendre
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Next style"
	prompt.ObjectText = "Fitting room"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = instance
	prompt.Triggered:Connect(function()
		nextPreviewStyle(preview)
	end)
end

local function refreshAllPreviews()
	for _, preview in previews do
		closePreview(preview) -- rouvert avec le nouveau grappin au prochain contrôle des distances
	end
end

local function updatePreviews(position: Vector3?)
	for instance, preview in previews do
		if instance.Parent == nil then
			closePreview(preview)
			previews[instance] = nil
			continue
		end
		local near = position ~= nil and (preview.anchor.Position - position).Magnitude <= PREVIEW_DISTANCE
		if near and preview.clone == nil then
			preview.switchedAt = os.clock()
			openPreview(preview)
		elseif not near and preview.clone then
			closePreview(preview)
		elseif near and os.clock() - preview.switchedAt >= PREVIEW_CYCLE then
			nextPreviewStyle(preview)
		end
	end
end

local function updateRopes()
	for _, preview in previews do
		local ropeFx, top, ball = preview.ropeFx, preview.ropeTop, preview.ball
		if ropeFx and top and ball then
			ropeFx:update({ top.WorldPosition, ball.Position }, ball.Position)
		end
	end
end

-- Lumières qui pulsent ---------------------------------------------------------------------------------------

local function addPulseLight(instance: Instance)
	if not instance:IsA("BasePart") or pulseLights[instance] then
		return
	end
	local light = instance:FindFirstChildWhichIsA("Light")
	if light == nil then
		return
	end
	pulseLights[instance] = {
		part = instance,
		light = light,
		min = num(instance:GetAttribute("MinBrightness"), 0.4),
		max = num(instance:GetAttribute("MaxBrightness"), 2),
		period = math.max(num(instance:GetAttribute("Period"), 2.5), 0.1),
	}
end

local function updatePulseLights()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local maxDistance = QualityManager.getAnimationDistance()
	local t = os.clock()
	for instance, pulse in pulseLights do
		if instance.Parent == nil then
			pulseLights[instance] = nil
			continue
		end
		if (pulse.part.Position - eye).Magnitude > maxDistance then
			continue
		end
		local wave = 0.5 + 0.5 * math.sin(t * 2 * math.pi / pulse.period)
		pulse.light.Brightness = pulse.min + (pulse.max - pulse.min) * wave
	end
end

-- Confettis ---------------------------------------------------------------------------------------------------

local function addConfettiZone(instance: Instance)
	if not instance:IsA("BasePart") or confettiZones[instance] then
		return
	end
	local emitter = instance:FindFirstChildWhichIsA("ParticleEmitter")
	if emitter == nil then
		return
	end
	confettiZones[instance] = { part = instance, emitter = emitter, inside = false, lastBurst = -math.huge }
end

local function updateConfetti(position: Vector3?)
	for instance, zone in confettiZones do
		if instance.Parent == nil then
			confettiZones[instance] = nil
			continue
		end
		local inside = false
		if position then
			local localPosition = zone.part.CFrame:PointToObjectSpace(position)
			local half = zone.part.Size / 2
			inside = math.abs(localPosition.X) <= half.X
				and math.abs(localPosition.Y) <= half.Y
				and math.abs(localPosition.Z) <= half.Z
		end
		-- Une gerbe à l'entrée seulement (pas en continu), et rien en effets réduits
		if inside and not zone.inside and os.clock() - zone.lastBurst >= CONFETTI_COOLDOWN then
			zone.lastBurst = os.clock()
			if not QualityManager.isLow() then
				zone.emitter:Emit(num(instance:GetAttribute("Burst"), 50))
			end
		end
		zone.inside = inside
	end
end

-- PNJ qui saluent -------------------------------------------------------------------------------------------

local function addWavingNpc(instance: Instance)
	if not instance:IsA("Model") or wavingNpcs[instance] then
		return
	end
	if whenPartsArrive(instance, addWavingNpc) then
		return
	end
	local arm = instance:FindFirstChild("ArmR")
	local head = instance:FindFirstChild("Head")
	if not (arm and arm:IsA("BasePart") and head and head:IsA("BasePart")) then
		return
	end
	-- Le visage (Decal de la tête) donne l'avant du PNJ, quelle que soit l'orientation du modèle
	local decal = head:FindFirstChildWhichIsA("Decal")
	local forward = if decal
		then head.CFrame:VectorToWorldSpace(Vector3.FromNormalId(decal.Face))
		else instance:GetPivot().LookVector
	forward = Vector3.new(forward.X, 0, forward.Z)
	if forward.Magnitude < 1e-3 then
		return
	end
	forward = forward.Unit
	local right = forward:Cross(Vector3.yAxis)
	local parts: { BasePart } = { arm }
	local hand = instance:FindFirstChild("HandR")
	if hand and hand:IsA("BasePart") then
		table.insert(parts, hand)
	end
	local bases: { CFrame } = {}
	for _, part in parts do
		table.insert(bases, part.CFrame)
	end
	-- Bulle de dialogue (cachée hors du salut)
	local bubble: BillboardGui? = nil
	local greeting = instance:GetAttribute("Greeting")
	if typeof(greeting) == "string" and greeting ~= "" then
		local gui = Instance.new("BillboardGui")
		gui.Name = "GreetingBubble"
		gui.Size = UDim2.fromOffset(190, 46)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 40
		gui.Enabled = false
		gui.Adornee = head
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.Parent = gui
		Theme.corner(frame)
		Theme.outline(frame)
		local text = Instance.new("TextLabel")
		text.Size = UDim2.new(1, -12, 1, -8)
		text.Position = UDim2.fromOffset(6, 4)
		text.BackgroundTransparency = 1
		text.Font = Theme.FONT_BOLD
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(40, 30, 50)
		text.Text = greeting
		text.Parent = frame
		gui.Parent = head
		bubble = gui
	end
	wavingNpcs[instance] = {
		bubble = bubble,
		model = instance,
		parts = parts,
		bases = bases,
		shoulder = arm.Position + Vector3.new(0, arm.Size.Y / 2, 0),
		forward = forward,
		side = if (arm.Position - head.Position):Dot(right) < 0 then -1 else 1,
		near = false,
		lastWave = -math.huge,
	}
end

local function updateWavingNpcs()
	local now = os.clock()
	for instance, npc in wavingNpcs do
		local startedAt = npc.startedAt
		if startedAt == nil then
			continue
		end
		if instance.Parent == nil then
			wavingNpcs[instance] = nil
			continue
		end
		local t = (now - startedAt) / WAVE_DURATION
		if t >= 1 then
			for index, part in npc.parts do
				part.CFrame = npc.bases[index]
			end
			if now - startedAt >= WAVE_DURATION + BUBBLE_EXTRA then
				if npc.bubble then
					npc.bubble.Enabled = false
				end
				npc.startedAt = nil
			end
			continue
		end
		-- Monte, agite la main, redescend
		local envelope = math.clamp(math.min(t / 0.2, (1 - t) / 0.2), 0, 1)
		local angle = envelope * (WAVE_ANGLE + math.sin(now * 14) * WAVE_SWING)
		-- Rotation autour de l'axe avant, au niveau de l'épaule ; le signe envoie le bras vers son côté
		local rotation = CFrame.new(npc.shoulder)
			* CFrame.fromAxisAngle(npc.forward, -npc.side * angle)
			* CFrame.new(-npc.shoulder)
		for index, part in npc.parts do
			part.CFrame = rotation * npc.bases[index]
		end
	end
end

local function updateWaveTriggers(position: Vector3?)
	local now = os.clock()
	for instance, npc in wavingNpcs do
		local near = false
		if position and instance.Parent then
			local offset = position - npc.shoulder
			near = Vector3.new(offset.X, 0, offset.Z).Magnitude <= WAVE_DISTANCE and math.abs(offset.Y) <= 6
		end
		if near and not npc.near and npc.startedAt == nil and now - npc.lastWave >= WAVE_COOLDOWN then
			npc.startedAt = now
			npc.lastWave = now
			if npc.bubble then
				npc.bubble.Enabled = true
			end
		end
		npc.near = near
	end
end

-- Feux d'artifice ---------------------------------------------------------------------------------------------

local function addLauncher(instance: Instance)
	if not instance:IsA("BasePart") or launchers[instance] then
		return
	end
	local interval = math.max(num(instance:GetAttribute("Interval"), 30), 5)
	launchers[instance] = {
		part = instance,
		interval = interval,
		height = num(instance:GetAttribute("Height"), 16),
		nextAt = os.clock() + math.random() * interval, -- deux lanceurs ne partent pas en même temps
	}
end

local function newEffectPart(name: string, position: Vector3, size: number, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = position
	part.Parent = Workspace
	return part
end

local function launchRocket(from: Vector3, height: number)
	local color = FIREWORK_COLORS[math.random(1, #FIREWORK_COLORS)]
	local rocket = newEffectPart("FireworkRocket", from, 0.4, color)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.2, 0)
	a0.Parent = rocket
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.2, 0)
	a1.Parent = rocket
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.4
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = rocket
	local target = from + Vector3.new(math.random(-30, 30) / 10, height, math.random(-30, 30) / 10)
	local tween = TweenService:Create(
		rocket,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = target }
	)
	tween.Completed:Connect(function()
		rocket.Transparency = 1
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		burst.Enabled = false
		burst.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		burst.LightEmission = 1
		burst.Size = NumberSequence.new(0.6, 0)
		burst.Lifetime = NumberRange.new(0.8, 1.3)
		burst.Speed = NumberRange.new(12, 18)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Drag = 2.5
		burst.Acceleration = Vector3.new(0, -6, 0)
		burst.Parent = rocket
		burst:Emit(70)
		Debris:AddItem(rocket, 2)
	end)
	tween:Play()
end

local function updateLaunchers()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local now = os.clock()
	for instance, launcher in launchers do
		if instance.Parent == nil then
			launchers[instance] = nil
			continue
		end
		if now < launcher.nextAt then
			continue
		end
		launcher.nextAt = now + launcher.interval
		local origin = launcher.part.Position
		if QualityManager.isLow() or (origin - camera.CFrame.Position).Magnitude > FIREWORK_DISTANCE then
			continue
		end
		-- Une petite salve de trois fusées
		for shot = 0, 2 do
			task.delay(shot * 0.35, launchRocket, origin, launcher.height + shot * 2)
		end
	end
end

-- Dalles du quartier des portails ------------------------------------------------------------------------------

local function addGlowTile(instance: Instance)
	local worldId = instance:GetAttribute("WorldId")
	if not instance:IsA("BasePart") or typeof(worldId) ~= "string" or glowTiles[instance] then
		return
	end
	glowTiles[instance] = {
		part = instance,
		worldId = worldId,
		material = instance.Material,
		transparency = instance.Transparency,
		lit = false,
	}
end

-- Monde dont le joueur occupe l'esplanade (PortalPad, enfant d'une arche portant WorldId), ou nil.
local function portalUnder(position: Vector3?): string?
	if position == nil then
		return nil
	end
	for _, pad in CollectionService:GetTagged(TAGS.PORTAL_PAD) do
		if pad:IsA("BasePart") then
			local localPosition = pad.CFrame:PointToObjectSpace(position)
			local worldId = pad.Parent and pad.Parent:GetAttribute("WorldId")
			if
				typeof(worldId) == "string"
				and math.abs(localPosition.X) <= pad.Size.X / 2
				and math.abs(localPosition.Z) <= pad.Size.Z / 2
				and math.abs(localPosition.Y) <= PORTAL_PAD_HEIGHT
			then
				return worldId
			end
		end
	end
	return nil
end

local function updateGlowTiles(position: Vector3?)
	if next(glowTiles) == nil then
		return
	end
	local active = portalUnder(position)
	for instance, tile in glowTiles do
		if instance.Parent == nil then
			glowTiles[instance] = nil
			continue
		end
		local lit = tile.worldId == active
		if lit ~= tile.lit then
			tile.lit = lit
			tile.part.Material = if lit then Enum.Material.Neon else tile.material
			tile.part.Transparency = if lit then 0 else tile.transparency
		end
	end
end

-- Distances (toutes les CHECK_INTERVAL secondes) --------------------------------------------------------------

local function checkDistances()
	local position = rootPosition()
	for _, circle in circles do
		local active = false
		if position then
			local offset = position - circle.part.Position
			active = Vector3.new(offset.X, 0, offset.Z).Magnitude <= num(circle.part:GetAttribute("Radius"), 10)
				and math.abs(offset.Y) <= CIRCLE_HEIGHT
		end
		setCircleActive(circle, active)
	end
	for instance, card in cards do
		if instance.Parent == nil then
			cards[instance] = nil
			continue
		end
		card.gui.Enabled = position ~= nil and (card.model:GetPivot().Position - position).Magnitude <= STATS_DISTANCE
	end
	updatePreviews(position)
	updateConfetti(position)
	updateWaveTriggers(position)
	updateLaunchers()
	updateGlowTiles(position)
	ShopAmbience.update(position)
end

local function watchTag(tag: string, added: (Instance) -> (), removed: ((Instance) -> ())?)
	CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	if removed then
		CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
	end
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

function HubDecorController.init() end

function HubDecorController.start()
	-- La map arrive par morceaux : un Model tagué peut être vu avant ses pièces. On attend la fin du chargement
	-- (sinon pivots et fiches de stats seraient calculés sur un modèle vide).
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	watchTag(TAGS.DECOR_SPIN, function(instance)
		addSpinner(instance)
	end, removeSpinner)
	watchTag(TAGS.DECOR_SWAY, addSway)
	watchTag(TAGS.TITAN_EYE, TitanEye.add, TitanEye.remove)
	watchTag(TAGS.PODIUM_SPOT, PodiumStars.add, PodiumStars.remove)
	watchTag(TAGS.ENERGY_LINE, addEnergyLine)
	watchTag(TAGS.GRAPPLE_DISPLAY, addDisplay, removeDisplay)
	watchTag(TAGS.SUMMON_CIRCLE, addCircle)
	watchTag(TAGS.EQUIPPED_GRAPPLE_SHOWCASE, refreshShowcase)
	watchTag(TAGS.MODEL_SHOWCASE, addExhibit, removeExhibit)
	watchTag(TAGS.DECOR_PISTON, addPiston)
	watchTag(TAGS.UPGRADE_SPARK_POINT, addSparkPoint)
	watchTag(TAGS.MARQUEE_LIGHTS, addMarquee)
	watchTag(TAGS.STYLE_PREVIEW, addPreview)
	watchTag(TAGS.PULSE_LIGHT, addPulseLight)
	watchTag(TAGS.CONFETTI_ZONE, addConfettiZone)
	watchTag(TAGS.WAVING_NPC, addWavingNpc)
	watchTag(TAGS.FIREWORK_LAUNCHER, addLauncher)
	watchTag(TAGS.PORTAL_GLOW_TILE, addGlowTile)
	Remotes.getEvent("ProgressEvent").OnClientEvent:Connect(function(kind: unknown)
		if kind == "Upgraded" then
			onUpgraded()
		end
	end)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE):Connect(function()
		refreshAllShowcases()
		refreshAllPreviews()
	end)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.GRAPPLE_LEVEL):Connect(refreshAllShowcases)

	local sinceDecor = 0
	RunService.RenderStepped:Connect(function(dt)
		-- Mode Performance : décor animé moins souvent (chaque PivotTo déplace un modèle entier)
		sinceDecor += dt
		if sinceDecor < QualityManager.getDecorInterval() then
			return
		end
		TitanEye.update(sinceDecor)
		farElapsed += sinceDecor
		farTurn = farElapsed >= FAR_INTERVAL
		if farTurn then
			farElapsed = 0
		end
		sinceDecor = 0
		updateSpinners()
		updateSways()
		updateEnergyLines()
		updateCirclePulse()
		updatePistons()
		updateMarquees()
		updateRopes()
		updatePulseLights()
		updateWavingNpcs()
	end)
	task.spawn(function()
		while true do
			checkDistances()
			task.wait(CHECK_INTERVAL)
		end
	end)
end

return HubDecorController
