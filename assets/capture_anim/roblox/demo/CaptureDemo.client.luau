--!strict
-- Démonstration : enchaîne les 8 duos de capture. Montre comment brancher CaptureMotion (voir INTEGRATION.md).
-- RegisterKeyframeSequence ne marche que dans Studio : dans le jeu, utiliser les ids des animations publiées.

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CaptureMotion = require(ReplicatedStorage:WaitForChild("CaptureMotion"))
local animations = ReplicatedStorage:WaitForChild("CapturePlayerAnimations")

local CABLE_POINTS = 24
local ROPE_COLOR = Color3.fromHex("dff5c0")
local ORDER: { { clip: CaptureMotion.ClipName, turns: number } } = {
	{ clip = "Launch", turns = 1 },
	{ clip = "Pull_2", turns = 2 },
	{ clip = "Flee", turns = 1 },
	{ clip = "Pull_3", turns = 2 },
	{ clip = "Struggle", turns = 1 },
	{ clip = "Power", turns = 1 },
	{ clip = "Pull_1", turns = 2 },
	{ clip = "Exhausted", turns = 2 },
}

local player = Players.LocalPlayer
local monster = workspace:WaitForChild("DemoMonster", 90) :: Model
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local rightHand = character:WaitForChild("RightHand") :: BasePart
local leftHand = character:WaitForChild("LeftHand") :: BasePart
local rightGrip = rightHand:WaitForChild("RightGrip") :: Weld
local handle = character:WaitForChild("Grappin"):WaitForChild("Handle") :: BasePart
local animator = humanoid:WaitForChild("Animator") :: Animator
local camera = workspace.CurrentCamera
task.wait(1) -- toutes les pièces du monstre sont répliquées

local rig = CaptureMotion.rig(monster, monster:GetAttribute("RootHeight") :: number) :: CaptureMotion.Rig
assert(rig, "monstre non compatible")
local scene = root.CFrame * CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2), 0)
rig.root.CFrame = CaptureMotion.monsterRoot(scene, rig)

-- 1. Animations du joueur : une piste par clip
local tracks: { [string]: AnimationTrack } = {}
for _, entry in ORDER do
	local sequence = animations:FindFirstChild(CaptureMotion.get(entry.clip).player) :: KeyframeSequence
	local animation = Instance.new("Animation")
	animation.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence) :: any
	tracks[entry.clip] = animator:LoadAnimation(animation)
end

-- 2. Prise du grappin, sur l'écran du joueur seulement (l'outil du serveur ne change pas)
local wrist = rightHand:WaitForChild("RightWristRigAttachment") :: Attachment
rightGrip.C1 = (wrist.CFrame * CaptureMotion.RIGHT_HAND_GRIP):Inverse() * rightGrip.C0

-- 3. Câble : segments réutilisés à chaque image
local segments: { BasePart } = {}
for i = 1, CABLE_POINTS - 1 do
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = ROPE_COLOR
	part.Parent = workspace
	segments[i] = part
end

-- 4. Griffes : copies locales qui volent au bout du câble, les vraies sont masquées pendant ce temps
local claws: { { original: BasePart, copy: BasePart, offset: CFrame } } = {}
for _, motor in handle:GetChildren() do
	local original = if motor:IsA("Motor6D") and motor:GetAttribute("ClawSide") then motor.Part1 else nil
	if original then
		local joint = motor :: Motor6D
		local copy = original:Clone()
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.Parent = workspace
		table.insert(claws, { original = original, copy = copy, offset = joint.C0 * joint.C1:Inverse() })
	end
end

local index, startedAt = 0, 0
local clip = CaptureMotion.get("Launch")
local track: AnimationTrack? = nil
local previous: CaptureMotion.Sample? = nil -- pose quittée, pour le fondu
local current: CaptureMotion.Sample? = nil
local lastFx = -1
local stats = { effects = 0, frames = 0, leftMin = math.huge, leftMax = 0, drift = 0, jump = 0 }
local lastTorso: Vector3? = nil

local function nextClip()
	index = index % #ORDER + 1
	if index == 1 and stats.frames > 0 then
		local s = stats
		print(
			`[CaptureDemo] tour complet : {s.frames} images, {s.effects} effets, main gauche {string.format(
				"%.3f",
				s.leftMin
			)}`
				.. ` à {string.format("%.3f", s.leftMax)}, décalage joueur / monstre {string.format("%.3f", s.drift)} s,`
				.. ` plus grand pas du torse {string.format("%.2f", s.jump)} stud`
		)
	end
	local old = track
	clip = CaptureMotion.get(ORDER[index].clip)
	previous, startedAt, lastFx = current, os.clock(), -1
	local new = tracks[ORDER[index].clip]
	new:Play(CaptureMotion.FADE)
	if old and old ~= new then
		old:Stop(CaptureMotion.FADE)
	end
	track = new
end

-- Le temps de la piste du joueur commande le monstre, le câble et la caméra : ils restent synchronisés.
RunService.PreSimulation:Connect(function()
	local elapsed = os.clock() - startedAt
	if index == 0 or elapsed >= clip.length * ORDER[index].turns then
		nextClip()
		elapsed = 0
	end
	local playing = track :: AnimationTrack
	local sample = CaptureMotion.sample(clip, playing.TimePosition)
	local fade = math.clamp(elapsed / CaptureMotion.FADE, 0, 1)
	if previous and fade < 1 then
		sample = CaptureMotion.blend(previous, sample, fade)
	end
	current = sample
	CaptureMotion.applyMonster(rig, sample)

	-- mesures de contrôle
	local offset = math.abs(playing.TimePosition - elapsed % clip.length)
	if elapsed > 0.1 and playing.IsPlaying then
		stats.drift = math.max(stats.drift, math.min(offset, clip.length - offset))
	end
	local torso = CaptureMotion.pose(rig.pivots, rig.scale, sample).Torso.Position
	if lastTorso then
		stats.jump = math.max(stats.jump, (torso - lastTorso).Magnitude)
	end
	lastTorso = torso
	stats.frames += 1
	stats.effects += #CaptureMotion.effects(clip, lastFx, elapsed)
	lastFx = elapsed
end)

RunService:BindToRenderStep("CaptureDemo", Enum.RenderPriority.Camera.Value + 1, function()
	local sample = current
	if sample == nil then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = scene * sample.camera
	camera.FieldOfView = sample.fov
	local mouth = handle.CFrame * CaptureMotion.MOUTH
	local flying = sample.fly > 0.1
	local hookFrame, scale, ring = CaptureMotion.hook(handle.CFrame, CaptureMotion.collar(rig, sample), sample)
	for _, claw in claws do
		claw.original.LocalTransparencyModifier = if flying then 1 else 0
		claw.copy.Transparency = if flying then 0 else 1
		claw.copy.Size = claw.original.Size * scale
		claw.copy.CFrame = hookFrame * (claw.offset.Rotation + claw.offset.Position * scale)
	end
	local points = CaptureMotion.cable(mouth, if flying then ring else mouth, sample, CABLE_POINTS)
	for i, part in segments do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		part.Transparency = if length < 0.01 then 1 else 0
		if length >= 0.01 then
			part.Size = Vector3.new(0.14, 0.14, length + 0.03)
			part.CFrame = CFrame.lookAt((a + b) / 2, b)
		end
	end
	if clip.name ~= "Launch" then
		local attachment = leftHand:FindFirstChild("LeftWristRigAttachment") :: Attachment
		local gap = (attachment.WorldPosition - handle.Position).Magnitude
		stats.leftMin, stats.leftMax = math.min(stats.leftMin, gap), math.max(stats.leftMax, gap)
	end
end)
