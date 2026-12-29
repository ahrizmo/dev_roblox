--!strict
-- CaptureSceneController : met en scène la capture en cours (joueur de dos, monstre face à lui, câble tendu).
-- Affichage seulement : il écoute les messages existants (GrappleEvent, CaptureEvent, CaptureSnapshot), n'envoie rien et
-- ne ralentit jamais le mini-jeu. Le monstre est rapproché sur cet écran uniquement ; sa vraie place ne change pas.
-- Place insuffisante, avatar R6, monstre non prévu ou animation absente : l'affichage habituel est gardé.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureEpic = require(script.Parent.Parent.Effects.CaptureEpic)
local CaptureFx = require(script.Parent.Parent.Effects.CaptureFx)
local CaptureGui = require(script.Parent.Parent.UI.CaptureGui)
local CaptureMotion = require(script.Parent.Parent.Effects.CaptureMotion)
local CaptureSceneConfig = require(ReplicatedStorage.Shared.Config.CaptureSceneConfig)
local CaptureSceneLogic = require(ReplicatedStorage.Shared.Modules.CaptureSceneLogic)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleController = require(script.Parent.GrappleController)
local MessageOrder = require(ReplicatedStorage.Shared.Modules.MessageOrder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterVisualsController = require(script.Parent.MonsterVisualsController)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RopeFx = require(script.Parent.Parent.Effects.RopeFx)
local SkinHead = require(script.Parent.Parent.Effects.SkinHead)
local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)

local CaptureSceneController = {}

local BIND_NAME = "HookHuntersCaptureScene"
local HEAD_OUTSIDE = 0.6 -- la tête d'un skin, plus grosse que des griffes, reste visible devant le corps (studs)
local CABLE_POINTS = 24
local CABLE_WIDTH = 0.14
local CLIPS: { CaptureMotion.ClipName } =
	{ "Launch", "Pull_1", "Pull_2", "Pull_3", "Flee", "Struggle", "Power", "Exhausted" }
-- Orientations essayées (degrés), en partant de la direction du monstre
local TURNS = { 0, 25, -25, 50, -50, 80, -80, 120, -120, 180 }
local HIDE_INTERVAL = 0.2 -- s, recherche des monstres qui traversent la scène
local HIDE_MARGIN = 6 -- studs autour du couloir joueur -> monstre
local MAX_STEP_SECRET = 4
local MAX_STEP = 1.2 -- écart de hauteur toléré entre le sol du joueur et celui du monstre
local GROUND_PROBE = 6
local CABLE_HEIGHT = 2.5 -- hauteur du grappin tenu, pour vérifier que le câble est dégagé
local LOST_DELAY = 1 -- le serveur dit que la capture est finie mais « Ended » n'est pas arrivé (secondes)

type Claw = { original: BasePart, copy: BasePart, offset: CFrame }
type Stage = {
	character: Model,
	humanoid: Humanoid,
	target: Model,
	rig: CaptureMotion.Rig,
	origin: CFrame, -- sol sous le joueur, tourné vers le monstre
	home: CFrame, -- vraie place du monstre
	place: CFrame, -- place du monstre dans la scène
	handle: BasePart,
	grip: Weld,
	gripC1: CFrame,
	claws: { Claw },
	skinHead: SkinHead.SkinHead?, -- skin de grappin : sa tête, à la place des griffes
	rope: Attachment?, -- et la sortie du câble (bout de la canne à pêche)
	cable: { BasePart },
	ropeStyle: string?,
	ropeFx: RopeFx.RopeFx?, -- effets du style de corde équipé
	struck: boolean, -- l'éclat à l'arrivée du grappin a été joué
	folder: Folder,
	hidden: { [Model]: { BillboardGui } }, -- monstres masqués parce qu'ils traversaient la scène, et leurs étiquettes
	hideAt: number, -- prochaine vérification
	fx: CaptureFx.CaptureFx,
	epic: CaptureEpic.CaptureEpic?, -- monstre Secret seulement
	tracks: { [string]: AnimationTrack },
	track: AnimationTrack?,
	clip: CaptureMotion.Clip,
	startedAt: number,
	offset: number, -- temps du clip à son lancement
	lastFx: number,
	previous: CaptureMotion.Sample?,
	sample: CaptureMotion.Sample,
	powerDone: boolean,
	mode: "Play" | "Reeling" | "Out",
	modeAt: number,
	autoRotate: boolean,
	cameraFrom: CFrame,
	cameraLast: CFrame,
	fovFrom: number,
	fovLast: number,
	lostAt: number?,
}

