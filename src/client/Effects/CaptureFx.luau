--!strict
-- CaptureFx : effets manga de la scène de capture (poussière, éclats, lignes de vitesse, énergie du câble...).
-- Refaits d'après tools/blender/capture/effects.py ; les dates viennent des clips de CaptureMotion.
-- Une réserve fixe de pièces locales est redessinée à chaque image : rien n'est créé ni détruit pendant la scène.
-- Effets réduits : moins de traits, aura légère, pas d'éclairs ; aucune aura en Performance.

local CaptureAura = require(script.Parent.CaptureAura)
local QualityManager = require(script.Parent.QualityManager)
local RarityConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RarityConfig)

local CaptureFx = {}

export type Context = {
	camera: CFrame,
	points: { [string]: Vector3 }, -- LF, RF, PFEET, PGROUND, BODY, PHEAD, HOOK, MFEET, MHEAD, MBODY
	paws: { Vector3 },
	from: Vector3, -- câble : sortie du grappin
	to: Vector3, -- câble : anneau des griffes
	sag: number,
}

-- Monstre Secret : effets à sa taille et à ses couleurs
export type Giant = { glow: Color3, edge: Color3, debris: { Color3 }, radius: number, attach: number }

export type CaptureFx = {
	fire: (self: CaptureFx, kind: string, anchor: string, power: number, held: number, context: Context) -> (),
	release: (self: CaptureFx) -> (), -- le clip change : les effets tenus s'éteignent
	-- context absent : la scène est finie, les effets se terminent là où ils étaient
	update: (self: CaptureFx, dt: number, context: Context?) -> (),
	endAura: (self: CaptureFx) -> (), -- capture réussie : l'aura s'éteint en douceur
	destroy: (self: CaptureFx) -> (),
}

type Active = {
	kind: string,
	anchor: string,
	power: number,
	age: number,
	life: number,
	held: boolean,
	seed: number,
	births: { { age: number, points: { Vector3 } } }, -- la poussière reste là où elle est née
}

local WHITE = Color3.fromHex("ffffff")
local YELLOW = Color3.fromHex("ffd23c")
local CYAN = Color3.fromHex("5ff5ff")
local PALE = Color3.fromHex("d2fffa")
local DUST = Color3.fromHex("fff3d6")
local WATER = Color3.fromHex("a9ecff")
local FEATHERS = { Color3.fromHex("2f8f86"), Color3.fromHex("5fae3f"), Color3.fromHex("9ad13f") }
local BREATH = Color3.fromHex("f4f8ff")

local MAX_PARTS = 190
local MAX_PARTS_LOW = 70
local MAX_PARTS_GIANT = 330
local MAX_PARTS_GIANT_LOW = 120
local MAX_LINES = 36
local REDRAW_RATE = 15 -- dessins par seconde : le trait « saute » comme dans un dessin animé
local CLEAR = 16 -- pas de gros débris entre la caméra et le joueur (studs)
local SKID_STEP = 0.1
local AURA_LIFT = 0.08 -- anneaux de l'aura juste au-dessus du sol
local AURA_DELAY = 0.35 -- elle s'ouvre quand la caméra est en place (CaptureSceneConfig.CAMERA_IN)
local AURA_CALM = 0.8 -- force pendant toute la capture ; 1 pendant la traction finale
local AURA_SPEED = 4 -- variation de force par seconde
local SKID_LIFE = 13 / 30
local HIDDEN = CFrame.new(0, -5000, 0)
local LIFE: { [string]: number } = {
	dust = 17 / 30,
	impact = 9 / 30,
	strokes = 9 / 30,
	sparks = 7 / 30,
	snap = 9 / 30,
	ring = 13 / 30,
	sweat = 17 / 30,
	alert = 13 / 30,
	breath = 20 / 30,
	feathers = 26 / 30,
	roar = 24 / 30,
	quake = 32 / 30,
}

local function ease(t: number): number
	return 1 - (1 - t) ^ 3
end

