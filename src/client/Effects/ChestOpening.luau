--!strict
-- ChestOpening : séquence d'ouverture plein écran (œuf de familier, coffre étoilé), en trois temps :
-- 1. anticipation : le joueur touche l'œuf, il tremble, se comprime, la lumière sort des fissures et annonce la rareté ;
-- 2. choc : ouverture brusque, image figée un instant, flash, étincelles, caméra ;
-- 3. retombée : les cartes jaillissent en arc et se posent en éventail devant un halo qui reste.
-- Essai : menu Test > « Séquence d'ouverture ». Rien n'est décidé ici : le butin est déjà accordé par le serveur. Réglages : OpeningConfig ; règles : OpeningLogic.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Haptics = require(script.Parent.Haptics)
local OpeningConfig = require(ReplicatedStorage.Shared.Config.OpeningConfig)
local OpeningLogic = require(ReplicatedStorage.Shared.Modules.OpeningLogic)
local QualityManager = require(script.Parent.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SummonArtConfig = require(ReplicatedStorage.Shared.Config.SummonArtConfig)
local Theme = require(script.Parent.Parent.UI.Theme)
local TouchLayout = require(script.Parent.Parent.UI.TouchLayout)
local Window = require(script.Parent.Parent.UI.Window)

export type Card = {
	rarity: string,
	draw: (card: Frame) -> (), -- dessine le butin dans une carte de CARD_SIZE
}

export type Spec = {
	kind: "Egg" | "Chest",
	cards: { Card },
	fakeOut: boolean?, -- aperçu du menu Test : force ou interdit la fausse alerte
	onDone: () -> (),
}

type Spark = { frame: Frame, x: number, y: number, vx: number, vy: number, life: number, total: number, spin: number }
type Flying = {
	frame: Frame,
	scale: UIScale,
	slot: OpeningLogic.Slot,
	delay: number,
	launched: boolean,
	landed: boolean,
	best: boolean,
}

local ChestOpening = {}

local CARD_SIZE = Vector2.new(136, 200)
local GRAVITY = 1500 -- pixels / s², pour un écran de 700 pixels de haut
local NEUTRAL = Color3.fromRGB(255, 244, 214) -- lueur avant l'annonce de la rareté
local ZOOM_BIND = "HookHuntersZoomPunch"
local DIM = 0.35 -- transparence du voile sombre

ChestOpening.CARD_SIZE = CARD_SIZE

local CAPTURING = Constants.ATTRIBUTES.IS_CAPTURING
local playing = false

-- Coup de zoom : le champ de vision se resserre d'un coup puis revient. Ajouté après la caméra du jeu et retiré à
-- l'image suivante, sans jamais écraser le réglage du sprint.
local function zoomPunch(degrees: number)
	local offset = degrees
	local applied, before = nil :: number?, 0
	RunService:UnbindFromRenderStep(ZOOM_BIND)
	RunService:BindToRenderStep(ZOOM_BIND, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local base = if applied and math.abs(camera.FieldOfView - applied) < 0.01 then before else camera.FieldOfView
		offset *= math.exp(-5 * dt)
		if offset < 0.05 then
			camera.FieldOfView = base
			RunService:UnbindFromRenderStep(ZOOM_BIND)
			return
		end
		before = base
		camera.FieldOfView = base - offset
		applied = camera.FieldOfView
	end)
end

local function bloomPunch(intensity: number)
	if intensity <= 0 then
		return
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "OpeningBloom"
	bloom.Threshold = 0.8
	bloom.Size = 40
	bloom.Intensity = intensity
	bloom.Parent = Lighting
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		bloom.Intensity -= intensity * dt / 0.7
		if bloom.Intensity <= 0.01 then
			connection:Disconnect()
			bloom:Destroy()
		end
	end)
end