local player = Players.LocalPlayer
local stage: Stage? = nil
local hookedTarget: Model? = nil
local phase = "Reel"
local gauge = 0
local slipped = false

local loadedFor: Animator? = nil
local loadedTracks: { [string]: AnimationTrack }? = nil

-- ===================================================================== animations du joueur
local function animationId(name: string): string?
	local id = CaptureSceneConfig.ANIMATIONS[name]
	return if id ~= nil and id ~= "" then id else nil
end

-- Une piste par clip, chargée une fois par personnage. nil si une animation manque.
local function loadTracks(character: Model): { [string]: AnimationTrack }?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if animator == nil then
		return nil
	end
	if loadedFor == animator then
		return loadedTracks
	end
	local tracks: { [string]: AnimationTrack } = {}
	loadedFor, loadedTracks = animator, nil
	for _, name in CLIPS do
		local clip = CaptureMotion.get(name)
		local id = animationId(clip.player)
		if id == nil then
			return nil
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action2 -- au-dessus de la tenue d'outil
		track.Looped = clip.loop
		tracks[name] = track
	end
	loadedTracks = tracks
	return tracks
end

-- ===================================================================== place de la scène
local function makeParams(character: Model, target: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, target }
	params.RespectCanCollide = true
	return params
end

local function groundAt(at: Vector3, params: RaycastParams): number?
	local result = Workspace:Raycast(at + Vector3.yAxis * GROUND_PROBE, Vector3.yAxis * -2 * GROUND_PROBE, params)
	return if result and result.Normal.Y > 0.8 then result.Position.Y else nil
end

-- Recul de la caméra pour qu'un très grand monstre tienne à l'écran.
local function cameraBack(rig: CaptureMotion.Rig): CFrame
	local own = rig.own
	if own then
		return if own.camera then CFrame.identity else CFrame.new(0, 0, own.back) -- réglé dans ses clips
	end
	local extra = math.max(0, rig.root.Size.Y - CaptureSceneConfig.CAMERA_TALL_FROM)
	return CFrame.new(0, 0, math.min(extra * CaptureSceneConfig.CAMERA_TALL_BACK, CaptureSceneConfig.CAMERA_MAX_BACK))
end