-- rarity : rareté du monstre, qui choisit l'aura du joueur (CaptureAura). giant : monstre Secret (nil pour les autres).
function CaptureFx.new(parent: Instance, playerGui: Instance, rarity: RarityConfig.RarityId, giant: Giant?): CaptureFx
	local limit = if QualityManager.isLow() then MAX_PARTS_LOW else MAX_PARTS
	if giant then
		limit = if QualityManager.isLow() then MAX_PARTS_GIANT_LOW else MAX_PARTS_GIANT
	end
	local density = if QualityManager.isLow() then 0.4 else 1
	local low = QualityManager.isLow()
	local aura = if QualityManager.getLevel() == "minimal" then nil else CaptureAura.new(parent, rarity, low)
	local auraPower, auraFull, auraEnded = 0, false, false

	local parts: { BasePart } = {}
	local meshes: { SpecialMesh } = {}
	local frames: { CFrame } = {}
	for i = 1, limit do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size = Vector3.one
		part.CFrame = HIDDEN
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = parent
		parts[i], meshes[i], frames[i] = part, mesh, HIDDEN
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureSpeedLines"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- sous l'interface de capture
	gui.Parent = playerGui
	local speedLines: { Frame } = {}
	for i = 1, MAX_LINES do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = WHITE
		line.Visible = false
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new(1, 0.1) -- le trait naît à l'intérieur et s'épaissit vers le bord
		gradient.Parent = line
		line.Parent = gui
		speedLines[i] = line
	end

	local actives: { Active } = {}
	local used, lastUsed, usedLines = 0, 0, 0
	local clock, nextSeed = 0, 0
	local view: Context

	-- ================================================================= primitives
	local function blob(frame: CFrame, size: Vector3, color: Color3, glow: boolean, transparency: number?)
		if used >= limit then
			return
		end
		used += 1
		local part = parts[used]
		part.Color = color
		part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = transparency or 0
		meshes[used].Scale = size
		if meshes[used].MeshType ~= Enum.MeshType.Sphere then
			meshes[used].MeshType = Enum.MeshType.Sphere
		end
		frames[used] = frame
	end

	local function block(frame: CFrame, size: Vector3, color: Color3, glow: boolean)
		if used < limit then
			blob(frame, size, color, glow)
			meshes[used].MeshType = Enum.MeshType.Brick
		end
	end

	local function ball(at: Vector3, radius: number, color: Color3, glow: boolean)
		blob(CFrame.new(at), Vector3.one * radius * 2, color, glow)
	end

	-- Trait effilé aux deux bouts
	local function needle(a: Vector3, b: Vector3, width: number, color: Color3)
		local length = (b - a).Magnitude
		if length > 0.02 then
			blob(CFrame.lookAt((a + b) / 2, b), Vector3.new(width * 2, width * 2, length), color, true)
		end
	end

	-- Point du plan de l'écran passant par `at`, rapproché de la caméra
	local function face(at: Vector3, x: number, y: number, push: number): Vector3
		return at + (view.camera.Position - at).Unit * push + view.camera.RightVector * x + view.camera.UpVector * y
	end

	local function onCable(t: number): Vector3
		return view.from:Lerp(view.to, t) - Vector3.yAxis * (view.sag * 4 * t * (1 - t))
	end

	local function puffs(at: Vector3, t: number, k: number, rng: Random, count: number)
		for i = 1, count do
			local angle = rng:NextNumber(0, 2 * math.pi)
			local far = (i - 0.5) / count -- gros au centre, petits au bord : un nuage, pas des billes
			local reach, up = 0.15 + 1.05 * far, rng:NextNumber(0.05, 0.55)
			local size = (0.4 - 0.24 * far) * rng:NextNumber(0.85, 1.15)
			local radius = k * size * math.min(1, t * 5 + 0.35) * (1 - math.max(0, t - 0.4) / 0.6) ^ 0.8
			if radius > 0.02 then
				local e = ease(t) * k * reach * 1.25
				local offset = Vector3.new(math.cos(angle) * e, radius * 0.5 + up * ease(t) * k, math.sin(angle) * e)
				ball(at + offset, radius, DUST, false)
			end
		end
	end

	-- ================================================================= effets d'un coup : t de 0 à 1
	local shots: { [string]: (at: Vector3, t: number, k: number, rng: Random, fixed: Random, anchor: string) -> () } =
		{}

	function shots.impact(at, t, k, _rng, fixed)
		if t < 0.5 then
			local size = k * (0.75 + 0.55 * ease(t * 2)) * (1 - t)
			ball(face(at, 0, 0, 1.4), 0.55 * size, WHITE, true)
			for i = 1, 9 do
				local angle = (i + fixed:NextNumber(-0.25, 0.25)) / 9 * 2 * math.pi
				local reach = 1.5 * size * fixed:NextNumber(0.7, 1.3)
				needle(
					face(at, 0, 0, 1.45),
					face(at, math.cos(angle) * reach, math.sin(angle) * reach, 1.45),
					0.2 * size,
					YELLOW
				)
			end
		end
		for i = 1, math.ceil(14 * density) do
			local angle = (i + fixed:NextNumber(0.1, 0.9)) / math.ceil(14 * density) * 2 * math.pi
			local c, s = math.cos(angle), math.sin(angle)
			local r = k * (0.9 + 1.7 * ease(t) * fixed:NextNumber(0.7, 1.2))
			local length = k * fixed:NextNumber(0.5, 1) * (1 - t)
			needle(face(at, c * r, s * r, 1.6), face(at, c * (r + length), s * (r + length), 1.6), 0.05 * k, WHITE)
		end
	end

	-- Traits de choc autour de la tête : le visage reste libre
	function shots.strokes(at, t, k, rng)
		k *= 1.35
		for i = 0, 8 do
			local angle = math.rad(-20 + 220 * i / 8) + rng:NextNumber(-0.08, 0.08)
			local c, s = math.cos(angle), math.sin(angle)
			local r = 1.45 + 0.75 * ease(t) + rng:NextNumber(-0.1, 0.1)
			local length = k * rng:NextNumber(0.55, 1) * (1 - t) ^ 0.7
			needle(face(at, c * r, s * r, 0.5), face(at, c * (r + length), s * (r + length), 0.5), 0.062 * k, WHITE)
		end
	end

	function shots.sparks(at, t, k, _rng, fixed)
		if t < 0.45 then
			ball(face(at, 0, 0, 1.2), 0.32 * k, WHITE, true)
		end
		for _ = 1, 8 do
			local angle, speed = fixed:NextNumber(0, 2 * math.pi), fixed:NextNumber(0.6, 1.5)
			local c, s = math.cos(angle), math.sin(angle)
			local r = speed * ease(t) * k * 1.3
			local from = face(at, c * r, s * r - 0.8 * t * t, 1.2)
			needle(from, face(from, c * 0.32 * (1 - t), s * 0.32 * (1 - t), 0), 0.035, YELLOW)
		end
	end

	-- Le câble se tend d'un coup : une onde le parcourt, des éclats s'en détachent
	function shots.snap(_at, t, k)
		local c = ease(t)
		for _, s in { 0.5 - 0.5 * c, 0.5 + 0.5 * c } do
			local at = onCable(math.clamp(s, 0.02, 0.98))
			for _, side in { -1, 1 } do
				needle(face(at, 0, 0.1 * side, 0.2), face(at, 0, (0.12 + 0.75 * k * (1 - t)) * side, 0.2), 0.05, WHITE)
			end
		end
		for i = 1, math.ceil(12 * density) do
			local at = onCable((i - 0.5) / math.ceil(12 * density))
			local side = if i % 2 == 0 then 1 else -1
			local offset = 0.12 + 0.55 * c * k
			needle(
				face(at, 0, offset * side, 0.2),
				face(at, 0.1, (offset + 0.26 * k * (1 - t)) * side, 0.2),
				0.03,
				PALE
			)
		end
	end

	-- Onde au sol, brisée comme un trait de pinceau
	function shots.ring(at, t, k, rng)
		local radius, count = k * (0.7 + 3 * ease(t)), math.ceil(26 * density)
		local width = 0.26 * k * (1 - t)
		for i = 1, count do
			if rng:NextNumber() > 0.16 + 0.45 * t then
				local turn = CFrame.new(at + Vector3.yAxis * 0.08) * CFrame.Angles(0, i / count * 2 * math.pi, 0)
				local length = 2 * math.pi * radius / count * 1.3
				blob(turn * CFrame.new(radius, 0, 0), Vector3.new(width, 0.05, length), PALE, true)
			end
		end
	end

	function shots.sweat(at, t, k, _rng, fixed, anchor)
		local isPlayer = anchor == "PHEAD"
		for _, degrees in { 25, 60, 100, 135, 165 } do
			local angle = math.rad(degrees + fixed:NextNumber(-8, 8))
			local r = (if isPlayer then 1.05 else 0.9) + fixed:NextNumber(1, 1.5) * ease(t) * 0.95
			local size = (if isPlayer then 0.125 else 0.19) * k * math.min(1, t * 6) * (1 - math.max(0, t - 0.6) / 0.4)
			local drop = face(at, math.cos(angle) * r, math.sin(angle) * r - 1.1 * t * t, 0.6)
			blob(CFrame.new(drop), Vector3.new(1.6, 2.7, 1.6) * size, WATER, false)
		end
	end

	-- Trois traits de surprise au-dessus de la tête
	function shots.alert(at, t, k, _rng, _fixed, anchor)
		local size = k * math.min(1, t * 6) * (if t < 0.7 then 1 else (1 - t) / 0.3)
		local r = if anchor == "PHEAD" then 1.35 else 1.5
		for _, degrees in { 62, 90, 118 } do
			local c, s = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
			local tip = r + 0.85 * size
			needle(face(at, c * r, s * r, 0.6), face(at, c * tip, s * tip, 0.6), 0.1 * size, YELLOW)
		end
	end

	function shots.breath(at, t, k)
		local toward = (view.camera.Position - at) * Vector3.new(1, 0, 1)
		toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis
		for i = 0, 2 do
			local radius = 0.34 * k * math.min(1, t * 4) * (1 - t) ^ 0.7 * (1 - 0.2 * i)
			if radius > 0.02 then
				local forward = toward * (0.9 + 0.3 * i + 0.8 * ease(t))
				ball(at + forward + Vector3.yAxis * (-0.55 + 0.45 * t + 0.1 * i), radius, BREATH, false)
			end
		end
	end

	-- Plumes arrachées : elles jaillissent, puis tombent en se balançant
	function shots.feathers(at, t, k, _rng, fixed)
		for i = 1, math.ceil(10 * k * density) do
			local angle, reach = fixed:NextNumber(0, 2 * math.pi), fixed:NextNumber(1.2, 3) * ease(t)
			local rise, sway = fixed:NextNumber(0.2, 1.8), math.sin(t * 9 + i * 2)
			local offset = Vector3.new(
				math.cos(angle) * reach + sway * 0.25,
				rise * ease(t) - 2.4 * t * t,
				math.sin(angle) * reach
			)
			local size = math.min(1, t * 8) * (1 - math.max(0, t - 0.65) / 0.35)
			local turn = CFrame.Angles(sway * 0.8, angle + t * 3, 0.5 + sway * 0.6)
			blob(
				CFrame.new(at + offset) * turn,
				Vector3.new(0.2, 0.05, 0.62) * size,
				FEATHERS[i % #FEATHERS + 1],
				false
			)
		end
	end

	-- Rugissement d'un Secret : des anneaux brisés partent de la gueule vers le joueur
	function shots.roar(at, t, k, rng)
		if giant == nil then
			return
		end
		local toward = (view.points.PHEAD - at).Unit
		local frame = CFrame.lookAlong(at, toward)
		for i = 0, 3 do
			local s = (t - i * 0.14) / 0.58
			if s > 0 and s < 1 then
				local radius, count = k * (1.2 + 6.5 * ease(s)), math.ceil(22 * density)
				local middle = frame * CFrame.new(0, 0, -11 * s)
				for j = 1, count do
					if rng:NextNumber() > 0.12 + 0.4 * s then
						local a, b = j / count * 2 * math.pi, (j + 0.8) / count * 2 * math.pi
						needle(
							middle * Vector3.new(math.cos(a) * radius, math.sin(a) * radius, 0),
							middle * Vector3.new(math.cos(b) * radius, math.sin(b) * radius, 0),
							0.2 * k * (1 - s),
							if i % 2 == 0 then WHITE else giant.glow
						)
					end
				end
			end
		end
	end

	-- Choc d'un Secret au sol : onde large, blocs arrachés qui retombent, gros nuage
	function shots.quake(at, t, k, rng, fixed)
		if giant == nil then
			return
		end
		local count = math.ceil(40 * density)
		for i, reach in { 19, 11 } do
			local radius = k * (2 + reach * ease(t))
			for j = 1, count do
				if rng:NextNumber() > 0.12 + 0.5 * t then
					local turn = CFrame.new(at + Vector3.yAxis * 0.15)
						* CFrame.Angles(0, (j + i / 2) / count * 2 * math.pi, 0)
					local size = Vector3.new(0.9 * k * (1 - t), 0.12, 2 * math.pi * radius / count * 1.3)
					blob(turn * CFrame.new(radius, 0, 0), size, if i == 1 then WHITE else giant.glow, true)
				end
			end
		end
		for i = 1, math.ceil(26 * density) do
			local angle, far = fixed:NextNumber(0, 2 * math.pi), fixed:NextNumber(4, 13) * k
			local rise = fixed:NextNumber(9, 20) * k
			local up = rise * t - rise * 1.1 * t * t
			local size = fixed:NextNumber(0.4, 1.2) * k * math.min(1, (1 - t) * 3)
			if up > -size then
				local place = at + Vector3.new(math.cos(angle) * (2 + far * t), up, math.sin(angle) * (2 + far * t))
				local turn = CFrame.Angles(angle + t * 7, t * 5, angle)
				if (place - view.camera.Position).Magnitude < CLEAR then
					continue
				end
				block(CFrame.new(place) * turn, Vector3.one * size, giant.debris[i % #giant.debris + 1], false)
			end
		end
		-- Nuage bas, en couronne : la scène reste visible derrière
		for i = 1, 7 do
			local angle = (i + fixed:NextNumber(-0.3, 0.3)) / 7 * 2 * math.pi
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (3 + 7 * ease(t)) * k
			if (at + out - view.camera.Position).Magnitude > CLEAR then
				puffs(at + out, t, 2.4 * k, fixed, 3)
			end
		end
	end

	-- ================================================================= effets tenus : g = enveloppe de 0 à 1
	local helds: { [string]: (g: number, k: number, rng: Random, fixed: Random, age: number) -> () } = {}

	-- Lignes de vitesse au bord de l'écran ; le milieu, où sont les personnages, reste libre
	function helds.lines(g, k, rng)
		local size = gui.AbsoluteSize
		for _ = 1, math.floor(MAX_LINES * k * g * density) do
			if usedLines >= MAX_LINES then
				return
			end
			usedLines += 1
			local line = speedLines[usedLines]
			local angle = rng:NextNumber(0, 2 * math.pi)
			local c, s = math.cos(angle), math.sin(angle)
			local edge = 1 / math.max(math.abs(c), math.abs(s))
			local from = Vector2.new(c * size.X, s * size.Y) / 2 * edge * rng:NextNumber(0.76, 0.97)
			local to = Vector2.new(c * size.X, s * size.Y) / 2 * edge * 1.15
			local middle, along = (from + to) / 2, to - from
			line.Position = UDim2.new(0.5, middle.X, 0.5, middle.Y)
			line.Size = UDim2.fromOffset(along.Magnitude, size.Y * rng:NextNumber(0.003, 0.009))
			line.Rotation = math.deg(math.atan2(along.Y, along.X))
			line.Visible = true
		end
	end

	-- Traînée du crochet lancé
	function helds.trail(_g, _k, rng)
		local along = view.to - view.from
		if along.Magnitude < 0.5 then
			return
		end
		local direction, length = along.Unit, math.min(along.Magnitude, 2.8)
		for _ = 1, 7 do
			local offset = (
				view.camera.RightVector * rng:NextNumber(-1, 1) + view.camera.UpVector * rng:NextNumber(-1, 1)
			) * 0.36
			local color = if rng:NextNumber() < 0.5 then WHITE else PALE
			needle(
				view.to + offset + direction * 0.4,
				view.to + offset * 1.4 - direction * length * rng:NextNumber(0.5, 1),
				0.04,
				color
			)
		end
	end

	-- Traits courts qui longent le câble : il vibre
	function helds.tension(g, k, rng)
		for _ = 1, math.round((3 + 7 * k * g) * density) do
			local s = rng:NextNumber(0.08, 0.86)
			local offset = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.17, 0.34)
			local a, b = onCable(s), onCable(s + rng:NextNumber(0.05, 0.1))
			needle(face(a, 0, offset, 0.1), face(b, 0, offset * 1.05, 0.1), 0.028 * (0.6 + 0.5 * k), WHITE)
		end
	end

	-- Énergie : éclairs qui s'enroulent autour du câble
	function helds.bolts(g, k, rng)
		if low then
			return
		end
		for _ = 1, math.max(1, math.round(3 * k * g)) do
			local s, length = rng:NextNumber(0.02, 0.62), rng:NextNumber(0.2, 0.34)
			local color = if rng:NextNumber() < 0.5 then PALE else CYAN
			local last = face(onCable(s), 0, 0, 0.15)
			for i = 1, 6 do
				local amplitude = if i < 6 then 0.3 * k else 0
				local x, y = rng:NextNumber(-1, 1) * amplitude, rng:NextNumber(-1, 1) * amplitude
				local point = face(onCable(s + length * i / 6), x, y, 0.15)
				needle(last, point, 0.045, color)
				last = point
			end
		end
	end

	-- Traction puissante : l'aura, déjà présente, passe à pleine force
	function helds.aura(_g, _k, _rng, _fixed, _age)
		auraFull = true
	end

	-- L'aura de la rareté entoure le joueur pendant toute la capture (ses pièces sont à part, dans CaptureAura)
	local function drawAura(dt: number)
		if aura == nil or clock < AURA_DELAY then
			return
		end
		local wanted = if auraEnded then 0 elseif auraFull then 1 else AURA_CALM
		auraPower += math.clamp(wanted - auraPower, -AURA_SPEED * dt, AURA_SPEED * dt)
		if auraPower <= 0 then
			aura:hide()
			return
		end
		local feet = view.points.PGROUND + Vector3.yAxis * AURA_LIFT
		aura:update(feet, view.points.MFEET, view.camera, auraPower, clock - AURA_DELAY)
	end

	-- Chaînes d'énergie qui clouent un Secret au sol, dans un cercle de lumière brisé
	function helds.chains(g, _k, rng, _fixed, age)
		if giant == nil then
			return
		end
		local center, body = view.points.MFEET, view.points.MTORSO + Vector3.yAxis * giant.attach
		local wide = giant.radius * 0.55 -- les chaînes s'arrêtent sur les flancs, pas dans le corps
		local count, links = if low then 3 else 6, if low then 6 else 12
		for i = 1, count do
			local angle = (i - 0.5) / count * 2 * math.pi
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local from, to = center + out * giant.radius, body + out * wide
			local along = CFrame.lookAt(from, to)
			local length = (to - from).Magnitude
			for j = 0, links - 1 do
				local s = (j + 0.5) / links
				if s <= g * 1.05 then
					local shiver = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0)
						* (0.14 * math.sin(math.pi * s))
					local turn = CFrame.Angles(0, 0, if j % 2 == 0 then 0 else math.pi / 2)
					local at = along * CFrame.new(shiver + Vector3.new(0, 0, -length * s)) * turn
					blob(
						at,
						Vector3.new(0.75, 0.24, length / links * 1.25),
						if j % 2 == 0 then giant.glow else giant.edge,
						true
					)
				end
			end
			ball(from, 0.7 * g, giant.glow, true)
		end
		local marks = if low then 10 else 26
		for i = 1, marks do
			local turn = CFrame.new(center + Vector3.yAxis * 0.12)
				* CFrame.Angles(0, i / marks * 2 * math.pi + age * 0.35, 0)
			local size = Vector3.new(if i % 3 == 0 then 1.5 else 0.45, 0.1, giant.radius * 5.2 / marks) * g
			block(turn * CFrame.new(giant.radius + 0.8, 0, 0), size, giant.glow, true)
		end
	end

	-- Braises qui montent tout autour d'un Secret, pendant toute la scène
	local function embers(def: Giant)
		local fixed = Random.new(71)
		for i = 1, if low then 6 else 20 do
			local angle, r = fixed:NextNumber(0, 2 * math.pi), fixed:NextNumber(0.5, 1.5) * def.radius
			local speed, phase = fixed:NextNumber(0.16, 0.36), fixed:NextNumber()
			local t = (clock * speed + phase) % 1
			local sway = math.sin(clock * 1.7 + i) * 0.8
			local place = view.points.MFEET + Vector3.new(math.cos(angle) * r + sway, 20 * t, math.sin(angle) * r)
			local size = 0.42 * math.sin(math.pi * t)
			block(
				CFrame.new(place) * CFrame.Angles(clock + i, clock, 0),
				Vector3.one * size,
				if i % 3 == 0 then WHITE else def.glow,
				true
			)
		end
	end

	-- ================================================================= cycle de vie
	local function birthPoints(anchor: string, context: Context): { Vector3 }
		return if anchor == "PAWS"
			then table.clone(context.paws)
			else { context.points[anchor] or context.points.PFEET }
	end

	local self = {} :: CaptureFx

	function self.fire(_self: CaptureFx, kind: string, anchor: string, power: number, held: number, context: Context)
		local isHeld = kind == "skid" or helds[kind] ~= nil
		nextSeed += 1
		local active: Active = {
			kind = kind,
			anchor = anchor,
			power = power,
			age = 0,
			life = if isHeld then held else LIFE[kind] or 0.3,
			held = isHeld,
			seed = nextSeed * 977,
			births = {},
		}
		if kind == "dust" then
			table.insert(active.births, { age = 0, points = birthPoints(anchor, context) })
		end
		table.insert(actives, active)
	end

	function self.release(_self: CaptureFx)
		for _, active in actives do
			if active.held then
				-- les chaînes durent le temps que le clip suivant pose les siennes
				local rest = if active.kind == "chains" then 0.45 else 0.15
				active.life = math.min(active.life, active.age + rest)
			end
		end
	end

	function self.endAura(_self: CaptureFx)
		auraEnded = true
	end

	function self.update(_self: CaptureFx, dt: number, latest: Context?)
		local context = latest or view
		if context == nil then
			return
		end
		view = context
		clock += dt
		used, usedLines = 0, 0
		auraFull = false
		local drawing = math.floor(clock * REDRAW_RATE)
		for i = #actives, 1, -1 do
			local active = actives[i]
			active.age += dt
			local over = active.life + if active.kind == "skid" then SKID_LIFE else 0
			if active.age >= over then
				table.remove(actives, i)
				continue
			end
			local rng, fixed = Random.new(active.seed + drawing), Random.new(active.seed)
			local t, k = active.age / active.life, active.power
			local large = active.anchor == "PAWS"
			if active.kind == "dust" then
				for _, at in active.births[1].points do
					puffs(at, t, if large then k * 1.25 else k, fixed, math.ceil((if large then 5 else 9) * density))
				end
			elseif active.kind == "skid" then
				local last = active.births[#active.births]
				if active.age < active.life and (last == nil or active.age - last.age >= SKID_STEP) then
					table.insert(active.births, { age = active.age, points = birthPoints(active.anchor, context) })
				end
				for _, birth in active.births do
					local progress = (active.age - birth.age) / SKID_LIFE
					if progress < 1 then
						for _, at in birth.points do
							puffs(at, progress, k * (if large then 1.15 else 0.8), fixed, 2)
						end
					end
				end
			elseif active.held then
				local g = math.min(1, active.age / 0.13, (active.life - active.age) / 0.23)
				helds[active.kind](math.max(0, g), k, rng, fixed, active.age)
			elseif shots[active.kind] then
				local at = context.points[active.anchor] or context.points.HOOK
				shots[active.kind](at, t, k, rng, fixed, active.anchor)
			end
		end
		drawAura(dt)
		if giant then
			embers(giant)
		end
		for i = used + 1, lastUsed do
			frames[i] = HIDDEN
		end
		lastUsed = used
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		for i, line in speedLines do
			if i > usedLines then
				line.Visible = false
			end
		end
	end

	function self.destroy(_self: CaptureFx)
		for _, part in parts do
			part:Destroy()
		end
		if aura then
			aura:destroy()
		end
		gui:Destroy()
		table.clear(actives)
	end

	return self
end

return table.freeze(CaptureFx)
