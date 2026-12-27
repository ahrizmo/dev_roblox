--!strict
-- CaptureMotion : lit les duos de capture (Clips/*) côté client. Purement visuel : ne décide jamais d'une capture.
-- Rien ne démarre tout seul : c'est le script appelant qui choisit le clip, le temps et ce qu'il applique.
--
-- Repère « scène » : joueur à l'origine au niveau du sol, face à -Z. Monstre : `monsterRoot`, face au joueur.
-- Deux familles de monstres : quadrupèdes (données du Spore-Fox) et volants (Rune-Owl), mis à l'échelle de leur taille.
-- Joueur, grappin et caméra sont communs : un clip de volant ne remplace que le monstre et les effets.
-- Autres formes (insectes, serpents, bipèdes, sphinx) et monstres Secret : une famille chacun (Clips/<Id>, OWN), avec leur
-- carrure exacte et leur distance ; les Secrets ont aussi leur propre caméra.

local Clips = script.Clips

local CaptureMotion = {}

export type ClipName = "Launch" | "Pull_1" | "Pull_2" | "Pull_3" | "Flee" | "Struggle" | "Power" | "Exhausted"

export type Family = string -- "Quadruped", "Flyer", ou l'id d'un monstre de OWN

export type Effect = { kind: string, from: number, to: number, anchor: string, power: number }

export type Clip = {
	name: string,
	player: string, -- nom de la KeyframeSequence du joueur
	monster: string,
	length: number, -- secondes
	loop: boolean,
	fps: number,
	fx: { Effect },
	frames: { { number } },
	bones: { string },
	poses: { { number } }, -- os du monstre, image par image (frames lui-même pour un quadrupède)
	cameraAt: number?, -- place de la caméra propre au clip dans une ligne de poses (nil = caméra commune)
}

-- Une image : os du monstre (torse : écart à sa position de repos ; autres : écart à leur articulation sur le torse),
-- puis grappin, crochet, câble et caméra dans le repère scène.
export type Sample = {
	bones: { [string]: CFrame },
	grip: CFrame, -- poignée du grappin
	hook: Vector3, -- crochet pendant le vol
	fly: number, -- 0 = dans le grappin, 1 = accroché
	sag: number,
	wave: number,
	camera: CFrame,
	fov: number,
}

export type Joint = { motor: Motor6D, bone: string, c0Inverse: CFrame, offset: CFrame }
-- Carrure d'un monstre qui a ses propres clips (Clips/<Id>/Rig)
export type OwnRig = {
	bones: { string },
	root: string, -- os qui porte le corps
	scaleBone: string, -- os dont la hauteur donne la taille du monstre
	distance: number,
	camera: boolean, -- caméra propre au monstre (Secret) ; sinon la caméra commune, reculée de `back` studs
	back: number,
	pivots: { [string]: Vector3 },
	collarBone: string,
	collar: Vector3,
	face: Vector3,
	feet: { Vector3 },
	spin: { [string]: number },
}
export type Rig = {
	family: Family,
	bones: { string },
	collar: Vector3, -- point d'accroche, par rapport à l'articulation du torse
	face: Vector3, -- visage, par rapport à l'articulation de la tête
	root: BasePart,
	height: number,
	scale: number,
	pivots: { [string]: Vector3 },
	joints: { Joint },
	own: OwnRig?,
	settledFor: Sample?, -- dernière image calculée par settle, et son résultat
	settled: { [string]: CFrame }?,
}

-- Ordre des groupes de 7 nombres (position, quaternion) au début d'une ligne ; suite : voir decode.
local BONES: { [Family]: { string } } = {
	Quadruped = { "Torso", "Head", "Tail", "LegFL", "LegFR", "LegBL", "LegBR" },
	Flyer = { "Torso", "Head", "Tail", "WingL", "WingR", "Legs" },
}
-- Monstres qui ont leurs propres clips
local OWN: { Family } = {
	"PrimordialWyrm",
	"PyramidWyrm",
	"Falotin",
	"SandPuff",
	"Grimopaille",
	"DuneScarab",
	"SunScarab",
	"SandstormScorpion",
	"MirageCobra",
	"SarcophagusCobra",
	"DuneSphinx",
	"VoidLarva",
	"VoidSentinel",
	"RiftMantis",
	"CipherLeviathan",
	"VoidSovereign",
	"ParadoxWyrm",
	"BasaltCrab",
	"ObsidianImp",
	"CinderPuff",
	"CraterGolem",
	"FrostfireLich",
	"GalaxyDragon",
	"SnowballPenguin",
	"FrostCorsair",
	"AuroraPhoenix",
	"SnowSeal",
	"FrostYeti",
	"EchoJelly",
}
local BURIED = -0.8 -- monstre sous terre : le câble disparaît dans le sable au-dessus de lui
-- Groupes qui suivent un autre os (quand ils ne sont pas eux-mêmes un os de la famille)
local ALIASES: { [string]: string } = {
	Eyes = "Head",
	HeadL = "Head",
	HeadR = "Head",
	EarL = "Head",
	EarR = "Head",
	Pouch = "Head",
	Halo = "Head",
	Trunk = "Head",
	LowL = "WingL", -- deuxième paire d'ailes
	LowR = "WingR",
}
local LEGS = { "LegFL", "LegFR", "LegBL", "LegBR" }
local REFERENCE_LEG_HEIGHT = 1.6103 -- hauteur moyenne des hanches du Spore-Fox
local REFERENCE_NECK_HEIGHT = 2.2969 -- hauteur du cou du Rune-Owl
local HOOK_REACH = 1.9 -- de la poignée à la pointe des griffes
local HOOK_RING = 1.5 -- de la pointe des griffes à l'anneau du câble
local MAX_SINK = 0.25 -- enfoncement toléré d'une patte (la boîte d'une patte dépasse un peu sa vraie forme)
local MAX_BODY_SINK = 0.42 -- même tolérance pour le corps et la tête : mesurée sur le Spore-Fox, que ce réglage ne change pas
local MAX_HEAD_SINK = 0.3
local MAX_FLYER_SINK = 0.2 -- un volant à bout de forces touche le sol, sans y entrer
local HEAD_STEPS = 6 -- précision de la recherche de l'angle de tête
local COLLAR = Vector3.new(0.05, -0.1367, -1.66) -- point d'accroche du Spore-Fox, depuis l'articulation de son torse
local FACE = Vector3.new(0, 0.8, -0.7)

CaptureMotion.MONSTER_POSITION = Vector3.new(0.5, 0, -11)
-- Poignée du grappin par rapport au poignet (RightWristRigAttachment de la RightHand) : identique dans tous les clips dès que les deux mains tiennent l'outil.
CaptureMotion.RIGHT_HAND_GRIP = CFrame.new(-0.42, -0.26, -0.05) * CFrame.Angles(0, 0, 0.334)
CaptureMotion.LEFT_HAND_TO_HANDLE = 0.48 -- la main gauche tient le grappin 0,48 stud devant la poignée
CaptureMotion.MOUTH = Vector3.new(0, 0, -0.98) -- sortie du câble, dans le repère de la poignée
CaptureMotion.HOOK_REACH = HOOK_REACH
CaptureMotion.HOOK_SCALE = 1.3 -- les griffes grossissent en vol, pour rester lisibles
CaptureMotion.FADE = 0.2 -- fondu conseillé entre deux clips (secondes)

local cache: { [string]: Clip } = {}

local function parse(rows: { string }): { { number } }
	local frames: { { number } } = {}
	for i, row in rows do
		local values: { number } = {}
		for k, text in string.split(row, ",") do
			values[k] = tonumber(text) :: number
		end
		frames[i] = values
	end
	return frames
end

-- Carrure propre à cette famille, nil pour les quadrupèdes et les volants.
function CaptureMotion.ownRig(family: Family): OwnRig?
	if table.find(OWN, family) == nil then
		return nil
	end
	return (require :: any)(((Clips :: any):FindFirstChild(family) :: any):FindFirstChild("Rig"))
end

function CaptureMotion.get(name: ClipName, family: Family?): Clip
	local kind: Family = family or "Quadruped"
	local key = kind .. name
	local cached = cache[key]
	if cached then
		return cached
	end
	if kind ~= "Quadruped" then
		local base = table.clone(CaptureMotion.get(name))
		local data = (require :: any)(((Clips :: any):FindFirstChild(kind) :: any):FindFirstChild(name))
		local own = CaptureMotion.ownRig(kind)
		base.monster, base.fx, base.poses = data.monster, data.fx, parse(data.rows)
		base.bones = if own then own.bones else BONES.Flyer
		base.cameraAt = if own and own.camera then #own.bones * 7 + 1 else nil
		cache[key] = base
		return base
	end
	local data = (require :: any)(Clips:FindFirstChild(name))
	local frames = parse(data.rows)
	local clip: Clip = {
		name = name,
		player = data.player,
		monster = data.monster,
		length = (#frames - 1) / data.fps,
		loop = data.loop,
		fps = data.fps,
		fx = data.fx,
		frames = frames,
		bones = BONES.Quadruped,
		poses = frames,
	}
	cache[key] = clip
	return clip
end

local function cframeAt(row: { number }, i: number): CFrame
	return CFrame.new(row[i], row[i + 1], row[i + 2], row[i + 3], row[i + 4], row[i + 5], row[i + 6])
end

local function decode(clip: Clip, index: number): Sample
	local row, pose = clip.frames[index], clip.poses[index]
	local bones: { [string]: CFrame } = {}
	for b, bone in clip.bones do
		bones[bone] = cframeAt(pose, b * 7 - 6)
	end
	local own = clip.cameraAt
	return {
		bones = bones,
		grip = cframeAt(row, 50),
		hook = Vector3.new(row[57], row[58], row[59]),
		fly = row[60],
		sag = row[61],
		wave = row[62],
		camera = if own then cframeAt(pose, own) else cframeAt(row, 63),
		fov = if own then pose[own + 7] else row[70],
	}
end

-- Mélange deux images (interpolation ou fondu entre deux clips).
function CaptureMotion.blend(a: Sample, b: Sample, alpha: number): Sample
	local bones: { [string]: CFrame } = {}
	for bone, value in a.bones do
		bones[bone] = value:Lerp(b.bones[bone], alpha)
	end
	local function mix(x: number, y: number): number
		return x + (y - x) * alpha
	end
	return {
		bones = bones,
		grip = a.grip:Lerp(b.grip, alpha),
		hook = a.hook:Lerp(b.hook, alpha),
		fly = mix(a.fly, b.fly),
		sag = mix(a.sag, b.sag),
		wave = mix(a.wave, b.wave),
		camera = a.camera:Lerp(b.camera, alpha),
		fov = mix(a.fov, b.fov),
	}
end

-- Image du clip au temps donné (secondes) : boucle, ou reste sur la dernière image.
function CaptureMotion.sample(clip: Clip, time: number): Sample
	local t = if clip.loop then time % clip.length else math.clamp(time, 0, clip.length)
	local position = t * clip.fps
	local i = math.min(math.floor(position), #clip.frames - 2)
	return CaptureMotion.blend(decode(clip, i + 1), decode(clip, i + 2), position - i)
end

-- Effets qui commencent dans ]from, to] (temps écoulés depuis le début du clip, sans modulo ; from = -1 au premier appel).
function CaptureMotion.effects(clip: Clip, from: number, to: number): { Effect }
	local found: { Effect } = {}
	for _, effect in clip.fx do
		if clip.loop then
			local cycle = math.max(0, math.floor((from - effect.from) / clip.length) + 1)
			if effect.from + cycle * clip.length <= to then
				table.insert(found, effect)
			end
		elseif effect.from > from and effect.from <= to then
			table.insert(found, effect)
		end
	end
	return found
end

-- Os d'une part d'après son nom (« SporeFox_LegFL_Glow » -> LegFL). Tout groupe inconnu suit le torse.
local function boneOf(partName: string, bones: { string }): string
	local group = string.match(partName, "^[^_]+_([^_]+)") or "Torso"
	if string.match(group, "^Tail%d*$") and table.find(bones, "Tail") then
		return "Tail"
	end
	if not table.find(bones, group) then
		group = ALIASES[group] or group
	end
	return if table.find(bones, group) then group else "Torso"
end

-- Volant : deux ailes et des pattes d'un seul bloc. Tout le reste est traité comme un quadrupède.
local function familyOf(root: BasePart): Family
	for _, id in OWN do
		for _, child in root:GetChildren() do
			local part = if child:IsA("Motor6D") then child.Part1 else nil
			if part and string.match(part.Name, "^[^_]+") == id then
				return id
			end
		end
	end
	local found: { [string]: boolean } = {}
	for _, child in root:GetChildren() do
		local part = if child:IsA("Motor6D") then child.Part1 else nil
		local group = if part then string.match(part.Name, "^[^_]+_([^_]+)") else nil
		if group then
			found[group] = true
		end
	end
	return if found.WingL and found.WingR and found.Legs then "Flyer" else "Quadruped"
end

-- Prépare un monstre en maillages du jeu. nil si sa forme n'est pas prévue (garder alors l'animation actuelle).
function CaptureMotion.rig(model: Model, rootHeight: number): Rig?
	local root = model.PrimaryPart
	if root == nil then
		return nil
	end
	local family = familyOf(root)
	local own = CaptureMotion.ownRig(family)
	local bones = if own then own.bones else BONES[family]
	local pivots: { [string]: Vector3 } = {}
	local joints: { Joint } = {}
	local boxes: { [string]: { center: Vector3, size: Vector3 } } = {} -- part principale de chaque os, au repos
	for _, child in root:GetChildren() do
		local part = if child:IsA("Motor6D") then child.Part1 else nil
		local pivot = child:GetAttribute("Pivot")
		if part and typeof(pivot) == "Vector3" then
			local motor = child :: Motor6D
			local limb = string.match(part.Name, "^[^_]+_(Leg[^_]*)")
			if limb and not table.find(bones, limb) then
				return nil -- plus de 4 pattes, ou pattes d'un seul bloc
			end
			local bone = boneOf(part.Name, bones)
			-- pivot du groupe lui-même (un décor qui suit le torse ne doit pas déplacer celui du torse)
			local group = string.match(part.Name, "^[^_]+_([^_]+)")
			if group == bone or (pivots[bone] == nil and bone == "Tail") or group == "Tail0" then
				pivots[bone] = pivot + Vector3.new(0, rootHeight, 0)
			end
			local offset = CFrame.new(0, rootHeight, 0) * motor.C0 -- place de repos de la part, depuis le sol
			if string.match(part.Name, "^[^_]+_[^_]+$") and group == bone then
				boxes[bone] = { center = offset.Position, size = part.Size }
			end
			table.insert(joints, { motor = motor, bone = bone, c0Inverse = motor.C0:Inverse(), offset = offset })
		end
	end
	if own then
		for _, bone in bones do
			if pivots[bone] == nil then
				return nil
			end
		end
		local scale = pivots[own.scaleBone].Y / own.pivots[own.scaleBone].Y
		for bone, pivot in own.pivots do
			pivots[bone] = pivot * scale
		end
		return {
			family = family,
			bones = bones,
			collar = own.collar * scale,
			face = own.face * scale,
			root = root,
			height = rootHeight,
			scale = scale,
			pivots = pivots,
			joints = joints,
			own = own,
		}
	end
	if family == "Flyer" then
		local torso, head, legs = boxes.Torso, boxes.Head, boxes.Legs
		local base, neck = pivots.Torso, pivots.Head
		if torso == nil or head == nil or legs == nil or base == nil or neck == nil or pivots.Tail == nil then
			return nil
		end
		-- Pattes d'un seul bloc : elles tournent autour de leur sommet (même règle dans flyer.py)
		pivots.Legs = legs.center + Vector3.yAxis * legs.size.Y / 2
		return {
			family = family,
			bones = bones,
			collar = Vector3.new(0, neck.Y * 0.8, torso.center.Z - torso.size.Z / 2) - base,
			face = Vector3.new(0, head.center.Y - neck.Y, -0.3 * head.size.Z),
			root = root,
			height = rootHeight,
			scale = neck.Y / REFERENCE_NECK_HEIGHT,
			pivots = pivots,
			joints = joints,
		}
	end
	local height = 0
	for _, leg in LEGS do
		local pivot = pivots[leg]
		if pivot == nil then
			return nil
		end
		height += pivot.Y / #LEGS
	end
	local tail = pivots.Tail or pivots.Torso -- un crapaud n'a pas de queue : ce mouvement ne sert alors à rien
	if tail == nil or pivots.Torso == nil or pivots.Head == nil then
		return nil
	end
	pivots.Tail = tail
	local scale = height / REFERENCE_LEG_HEIGHT
	return {
		family = family,
		bones = bones,
		collar = COLLAR * scale,
		face = FACE * scale,
		root = root,
		height = rootHeight,
		scale = scale,
		pivots = pivots,
		joints = joints,
	}
end

-- Position de chaque articulation (repère du modèle, sol en Y = 0) ; `root` : os qui porte le corps. Fonction pure.
function CaptureMotion.pose(
	pivots: { [string]: Vector3 },
	scale: number,
	sample: Sample,
	root: string?
): { [string]: CFrame }
	local posed: { [string]: CFrame } = {}
	local body = root or "Torso"
	local delta = sample.bones[body]
	local torso = CFrame.new(pivots[body] + delta.Position * scale) * delta.Rotation
	posed[body] = torso
	for bone, value in sample.bones do
		local pivot = pivots[bone]
		if bone ~= body and pivot then
			posed[bone] = CFrame.new(torso * (pivot - pivots[body]) + value.Position * scale) * value.Rotation
		end
	end
	return posed
end

-- Place d'une part posée, depuis le sol.
local function placeOf(rig: Rig, posed: { [string]: CFrame }, joint: Joint): CFrame
	return posed[joint.bone] * CFrame.new(-rig.pivots[joint.bone]) * joint.offset
end

-- Enfoncement d'un groupe dans le sol (négatif = au-dessus), d'après les boîtes de ses parts.
local function sinkOf(rig: Rig, posed: { [string]: CFrame }, bone: string): number
	local sink = -math.huge
	for _, joint in rig.joints do
		local part = joint.motor.Part1
		if part and joint.bone == bone then
			local place, half = placeOf(rig, posed, joint), part.Size / 2
			local reach = math.abs(place.RightVector.Y) * half.X
				+ math.abs(place.UpVector.Y) * half.Y
				+ math.abs(place.LookVector.Y) * half.Z
			sink = math.max(sink, reach - place.Position.Y)
		end
	end
	return sink
end

-- Pose adaptée à la carrure du monstre. Les clips sont faits sur le Spore-Fox : un monstre court sur pattes, ou à la tête
-- basse, passerait dans le sol. La tête se relève juste assez, puis le corps monte ; les pattes restent posées au sol.
function CaptureMotion.settle(rig: Rig, sample: Sample): { [string]: CFrame }
	if rig.settledFor == sample and rig.settled then
		return rig.settled -- déjà calculée pour cette image
	end
	local own = rig.own
	local posed = CaptureMotion.pose(rig.pivots, rig.scale, sample, if own then own.root else nil)
	if own then
		-- Poses faites pour cette carrure exacte : rien à corriger. Sable, pierres et cercles magiques tournent sans fin.
		for bone, speed in own.spin do
			posed[bone] *= CFrame.Angles(0, math.rad(speed) * os.clock(), 0)
		end
		rig.settledFor, rig.settled = sample, posed
		return posed
	end
	if rig.family == "Flyer" then
		local sink = math.max(sinkOf(rig, posed, "Torso"), sinkOf(rig, posed, "Legs"), sinkOf(rig, posed, "Head"))
		for _, bone in rig.bones do
			posed[bone] += Vector3.yAxis * math.max(0, sink - MAX_FLYER_SINK)
		end
		rig.settledFor, rig.settled = sample, posed
		return posed
	end
	for _, leg in LEGS do
		posed[leg] += Vector3.yAxis * math.max(0, sinkOf(rig, posed, leg) - MAX_SINK)
	end
	local head = posed.Head
	if sinkOf(rig, posed, "Head") > MAX_HEAD_SINK then
		local _, yaw = head:ToOrientation()
		local level = CFrame.new(head.Position) * CFrame.Angles(0, yaw, 0)
		local low, high = 0, 1
		for _ = 1, HEAD_STEPS do
			local middle = (low + high) / 2
			posed.Head = head:Lerp(level, middle)
			if sinkOf(rig, posed, "Head") > MAX_HEAD_SINK then
				low = middle
			else
				high = middle
			end
		end
		posed.Head = head:Lerp(level, high)
	end
	local up = math.max(0, sinkOf(rig, posed, "Torso") - MAX_BODY_SINK, sinkOf(rig, posed, "Head") - MAX_HEAD_SINK)
	for _, bone in { "Torso", "Head", "Tail" } do
		posed[bone] += Vector3.yAxis * up
	end
	rig.settledFor, rig.settled = sample, posed
	return posed
end

-- Écrit la pose dans les Motor6D (à appeler à chaque image, à la place de l'animation habituelle du monstre).
function CaptureMotion.applyMonster(rig: Rig, sample: Sample)
	local posed = CaptureMotion.settle(rig, sample)
	for _, joint in rig.joints do
		joint.motor.Transform = joint.c0Inverse * CFrame.new(0, -rig.height, 0) * placeOf(rig, posed, joint)
	end
end

-- Place du monstre au sol, dans le repère scène.
function CaptureMotion.monsterPosition(rig: Rig): Vector3
	local at = CaptureMotion.MONSTER_POSITION
	return if rig.own then Vector3.new(at.X, 0, -rig.own.distance) else at
end

-- Place du Root du monstre, face au joueur. `scene` : sol sous le joueur, tourné vers le monstre.
function CaptureMotion.monsterRoot(scene: CFrame, rig: Rig): CFrame
	return scene
		* CFrame.new(CaptureMotion.monsterPosition(rig) + Vector3.new(0, rig.height, 0))
		* CFrame.Angles(0, math.pi, 0)
end

-- Point d'accroche du câble sur le monstre (monde), qui suit son torse.
function CaptureMotion.collar(rig: Rig, sample: Sample): Vector3
	local posed = CaptureMotion.settle(rig, sample)
	local at = (if rig.own then posed[rig.own.collarBone] else posed.Torso) * rig.collar
	if rig.own then
		at = Vector3.new(at.X, math.max(at.Y, BURIED), at.Z)
	end
	return rig.root.CFrame * CFrame.new(0, -rig.height, 0) * at
end

-- Articulation du corps (monde).
function CaptureMotion.torso(rig: Rig, sample: Sample): Vector3
	return rig.root.CFrame
		* CFrame.new(0, -rig.height, 0)
		* CaptureMotion.settle(rig, sample)[if rig.own then rig.own.root else "Torso"].Position
end

-- Tête du grappin (griffes) : repère équivalent à celui de la poignée pour y poser des copies des griffes, taille à
-- leur donner, et point où le câble s'attache. Griffes dans l'outil tant que sample.fly vaut 0.
function CaptureMotion.hook(handle: CFrame, collar: Vector3, sample: Sample): (CFrame, number, Vector3)
	local origin = handle * Vector3.new(0, 0, -HOOK_REACH)
	local toward = (collar - origin).Unit
	local head = origin:Lerp(collar - toward * 0.12, sample.fly)
	local scale = 1 + (CaptureMotion.HOOK_SCALE - 1) * math.min(1, sample.fly * 4)
	local rotation = handle.Rotation:Lerp(CFrame.lookAlong(Vector3.zero, toward), math.min(1, sample.fly * 6))
	local frame = CFrame.new(head) * rotation * CFrame.new(0, 0, HOOK_REACH * scale)
	return frame, scale, frame * Vector3.new(0, 0, -(HOOK_REACH - HOOK_RING) * scale)
end

-- Points du câble entre le grappin et le crochet (monde) : creux et vibration compris.
function CaptureMotion.cable(from: Vector3, to: Vector3, sample: Sample, count: number): { Vector3 }
	local points: { Vector3 } = {}
	local right = (to - from):Cross(Vector3.yAxis)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local belly = 4 * t * (1 - t)
		local wave = right * math.sin(t * 26) + Vector3.yAxis * (0.6 * math.cos(t * 21))
		points[i + 1] = from:Lerp(to, t) + (wave * sample.wave - Vector3.yAxis * sample.sag) * belly
	end
	return points
end

-- Points du monstre utiles aux effets (monde) : tête et dessous de chaque patte. Volant : le sol sous ses deux ailes, où leur
-- souffle soulève la poussière.
function CaptureMotion.points(rig: Rig, sample: Sample): (Vector3, { Vector3 })
	local posed = CaptureMotion.settle(rig, sample)
	local ground = rig.root.CFrame * CFrame.new(0, -rig.height, 0)
	local paws: { Vector3 } = {}
	if rig.own then
		local under = posed[rig.own.root].Position - rig.pivots[rig.own.root]
		for _, foot in rig.own.feet do
			table.insert(paws, ground * (Vector3.new(under.X, 0, under.Z) + foot * rig.scale))
		end
		return ground * posed.Head * rig.face, paws
	end
	if rig.family == "Flyer" then
		local under = posed.Torso.Position * Vector3.new(1, 0, 1)
		for _, side in { -1.3, 1.3 } do
			table.insert(paws, ground * (under + Vector3.xAxis * side * rig.scale))
		end
		return ground * posed.Head * rig.face, paws
	end
	for _, leg in LEGS do
		table.insert(paws, ground * posed[leg] * Vector3.new(0, -rig.pivots[leg].Y, 0))
	end
	return ground * posed.Head * rig.face, paws
end

return table.freeze(CaptureMotion)