-- Vrai si rien de visible ne cache `to` depuis `from`.
local function isVisible(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = table.clone(ignore)
	for _ = 1, 5 do
		params.FilterDescendantsInstances = excluded
		local result = Workspace:Raycast(from, to - from, params)
		if result == nil then
			return true
		elseif result.Instance.Transparency < 0.9 then
			return false
		end
		table.insert(excluded, result.Instance) -- volume invisible : on regarde derrière
	end
	return true
end

-- Monstre Secret : trop grand pour être déplacé n'importe où. Il garde sa vraie place si elle est à une distance convenable, et
-- se tourne seulement vers le joueur ; sinon il est rapproché ou reculé là où il tient.
local function findSecretPlace(
	character: Model,
	ground: Vector3,
	target: Model,
	rig: CaptureMotion.Rig,
	ideal: number
): (CFrame?, CFrame?)
	local params = makeParams(character, target)
	local ignore: { Instance } = { character, target }
	local flat = (rig.root.Position - ground) * Vector3.new(1, 0, 1)
	local home = flat.Magnitude
	local direct = if home > 0.5 then CFrame.lookAlong(ground, flat.Unit) else CFrame.new(ground)
	local first = CaptureMotion.sample(CaptureMotion.get("Launch", rig.family), CaptureSceneConfig.LAUNCH_START).camera
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true
	local size = rig.root.Size * Vector3.new(0.7, 0.6, 0.7)

	local function placeAt(origin: CFrame, distance: number, floor: number): CFrame
		return origin * CFrame.new(0, rig.height + floor - ground.Y, -distance) * CFrame.Angles(0, math.pi, 0)
	end
	local function hasView(origin: CFrame): boolean
		return isVisible(ground + Vector3.yAxis * 4.5, (origin * first).Position, ignore)
	end
	local floorHome = rig.root.Position.Y - rig.height
	local canStay = hasView(direct)
	if canStay and home >= ideal - CaptureSceneConfig.SECRET_NEAR and home <= ideal + CaptureSceneConfig.SECRET_FAR then
		return direct, placeAt(direct, home, floorHome)
	end
	for _, turn in TURNS do
		local origin = direct * CFrame.Angles(0, math.rad(turn), 0)
		for _, distance in { ideal, ideal + 5 } do
			local floor = groundAt(origin * Vector3.new(0, 0, -distance), params)
			if floor == nil or math.abs(floor - ground.Y) > MAX_STEP_SECRET then
				continue
			end
			local place = placeAt(origin, distance, floor)
			local free = #Workspace:GetPartBoundsInBox(place + Vector3.yAxis * size.Y * 0.25, size, overlap) == 0
			if free and hasView(origin) and isVisible((origin * first).Position, place.Position, ignore) then
				return origin, place
			end
		end
	end
	if
		canStay
		and home >= ideal - CaptureSceneConfig.SECRET_LAST_NEAR
		and home <= ideal + CaptureSceneConfig.SECRET_LAST_FAR
	then
		return direct, placeAt(direct, home, floorHome)
	end
	return nil, nil
end

-- Cherche une orientation où le monstre tient à sa distance de scène (11 studs en général), sur un sol à peu près plat, bien visible.
local function findPlace(character: Model, ground: Vector3, target: Model, rig: CaptureMotion.Rig): (CFrame?, CFrame?)
	if rig.own and rig.own.camera then
		return findSecretPlace(character, ground, target, rig, rig.own.distance)
	end
	local params = makeParams(character, target)
	local spotAt = CaptureMotion.monsterPosition(rig)
	local flat = (rig.root.Position - ground) * Vector3.new(1, 0, 1)
	local direct = if flat.Magnitude > 0.5 then CFrame.lookAlong(ground, flat.Unit) else CFrame.new(ground)
	local first = CaptureMotion.sample(CaptureMotion.get("Launch"), 0).camera
	local size = rig.root.Size * Vector3.new(0.8, 0.7, 0.8)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { character, target }
	overlap.RespectCanCollide = true
	local spareOrigin: CFrame? = nil
	local sparePlace: CFrame? = nil
	for _, turn in TURNS do
		local origin = direct * CFrame.Angles(0, math.rad(turn), 0)
		local spot = origin * spotAt
		local height = groundAt(spot, params)
		local middle = groundAt(origin * (spotAt / 2), params)
		if height == nil or middle == nil then
			continue
		end
		if math.abs(height - ground.Y) > MAX_STEP or math.abs(middle - ground.Y) > MAX_STEP then
			continue
		end
		local place = CaptureMotion.monsterRoot(origin, rig) + Vector3.yAxis * (height - ground.Y)
		if #Workspace:GetPartBoundsInBox(place + Vector3.yAxis * size.Y * 0.2, size, overlap) > 0 then
			continue
		end
		local camera = (origin * first * cameraBack(rig)).Position
		local head = ground + Vector3.yAxis * 4.5
		local ignore: { Instance } = { character, target }
		if not isVisible(head, camera, ignore) or not isVisible(camera, place.Position, ignore) then
			continue
		end
		-- Le câble ne doit pas traverser une plante ; à défaut, la première place convenable fait l'affaire
		if isVisible(ground + Vector3.yAxis * CABLE_HEIGHT, place.Position, ignore) then
			return origin, place
		elseif spareOrigin == nil then
			spareOrigin, sparePlace = origin, place
		end
	end
	return spareOrigin, sparePlace
end

-- ===================================================================== clips
local function clipTime(s: Stage): number
	local track = s.track
	if track and track.IsPlaying and track.Length > 0 then
		return track.TimePosition -- la piste du joueur commande le monstre : ils restent synchronisés
	end
	return s.offset + os.clock() - s.startedAt
end

local function playClip(s: Stage, name: CaptureMotion.ClipName, from: number)
	local old = s.track
	local new = s.tracks[name]
	s.clip = CaptureMotion.get(name, s.rig.family)
	s.previous = if old then s.sample else nil
	s.startedAt, s.offset, s.lastFx = os.clock(), from, from
	s.track = new
	s.fx:release()
	if old and old ~= new then
		old:Stop(CaptureMotion.FADE)
	end
	new:Play(if old then CaptureMotion.FADE else 0.05)
	new.TimePosition = from
	if from == 0 then
		s.lastFx = -1
	end
end

local function context(s: Stage, camera: CFrame, mouth: Vector3, ring: Vector3): CaptureFx.Context
	local head, paws = CaptureMotion.points(s.rig, s.sample)
	local function at(name: string, offset: number): Vector3
		local part = s.character:FindFirstChild(name)
		return if part and part:IsA("BasePart")
			then part.Position + Vector3.yAxis * offset
			else s.origin.Position + Vector3.yAxis * 2
	end
	local left, right = at("LeftFoot", -0.2), at("RightFoot", -0.2)
	local under = Vector3.zero
	local feet = (left + right) / 2
	for _, paw in paws do
		under += paw / #paws
	end
	return {
		camera = camera,
		points = {
			LF = left,
			RF = right,
			PFEET = feet,
			PGROUND = Vector3.new(feet.X, s.origin.Position.Y, feet.Z), -- penché en arrière, ses pieds passent sous le sol
			BODY = at("LowerTorso", 0),
			PHEAD = at("Head", 0),
			HOOK = CaptureMotion.collar(s.rig, s.sample),
			MFEET = under,
			MBODY = CaptureMotion.collar(s.rig, s.sample) + Vector3.yAxis * 0.4,
			MHEAD = head,
			MFRONT = Vector3.new(head.X, under.Y, head.Z), -- sol sous la tête
			MTORSO = CaptureMotion.torso(s.rig, s.sample),
		},
		paws = paws,
		from = mouth,
		to = ring,
		sag = s.sample.sag,
	}
end

-- ===================================================================== début et fin
local function hideCable(s: Stage)
	if s.ropeFx then
		s.ropeFx:hide()
	end
	for _, part in s.cable do
		part.Transparency = 1
	end
	for _, claw in s.claws do
		claw.copy.Transparency = 1
		claw.original.LocalTransparencyModifier = 0
	end
	if s.skinHead then
		s.skinHead:setAway(false)
	end
end

-- Sortie du câble : bout de l'objet pour un skin, entre les griffes sinon.
local function mouthOf(s: Stage): Vector3
	return if s.rope then s.rope.WorldPosition else s.handle.CFrame * CaptureMotion.MOUTH
end

-- Rend le grappin, le monstre et le corps du joueur. La caméra revient ensuite en douceur (mode « Out »).
local function setVeiled(model: Model, veiled: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if veiled then 1 else 0
		end
	end
end

-- Masque, sur cet écran seulement, les autres monstres qui passent entre la caméra et le monstre accroché.
local function hidePassersBy(s: Stage)
	if os.clock() < s.hideAt then
		return
	end
	s.hideAt = os.clock() + HIDE_INTERVAL
	local size = s.rig.root.Size
	local depth = -s.origin:PointToObjectSpace(s.place.Position).Z + size.Z / 2 + HIDE_MARGIN
	local width = size.X / 2 + HIDE_MARGIN
	for _, model in CollectionService:GetTagged(Constants.TAGS.MONSTER) do
		if model == s.target or not model:IsA("Model") or s.hidden[model] then
			continue
		end
		local root = model.PrimaryPart
		if root then
			local at = s.origin:PointToObjectSpace(root.Position)
			if math.abs(at.X) < width and at.Z < HIDE_MARGIN and at.Z > -depth then
				local labels: { BillboardGui } = {}
				for _, item in model:GetDescendants() do
					if item:IsA("BillboardGui") and item.Enabled then
						item.Enabled = false
						table.insert(labels, item)
					end
				end
				s.hidden[model] = labels
				setVeiled(model, true)
			end
		end
	end
end

local function release(s: Stage)
	hideCable(s)
	for model, labels in s.hidden do
		setVeiled(model, false)
		for _, label in labels do
			label.Enabled = true
		end
	end
	table.clear(s.hidden)
	CaptureGui.setCompact(false)
	GrappleController.setLocalRopeHidden(false)
	MonsterVisualsController.setStaged(nil)
	if s.target.Parent and s.rig.root.CFrame == s.place then
		s.rig.root.CFrame = s.home
	end
	if s.grip.Parent then
		s.grip.C1 = s.gripC1
	end
	if s.humanoid.Parent then
		s.humanoid.AutoRotate = s.autoRotate
	end
	for _, track in s.tracks do
		track:Stop(CaptureMotion.FADE)
	end
	if s.skinHead then
		s.skinHead:destroy()
	end
	s.fx:destroy()
	if s.epic then
		s.epic:destroy()
	end
	s.folder:Destroy()
end

local function finish(s: Stage)
	RunService:UnbindFromRenderStep(BIND_NAME)
	stage = nil
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CFrame = s.cameraFrom
		camera.FieldOfView = s.fovFrom
		camera.CameraType = Enum.CameraType.Custom -- seul mode utilisé ailleurs dans le jeu
	end
end

local function leave(s: Stage)
	if s.mode ~= "Out" then
		release(s)
		s.mode, s.modeAt = "Out", os.clock()
	end
end

local function onRender(dt: number)
	local s = stage
	local camera = Workspace.CurrentCamera
	if s == nil or camera == nil then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	if s.mode == "Out" then
		local alpha = math.clamp((os.clock() - s.modeAt) / CaptureSceneConfig.CAMERA_OUT, 0, 1)
		local smooth = alpha * alpha * (3 - 2 * alpha)
		camera.CFrame = s.cameraLast:Lerp(s.cameraFrom, smooth)
		camera.FieldOfView = s.fovLast + (s.fovFrom - s.fovLast) * smooth
		if alpha >= 1 then
			finish(s)
		end
		return
	end

	local arrival = math.clamp((os.clock() - s.modeAt) / CaptureSceneConfig.CAMERA_IN, 0, 1)
	local smooth = if s.mode == "Play" then arrival * arrival * (3 - 2 * arrival) else 1
	local sample = s.sample
	s.cameraLast = s.cameraFrom:Lerp(s.origin * sample.camera * cameraBack(s.rig), smooth)
	s.fovLast = s.fovFrom + (sample.fov - s.fovFrom) * smooth
	camera.CFrame = s.cameraLast
	camera.FieldOfView = s.fovLast
	if s.mode == "Reeling" then
		s.fx:update(dt)
		return
	elseif s.handle.Parent == nil then
		return
	end

	hidePassersBy(s)
	local mouth = mouthOf(s)
	local flying = sample.fly > 0.1
	local frame, scale, ring = CaptureMotion.hook(s.handle.CFrame, CaptureMotion.collar(s.rig, sample), sample)
	local skinHead = s.skinHead
	if skinHead then
		-- La pointe de la tête arrive là où arriverait celle des griffes ; le câble s'attache derrière elle
		local outside = if flying then HEAD_OUTSIDE else 0
		local back = frame * CFrame.new(0, 0, outside - (CaptureMotion.HOOK_REACH - skinHead.reach) * scale)
		ring = back.Position
		skinHead:setAway(flying)
		skinHead:place(back, scale, if flying then 1 else 0, dt)
	elseif #s.claws == 0 then
		ring = CaptureMotion.collar(s.rig, sample) -- grappin sans griffes : le câble va jusqu'au monstre
	end
	for _, claw in s.claws do
		claw.original.LocalTransparencyModifier = if flying then 1 else 0
		claw.copy.Transparency = if flying then 0 else 1
		claw.copy.Size = claw.original.Size * scale
		claw.copy.CFrame = frame * (claw.offset.Rotation + claw.offset.Position * scale)
	end
	local points = CaptureMotion.cable(mouth, if flying then ring else mouth, sample, CABLE_POINTS)
	for i, part in s.cable do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		part.Transparency = if length < 0.01 then 1 else 0
		if length >= 0.01 then
			part.Size = Vector3.new(CABLE_WIDTH, CABLE_WIDTH, length + 0.03)
			part.CFrame = CFrame.lookAt((a + b) / 2, b)
		end
	end
	local ropeFx = s.ropeFx
	if ropeFx then
		if flying then
			ropeFx:update(points, ring)
		else
			ropeFx:hide()
		end
	end
	if not s.struck and sample.fly > 0.98 then
		s.struck = true
		RopeFx.burst(s.ropeStyle, ring, 0.8)
	end
	s.fx:update(dt, context(s, camera.CFrame, mouth, ring))
end

local function onSimulation()
	local s = stage
	if s == nil or s.mode ~= "Play" then
		if s and s.mode == "Reeling" and os.clock() - s.modeAt > CaptureConfig.REEL_IN_DURATION then
			leave(s)
		end
		return
	end
	-- Fin anormale : joueur mort ou réapparu, outil rangé, monstre disparu, message de fin perdu
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		s.lostAt = nil
	elseif s.lostAt == nil then
		s.lostAt = os.clock()
	end
	local lostAt = s.lostAt
	if
		player.Character ~= s.character
		or s.humanoid.Health <= 0
		or s.handle.Parent == nil
		or not s.target:IsDescendantOf(Workspace)
		or (lostAt ~= nil and os.clock() - lostAt > LOST_DELAY)
	then
		leave(s)
		return
	end

	local elapsed = s.offset + os.clock() - s.startedAt
	local wanted = CaptureSceneLogic.nextClip({
		clip = s.clip.name,
		elapsed = elapsed,
		length = s.clip.length,
		powerDone = s.powerDone,
	}, { phase = phase, gauge = gauge, slipped = slipped }) :: CaptureMotion.ClipName
	if phase ~= "Final" then
		s.powerDone = false
	end
	if wanted ~= s.clip.name or (slipped and elapsed > 0.5) then
		if wanted == "Power" then
			s.powerDone = true
		end
		playClip(s, wanted, 0)
		elapsed = 0
	end
	slipped = false

	local sample = CaptureMotion.sample(s.clip, clipTime(s))
	local fade = math.clamp((os.clock() - s.startedAt) / CaptureMotion.FADE, 0, 1)
	if s.previous and fade < 1 then
		sample = CaptureMotion.blend(s.previous, sample, fade)
	end
	s.sample = sample

	-- Le serveur ne bouge pas un monstre accroché ; s'il le fait, on retient sa nouvelle place
	if s.rig.root.CFrame ~= s.place then
		s.home = s.rig.root.CFrame
		s.rig.root.CFrame = s.place
		s.place = s.rig.root.CFrame
	end
	CaptureMotion.applyMonster(s.rig, sample)

	local started = CaptureMotion.effects(s.clip, s.lastFx, elapsed)
	s.lastFx = elapsed
	if #started > 0 then
		local mouth = mouthOf(s)
		local points = context(s, s.cameraLast, mouth, CaptureMotion.collar(s.rig, sample))
		for _, effect in started do
			if s.epic and (effect.kind == "flash" or effect.kind == "roar" or effect.kind == "quake") then
				s.epic:strike(effect.kind, effect.power, s.rig.root)
			end
			s.fx:fire(effect.kind, effect.anchor, effect.power, effect.to - effect.from, points)
		end
	end
end

local function makePart(parent: Instance, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function begin(target: Model)
	local current = stage
	if current then
		if current.mode ~= "Out" then
			release(current)
		end
		finish(current)
	end
	local monsterId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local def = if typeof(monsterId) == "string" and CaptureSceneConfig.MONSTERS[monsterId]
		then MonsterConfig.get(monsterId)
		else nil
	local character = player.Character
	local camera = Workspace.CurrentCamera
	if def == nil or character == nil or camera == nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local hand = character:FindFirstChild("RightHand")
	local wrist = if hand then hand:FindFirstChild("RightWristRigAttachment") else nil
	local grip = if hand then hand:FindFirstChild("RightGrip") else nil
	local tool = character:FindFirstChild(GrappleConfig.TOOL_NAME)
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	if
		humanoid == nil
		or root == nil
		or not root:IsA("BasePart")
		or wrist == nil
		or not wrist:IsA("Attachment")
		or grip == nil
		or not grip:IsA("Weld")
		or handle == nil
		or not handle:IsA("BasePart")
		or humanoid.FloorMaterial == Enum.Material.Air
	then
		return
	end
	local tracks = loadTracks(character)
	if tracks == nil then
		return
	end
	local mutation = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local scale = MutationLogic.scaleFor(if typeof(mutation) == "string" then mutation else "", def.hitbox.Y)
	local rig = CaptureMotion.rig(target, def.rootHeight * scale)
	if rig == nil then
		return
	end
	local ground = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)
	local origin, place = findPlace(character, ground, target, rig)
	if origin == nil or place == nil then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "CaptureScene"
	folder.Parent = Workspace
	local cable: { BasePart } = {}
	local color = GrappleController.getLocalRopeColor()
	local ropeStyle = GrappleController.getLocalRopeStyle()
	for i = 1, CABLE_POINTS - 1 do
		cable[i] = makePart(folder, color)
	end
	-- Griffes : copies locales qui volent au bout du câble, les vraies sont masquées pendant ce temps
	local claws: { Claw } = {}
	for _, child in handle:GetChildren() do
		local original = if child:IsA("Motor6D") and child:GetAttribute("ClawSide") then child.Part1 else nil
		if original then
			local joint = child :: Motor6D
			local copy = original:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.Transparency = 1
			copy.Parent = folder
			table.insert(claws, { original = original, copy = copy, offset = joint.C0 * joint.C1:Inverse() })
		end
	end

	local skinHead = SkinHead.new(tool, folder)
	local rope = if skinHead then handle:FindFirstChild("RopeAttachment") else nil

	local home = rig.root.CFrame
	rig.root.CFrame = place
	root.CFrame = CFrame.lookAlong(root.Position, origin.LookVector)
	local clip = CaptureMotion.get("Launch", rig.family)
	local playerGui = player:WaitForChild("PlayerGui")
	local secret = CaptureEpic.look(def.id)
	local s: Stage = {
		character = character,
		humanoid = humanoid,
		target = target,
		rig = rig,
		origin = origin,
		home = home,
		place = rig.root.CFrame,
		handle = handle,
		grip = grip,
		gripC1 = grip.C1,
		claws = claws,
		skinHead = skinHead,
		rope = if rope and rope:IsA("Attachment") then rope else nil,
		cable = cable,
		ropeStyle = ropeStyle,
		ropeFx = RopeFx.new(folder, ropeStyle),
		struck = false,
		folder = folder,
		hidden = {},
		hideAt = 0,
		fx = CaptureFx.new(folder, playerGui, def.rarity, secret),
		epic = if secret then CaptureEpic.new(playerGui, def.displayName, secret.glow) else nil,
		tracks = tracks,
		track = nil,
		clip = clip,
		startedAt = os.clock(),
		offset = CaptureSceneConfig.LAUNCH_START,
		lastFx = 0,
		previous = nil,
		sample = CaptureMotion.sample(clip, CaptureSceneConfig.LAUNCH_START),
		powerDone = false,
		mode = "Play",
		modeAt = os.clock(),
		autoRotate = humanoid.AutoRotate,
		cameraFrom = camera.CFrame,
		cameraLast = camera.CFrame,
		fovFrom = SprintConfig.FOV_NORMAL, -- le joueur est arrêté : jamais le champ élargi de la course
		fovLast = camera.FieldOfView,
		lostAt = nil,
	}
	humanoid.AutoRotate = false
	grip.C1 = (wrist.CFrame * CaptureMotion.RIGHT_HAND_GRIP):Inverse() * grip.C0
	MonsterVisualsController.setStaged(target)
	GrappleController.setLocalRopeHidden(true)
	stage = s
	CaptureGui.setCompact(true)
	playClip(s, "Launch", CaptureSceneConfig.LAUNCH_START)
	-- Juste après la caméra de Roblox, avant les secousses (CameraShake)
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value, onRender)
end

-- ===================================================================== messages du serveur
local messageOrder = MessageOrder.new()

local function onCaptureEvent(kind: unknown, ...: unknown)
	local first, second = ...
	if (kind == "Started" or kind == "QtePrompt") and typeof(first) == "table" then
		messageOrder.mark((first :: any).seq)
	end
	if kind == "Started" then
		phase, slipped = "Reel", false
		gauge = if typeof(first) == "table" and typeof((first :: any).gauge) == "number"
			then (first :: any).gauge
			else CaptureConfig.START_GAUGE
		local target = hookedTarget
		if target and target.Parent then
			begin(target)
		end
	elseif kind == "QtePrompt" and typeof(first) == "table" then
		phase = if (first :: any).final == true then "Final" else "Qte"
	elseif kind == "QteResult" then
		slipped = slipped or (second ~= true and phase == "Qte")
	elseif kind == "FinalFailed" then
		phase, slipped = "Reel", true
	elseif kind == "Ended" then
		hookedTarget = nil
		local s = stage
		if s == nil or s.mode ~= "Play" then
			return
		elseif first == "Captured" then
			-- GrappleVisual attire maintenant une copie du monstre depuis sa place dans la scène
			s.mode, s.modeAt = "Reeling", os.clock()
			hideCable(s)
			s.fx:release()
			s.fx:endAura()
			if s.epic then
				s.epic:flash()
			end
			GrappleController.setLocalRopeHidden(false)
		else
			leave(s)
		end
	end
end

local function onSnapshot(snapshot: unknown)
	if typeof(snapshot) ~= "table" then
		return
	end
	local data = snapshot :: Remotes.CaptureSnapshot
	if not messageOrder.accept(data.seq) then
		return
	end
	gauge, phase = data.gauge, data.phase
end

-- Vrai tant que la scène tient la caméra, retour derrière le joueur compris.
function CaptureSceneController.isActive(): boolean
	return stage ~= nil
end

function CaptureSceneController.init() end

function CaptureSceneController.start()
	Remotes.getEvent("GrappleEvent").OnClientEvent:Connect(function(kind: unknown, shooter: unknown, target: unknown)
		if kind == "Hooked" and shooter == player and typeof(target) == "Instance" and target:IsA("Model") then
			hookedTarget = target
		end
	end)
	Remotes.getEvent("CaptureEvent").OnClientEvent:Connect(onCaptureEvent)
	Remotes.getUnreliableEvent("CaptureSnapshot").OnClientEvent:Connect(onSnapshot)
	RunService.PreSimulation:Connect(onSimulation)

	-- Prépare les données et les pistes à l'avance : rien à charger au moment de l'accroche
	for _, name in CLIPS do
		CaptureMotion.get(name)
		CaptureMotion.get(name, "Flyer")
	end
	local function prepare(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:WaitForChild("Animator", 10) then
			loadTracks(character)
		end
	end
	player.CharacterAdded:Connect(prepare)
	if player.Character then
		prepare(player.Character)
	end
end

return CaptureSceneController