local function image(parent: Instance, name: string, id: string, zIndex: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Image = id
	label.ZIndex = zIndex
	label.Parent = parent
	return label
end

local function title(parent: Instance, name: string, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_TITLE
	label.Text = ""
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextSize = size
	label.ZIndex = 9
	label.Parent = parent
	Theme.stroke(label, 3)
	return label
end

local function promptText(kind: string): string
	local target = if kind == "Egg" then "the egg" else "the chest"
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return `Tap {target} to open it!`
	elseif input == Enum.PreferredInput.Gamepad then
		return `Confirm to open {target}!`
	end
	return `Click {target} to open it!`
end

function ChestOpening.isPlaying(): boolean
	return playing
end

-- Précharge les images : la première ouverture ne doit pas montrer un coffre vide
function ChestOpening.preload()
	task.spawn(function()
		local ids: { string } = {}
		for _, id in SummonArtConfig :: any do
			table.insert(ids, id)
		end
		pcall(function()
			ContentProvider:PreloadAsync(ids)
		end)
	end)
end

-- Joue la séquence. Renvoie faux (sans rien faire) si une autre est en cours ou s'il n'y a rien à montrer.
function ChestOpening.play(spec: Spec): boolean
	local player = Players.LocalPlayer
	if playing or #spec.cards == 0 or player:GetAttribute(CAPTURING) == true then
		return false
	end
	playing = true

	local rarities: { string } = {}
	for _, card in spec.cards do
		table.insert(rarities, card.rarity)
	end
	local rng = Random.new()
	local plan = OpeningLogic.plan(OpeningLogic.best(rarities), rng, spec.fakeOut)
	local level = OpeningLogic.level(plan.final)
	-- Confort : tremblement coupé dans les Options = ni secousse, ni zoom, flash très doux
	local calm = not CameraShake.isEnabled()
	local reduced = QualityManager.isLow()
	local minimal = QualityManager.getLevel() == "minimal"

	local gui = Instance.new("ScreenGui")
	gui.Name = "ChestOpening"
	gui.DisplayOrder = 60
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Voile sombre qui reçoit tous les clics : rien ne passe au jeu pendant la séquence
	local veil = Instance.new("TextButton")
	veil.Name = "Veil"
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.Modal = true
	veil.BackgroundColor3 = Color3.fromRGB(8, 8, 26)
	veil.BackgroundTransparency = DIM
	veil.BorderSizePixel = 0
	veil.Selectable = true
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = gui

	local rays = image(gui, "Rays", SummonArtConfig.RAYS, 2)
	local glow = image(gui, "Glow", SummonArtConfig.GLOW, 2)
	rays.ImageTransparency = 1
	local isEgg = spec.kind == "Egg"
	local body = image(gui, "Body", if isEgg then SummonArtConfig.EGG_BOTTOM else SummonArtConfig.CHEST, 3)
	local lid = image(gui, "Lid", if isEgg then SummonArtConfig.EGG_TOP else SummonArtConfig.CHEST_OPEN, 4)
	lid.Visible = isEgg -- coffre : image ouverte, montrée au moment du choc
	local cracks = image(gui, "Cracks", if isEgg then SummonArtConfig.EGG_CRACKS else SummonArtConfig.CHEST_GLOW, 5)
	cracks.ImageTransparency = 1

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 8
	flash.Parent = gui

	local announce = title(gui, "Announce", 40)
	announce.Position = UDim2.fromScale(0.5, 0.11)
	local announceScale = Instance.new("UIScale")
	announceScale.Parent = announce
	local prompt = title(gui, "Prompt", 26)
	prompt.Position = UDim2.fromScale(0.5, 0.88)
	prompt.Text = promptText(spec.kind)

	local skip = Window.button(gui, { text = ":play_light: Skip", enabled = true, color = Theme.COLORS.GREY })
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -24, 1, -24)
	skip.Size = UDim2.fromOffset(130, 46)
	skip.ZIndex = 10
	local continue = Window.button(gui, { text = "Continue", enabled = true, color = Theme.COLORS.GREEN })
	continue.Name = "Continue"
	continue.AnchorPoint = Vector2.new(0.5, 1)
	continue.Position = UDim2.new(0.5, 0, 1, -16)
	continue.Size = UDim2.fromOffset(220, 48)
	continue.TextSize = 22
	continue.ZIndex = 10
	continue.Visible = false
	if TouchLayout.isPhone() then
		-- Au milieu, il couvrirait la rangée du bas
		continue.AnchorPoint, continue.Position = skip.AnchorPoint, skip.Position
		continue.Size, continue.TextSize = UDim2.fromOffset(140, 46), 20
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local phase: "Idle" | "Charge" | "Hit" | "Fan" = "Idle"
	local clock = 0 -- temps passé dans la phase
	local total = 0
	local speed = 1
	local wobble = 0
	local announced: string? = nil
	local surged = false
	local color = NEUTRAL
	local flashLevel = 0
	local popLevel = 0 -- sursaut de l'annonce
	local kick = 0 -- sursaut du coffre
	local sparks: { Spark } = {}
	local pool: { Frame } = {}
	local leak = 0 -- étincelles en attente pendant la montée
	local flying: { Flying } = {}
	local hum: Sound? = nil
	local lidX, lidY, lidVx, lidVy, lidSpin, lidRotation = 0, 0, 0, 0, 0, 0
	local connections: { RBXScriptConnection } = {}

	local function size(): Vector2
		return gui.AbsoluteSize
	end
	-- Hauteur du dessin de l'œuf / du coffre, en pixels
	local function bodyHeight(): number
		return math.min(size().Y * 0.56, size().X * 0.7)
	end
	local function center(): Vector2
		return Vector2.new(size().X / 2, size().Y * 0.5)
	end

	local function finish()
		if not playing then
			return
		end
		playing = false
		for _, connection in connections do
			connection:Disconnect()
		end
		if hum then
			hum:Destroy()
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		if player:GetAttribute(CAPTURING) ~= true then
			SoundPlayer.setCapturing(false)
		end
		gui:Destroy()
		spec.onDone()
	end

	-- Étincelles : petits carrés (style en blocs) soumis à la gravité, réutilisés
	local function burst(count: number, from: Vector2, power: number, tint: Color3)
		local unit = size().Y / 700
		for _ = 1, QualityManager.burstCount(count) do
			local frame: Frame = table.remove(pool) or Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.BorderSizePixel = 0
			frame.ZIndex = 7
			frame.Parent = gui
			local side = rng:NextNumber(5, 13) * unit
			frame.Size = UDim2.fromOffset(side, side)
			frame.BackgroundColor3 = tint:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.6))
			frame.Visible = true
			local angle = rng:NextNumber(-math.pi, math.pi)
			local force = power * rng:NextNumber(0.35, 1) * unit
			local life = rng:NextNumber(0.5, 1.1)
			table.insert(sparks, {
				frame = frame,
				x = from.X,
				y = from.Y,
				vx = math.cos(angle) * force,
				vy = math.sin(angle) * force - 260 * unit,
				life = life,
				total = life,
				spin = rng:NextNumber(-400, 400),
			})
		end
	end

	local function stepSparks(dt: number)
		local unit = size().Y / 700
		for index = #sparks, 1, -1 do
			local s = sparks[index]
			s.life -= dt
			if s.life <= 0 then
				s.frame.Visible = false
				table.insert(pool, s.frame)
				sparks[index] = sparks[#sparks]
				sparks[#sparks] = nil
			else
				s.vy += GRAVITY * unit * dt
				s.x += s.vx * dt
				s.y += s.vy * dt
				s.frame.Position = UDim2.fromOffset(s.x, s.y)
				s.frame.Rotation += s.spin * dt
				s.frame.BackgroundTransparency = 1 - math.min(1, s.life / s.total * 2)
			end
		end
	end

	local function shake(force: number)
		local camera = Workspace.CurrentCamera
		if camera and not minimal then
			CameraShake.impulse(camera.Focus.Position, force, 1000, 0.45)
		end
	end

	local function setAnnounce(rarity: string)
		local info = RarityConfig.get(rarity)
		announced = rarity
		color = info.color
		announce.Text = `{info.displayName}!`
		announce.TextColor3 = Theme.lighten(info.color, 0.25)
		popLevel = 1
	end

	-- Cartes : la meilleure sort en dernier et prend la meilleure place
	local function launchCards()
		local order: { number } = {}
		for index in spec.cards do
			table.insert(order, index)
		end
		table.sort(order, function(a, b)
			local la = OpeningLogic.level(spec.cards[a].rarity).order
			local lb = OpeningLogic.level(spec.cards[b].rarity).order
			return if la ~= lb then la > lb else a < b
		end)
		local slots = OpeningLogic.fan(#order)
		for rank, index in order do
			local card = spec.cards[index]
			local info = RarityConfig.get(card.rarity)
			local frame = Instance.new("Frame")
			frame.Name = "Card"
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
			frame.BackgroundColor3 = Theme.darken(info.color, 0.5)
			frame.Visible = false
			frame.ZIndex = 6
			frame.Parent = gui
			Theme.corner(frame, 12)
			Theme.outline(frame, info.color, 3)
			local scale = Instance.new("UIScale")
			scale.Parent = frame
			card.draw(frame)
			table.insert(flying, {
				frame = frame,
				scale = scale,
				slot = slots[rank],
				delay = (#order - rank) * OpeningConfig.CARD_DELAY,
				launched = false,
				landed = false,
				best = rank == 1,
			})
		end
	end

	local function open(quiet: boolean)
		phase, clock = "Hit", 0
		if hum then
			hum:Destroy()
			hum = nil
		end
		setAnnounce(plan.final)
		prompt.Visible = false
		cracks.Visible = false
		lid.Visible = true
		body.Visible = isEgg
		lidVx = rng:NextNumber(-160, 160)
		lidVy = -900
		lidSpin = rng:NextNumber(200, 420) * (if lidVx < 0 then -1 else 1)
		SoundPlayer.play(level.chime)
		launchCards()
		if quiet then
			return -- animation passée : ni choc, ni flash
		end
		SoundPlayer.play(OpeningConfig.AUDIO.impact)
		SoundPlayer.play(if isEgg then "OpeningCrack" else "OpeningLatch")
		Haptics.play("Hook")
		flashLevel = level.flash * (if calm or reduced then 0.35 else 1)
		kick = 1
		burst(level.sparks, center(), 900, color)
		shake(level.shake)
		if not calm and not minimal then
			zoomPunch(level.zoom)
		end
		if not reduced then
			bloomPunch(level.bloom)
		end
	end

	local function onContinue()
		if clock > 1 then
			finish()
		end
	end

	-- Premier geste : lance la montée. Ensuite : accélère, puis termine.
	local function onPress()
		if phase == "Idle" then
			phase, clock = "Charge", 0
			prompt.Visible = false
			hum = SoundPlayer.hold(OpeningConfig.AUDIO.charge)
			kick = 0.5
			Haptics.play("Hook")
		elseif phase == "Charge" then
			speed = OpeningConfig.FAST_SPEED
		elseif phase == "Fan" then
			if continue.Visible then
				onContinue()
			else
				clock += 10 -- pose toutes les cartes tout de suite
			end
		end
	end

	local function onSkip()
		if phase == "Idle" or phase == "Charge" then
			open(true)
			phase, clock = "Fan", 10
			skip.Visible = false
		end
	end

	local function placeBody(width: number, height: number, rotation: number, offset: Vector2)
		local base = bodyHeight()
		local ratio = if isEgg then 0.75 else 1
		-- Appuyé sur le sol : quand il se tasse, son bas ne bouge pas
		local at = center() + offset + Vector2.new(0, base * (1 - height) / 2)
		for _, part in { body, cracks, lid } do
			part.Position = UDim2.fromOffset(at.X, at.Y)
			part.Size = UDim2.fromOffset(base * ratio * width, base * height)
			part.Rotation = rotation
		end
	end

	local function placeHalo(at: Vector2, glowSize: number, glowAlpha: number, raysSize: number, raysAlpha: number)
		glow.Position = UDim2.fromOffset(at.X, at.Y)
		glow.Size = UDim2.fromOffset(glowSize, glowSize)
		glow.ImageColor3 = color
		glow.ImageTransparency = 1 - glowAlpha
		rays.Position = glow.Position
		rays.Size = UDim2.fromOffset(raysSize, raysSize)
		rays.ImageColor3 = color
		rays.ImageTransparency = 1 - raysAlpha
		rays.Rotation = total * 14
	end

	local function stepCharge(dt: number)
		local t = clock
		local charge = OpeningLogic.charge(plan, t)
		local rarity = OpeningLogic.rarityAt(plan, t)
		if rarity and rarity ~= announced then
			if announced and not surged then
				-- Fausse alerte : la vraie rareté éclate
				surged = true
				SoundPlayer.play(OpeningConfig.AUDIO.surge)
				flashLevel = 0.3 * (if calm or reduced then 0.4 else 1)
				kick = 1
				shake(level.shake * 0.5)
				burst(math.floor(level.sparks / 2), center(), 650, RarityConfig.get(rarity).color)
			end
			setAnnounce(rarity)
		end
		local fizzling = plan.fakeOut and t >= plan.fizzleAt and t < plan.surgeAt
		if fizzling and announce.TextTransparency == 0 then
			SoundPlayer.play(OpeningConfig.AUDIO.fizzle)
		end
		announce.TextTransparency = if fizzling then 0.55 else 0
		wobble += dt * OpeningLogic.wobbleRate(charge)
		local width, height, rotation = OpeningLogic.pose(wobble, if calm then charge * 0.3 else charge)
		-- Dernier souffle : il se tasse juste avant d'exploser
		local left = plan.openAt - t
		if left < 0.12 then
			local k = 1 - math.max(0, left) / 0.12
			width, height = 1 + 0.18 * k, 1 - 0.2 * k
		end
		local flicker = if fizzling then rng:NextNumber(0, 0.7) else rng:NextNumber(0.85, 1)
		placeBody(width * (1 + kick * 0.12), height * (1 + kick * 0.12), rotation, Vector2.zero)
		cracks.ImageColor3 = Theme.lighten(color, 0.1)
		cracks.ImageTransparency = 1 - math.min(1, 0.25 + charge) * flicker
		local base = bodyHeight()
		placeHalo(
			center(),
			base * (1.3 + charge),
			(0.25 + 0.75 * charge) * flicker,
			base * (1.2 + 1.6 * charge),
			math.max(0, charge - 0.25) * level.rays * flicker
		)
		veil.BackgroundTransparency = DIM - 0.15 * charge
		if hum then
			local pitch = OpeningConfig.CHARGE_PITCH
			hum.PlaybackSpeed = pitch[1] + (pitch[2] - pitch[1]) * charge
		end
		leak += dt * (4 + 40 * charge)
		if leak >= 3 then
			burst(math.floor(leak), center(), 380, color)
			leak = 0
		end
	end

	local function stepCards()
		local screen = size()
		local rows = math.ceil(#flying / OpeningConfig.COLUMNS)
		local columns = math.min(OpeningConfig.COLUMNS, #flying)
		-- Place entre l'annonce et le bouton
		local area = screen.Y * 0.66
		local byHeight = area / rows / (CARD_SIZE.Y * 1.12)
		local byWidth = screen.X * 0.94 / (columns * (CARD_SIZE.X + 14))
		local scale = math.min(byHeight, byWidth, if #flying == 1 then 2.2 else 1.25)
		local middle = screen.Y * 0.51
		local rowHeight = CARD_SIZE.Y * scale * 1.08
		local settled = true
		local haloAt = center()
		for _, card in flying do
			local k = (clock - card.delay) / OpeningConfig.CARD_FLIGHT
			if k < 0 then
				settled = false
				continue
			end
			if not card.launched then
				card.launched = true
				card.frame.Visible = true
				if clock < 5 then
					SoundPlayer.play(OpeningConfig.AUDIO.card)
				end
			end
			local slot = card.slot
			local target = Vector2.new(
				screen.X / 2 + slot.x * (CARD_SIZE.X + 14) * scale,
				middle + (slot.row - (rows - 1) / 2) * rowHeight + slot.drop * CARD_SIZE.Y * scale
			)
			local forward, arc = OpeningLogic.flight(k)
			local at = center():Lerp(target, forward) - Vector2.new(0, arc * screen.Y * 0.2)
			card.frame.Position = UDim2.fromOffset(at.X, at.Y)
			card.frame.Rotation = slot.rotation + (1 - forward) * 200 * (if slot.x < 0 then -1 else 1)
			card.scale.Scale = scale * (0.25 + 0.75 * forward) * (if card.best and #flying > 1 then 1.06 else 1)
			card.frame.ZIndex = if card.best then 7 else 6
			if k < 1 then
				settled = false
			elseif not card.landed then
				card.landed = true
				if card.best and level.order >= 4 and clock < 5 then
					burst(math.floor(level.sparks / 3), target, 500, color)
				end
			end
			if card.best then
				haloAt = at
			end
		end
		local reach = CARD_SIZE.Y * scale
		local pulse = 1 + 0.05 * math.sin(total * 3)
		local fade = math.min(1, clock * 3)
		placeHalo(haloAt, reach * 2.6 * pulse, 0.75 * fade, reach * 3.6, level.rays * fade)
		if settled and not continue.Visible then
			continue.Visible = true
			skip.Visible = false
			clock = 0.6 -- court délai avant qu'un clic n'importe où ferme la vue
			for _, card in flying do
				card.delay = -100 -- déjà posées
			end
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = continue
			end
		end
	end

	local function step(dt: number)
		dt = math.min(dt, 1 / 20)
		total += dt
		clock += dt * (if phase == "Charge" then speed else 1)
		if phase == "Idle" then
			local breath = 0.015 * math.sin(total * 3)
			placeBody(1 - breath, 1 + breath, 0, Vector2.zero)
			local base = bodyHeight()
			placeHalo(center(), base * 1.3, 0.3, base, 0)
			prompt.TextTransparency = 0.25 + 0.25 * math.sin(total * 4)
		elseif phase == "Charge" then
			stepCharge(dt)
			if clock >= plan.openAt then
				open(false)
			end
		elseif phase == "Hit" then
			if clock >= OpeningConfig.HITSTOP then
				phase, clock = "Fan", 0
			end
		else
			-- Coque ou couvercle : part vers le haut puis retombe, pendant que le reste s'efface
			local gone = math.min(1, clock / 0.5)
			local unit = size().Y / 700
			if gone < 1 or lid.Visible then
				local grow = 1 + kick * 0.25
				placeBody(grow, grow, 0, Vector2.new(0, size().Y * 0.12 * gone))
				body.ImageTransparency = gone
				lid.ImageTransparency = if isEgg then math.max(0, gone * 2 - 1) else gone
				if isEgg then
					lidVy += GRAVITY * unit * dt
					lidX += lidVx * unit * dt
					lidY += lidVy * unit * dt
					lidRotation += lidSpin * dt
					local at = center() + Vector2.new(lidX, lidY)
					lid.Position = UDim2.fromOffset(at.X, at.Y)
					lid.Rotation = lidRotation
				end
				if gone >= 1 then
					lid.Visible = false
					body.Visible = false
				end
			end
			stepCards()
		end
		if phase ~= "Hit" then
			stepSparks(dt)
			kick = math.max(0, kick - dt * 5)
		end
		popLevel = math.max(0, popLevel - dt * 4)
		announceScale.Scale = math.clamp(size().Y / 700, 0.6, 1) * (1 + 0.5 * popLevel)
		prompt.TextSize = math.clamp(size().Y / 700, 0.65, 1) * 28
		flashLevel = math.max(0, flashLevel - dt * (if phase == "Hit" then 0 else 2.8))
		flash.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.7)
		flash.BackgroundTransparency = 1 - flashLevel
	end

	SoundPlayer.setCapturing(true) -- musique baissée : le bourdonnement et le carillon passent devant
	table.insert(connections, RunService.RenderStepped:Connect(step))
	-- Un grappin déjà lancé peut accrocher pendant la séquence : le mini-jeu passe devant
	table.insert(
		connections,
		player:GetAttributeChangedSignal(CAPTURING):Connect(function()
			if player:GetAttribute(CAPTURING) == true then
				finish()
			end
		end)
	)
	table.insert(connections, veil.Activated:Connect(onPress))
	table.insert(connections, skip.Activated:Connect(onSkip))
	table.insert(connections, continue.Activated:Connect(onContinue))
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = veil
	end
	return true
end

return ChestOpening
