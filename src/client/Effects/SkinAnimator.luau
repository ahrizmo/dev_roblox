--!strict
-- SkinAnimator : anime localement un skin de grappin en main (Modules/SkinMotion) et le geste du bras au lancer.
-- Appelé par GrappleToolAnimator, une fois par image et par joueur proche, juste avant la physique (après les animations).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SkinMotion = require(ReplicatedStorage.Shared.Modules.SkinMotion)
local SkinRig = require(ReplicatedStorage.Shared.Modules.SkinRig)

type Rig = {
	skinId: string,
	motors: { { motor: Motor6D, group: string } },
	pivots: SkinRig.Pivots,
	rope: Attachment?,
	handle: BasePart,
}
type Entry = { open: number, pull: number, spin: number, wantOpen: boolean, wantPull: boolean, firedAt: number }

local SkinAnimator = {}

local OPEN_SPEED = 16 -- lissage exponentiel
local PULL_SPEED = 10

local rigs: { [Tool]: Rig } = setmetatable({}, { __mode = "k" }) :: any
local entries: { [Player]: Entry } = {}

local function getEntry(shooter: Player): Entry
	local entry = entries[shooter]
	if entry == nil then
		entry = { open = 0, pull = 0, spin = 0, wantOpen = false, wantPull = false, firedAt = -math.huge }
		entries[shooter] = entry
	end
	return entry
end

-- Tir en vol (`flying`), monstre accroché (`hooked`), ou ni l'un ni l'autre.
function SkinAnimator.setState(shooter: Player, flying: boolean, hooked: boolean)
	local entry = getEntry(shooter)
	if flying and not entry.wantOpen then
		entry.firedAt = os.clock()
	end
	entry.wantOpen, entry.wantPull = flying, hooked
end

local function getRig(tool: Tool): Rig?
	local cached = rigs[tool]
	if cached then
		return cached
	end
	local skinId = tool:GetAttribute(SkinRig.TOOL_SKIN)
	local handle = tool:FindFirstChild("Handle")
	if typeof(skinId) ~= "string" or handle == nil or not handle:IsA("BasePart") then
		return nil
	end
	local rig: Rig = { skinId = skinId, motors = {}, pivots = {}, rope = nil, handle = handle }
	for _, child in handle:GetChildren() do
		local part = if child:IsA("Motor6D") then child.Part1 else nil
		if child:IsA("Motor6D") and part then
			local group = part:GetAttribute(SkinRig.GROUP)
			local pivot = part:GetAttribute(SkinRig.PIVOT)
			if typeof(group) == "string" and typeof(pivot) == "Vector3" then
				table.insert(rig.motors, { motor = child, group = group })
				rig.pivots[group] = pivot
			end
		elseif child:IsA("Attachment") and child.Name == "RopeAttachment" then
			rig.rope = child
		end
	end
	if #rig.motors ~= tool:GetAttribute(SkinRig.PART_COUNT) or rig.rope == nil then
		return nil -- outil pas encore entièrement arrivé
	end
	rigs[tool] = rig
	return rig
end

-- Articulation R15 (AnimationConstraint, ou Motor6D sur un ancien avatar) : seul Transform est écrit, jamais C0 / C1.
local function bend(character: Model, partName: string, jointName: string, offset: CFrame)
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		local moving = joint :: any
		moving.Transform = offset * moving.Transform
	end
end

local function moveArm(owner: Player, character: Model, gesture: string, since: number)
	local arm = SkinMotion.arm(gesture, since)
	if arm == nil or owner:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return -- la scène de capture a ses propres animations
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator == nil or animator.EvaluationThrottled then
		return -- pose pas recalculée à cette image : les ajouts s'accumuleraient
	end
	bend(character, "RightUpperArm", "RightShoulder", CFrame.Angles(arm.shoulder, 0, arm.side))
	bend(character, "RightLowerArm", "RightElbow", CFrame.Angles(arm.elbow, 0, 0))
end

-- Vrai si l'outil a un skin (animé ici, rien d'autre à faire).
function SkinAnimator.update(owner: Player, character: Model, tool: Tool, dt: number): boolean
	if tool:GetAttribute(SkinRig.TOOL_SKIN) == nil then
		return false
	end
	local rig = getRig(tool)
	if rig == nil then
		return true
	end
	local now = os.clock()
	local entry = getEntry(owner)
	entry.open += ((if entry.wantOpen then 1 else 0) - entry.open) * (1 - math.exp(-OPEN_SPEED * dt))
	entry.pull += ((if entry.wantPull then 1 else 0) - entry.pull) * (1 - math.exp(-PULL_SPEED * dt))
	entry.spin += SkinMotion.spinRate(entry.open, entry.pull) * dt
	local since = now - entry.firedAt
	local skin = SkinConfig.SKINS[rig.skinId]
	local base = CFrame.identity
	if skin and skin.pullPitch and entry.pull > 0.01 then
		-- Relève l'objet jusqu'à cette inclinaison, quelle que soit la pose de la main (la scène de capture la baisse)
		local current = math.asin(math.clamp(rig.handle.CFrame.LookVector.Y, -1, 1))
		base = CFrame.Angles(entry.pull * math.max(0, math.rad(skin.pullPitch) - current), 0, 0)
	end
	local transforms = SkinRig.transforms(rig.skinId, rig.pivots, {
		t = now + owner.UserId % 11,
		open = entry.open,
		pull = entry.pull,
		kick = math.clamp(1 - since / SkinMotion.KICK_TIME, 0, 1),
		spin = entry.spin,
	}, false, base)
	for _, joint in rig.motors do
		joint.motor.Transform = transforms[joint.group] or CFrame.identity
	end
	local rope = rig.rope
	if rope then
		rope.Position = SkinRig.ropePoint(rig.skinId, rig.pivots, transforms)
	end
	if skin then
		moveArm(owner, character, skin.gesture, since)
	end
	return true
end

Players.PlayerRemoving:Connect(function(leaving)
	entries[leaving] = nil
end)

return SkinAnimator
