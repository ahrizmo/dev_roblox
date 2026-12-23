--!strict
-- PetAnimator : anime les pièces d'un familier (modèle local, ancré) autour des pivots écrits par World/PetModelBuilder.
-- Les angles viennent de Modules/PetMotion ; toutes les pièces sont déplacées en un seul appel (BulkMoveTo).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PetMotion = require(ReplicatedStorage.Shared.Modules.PetMotion)

local WALK_SPEED = 2 -- studs/s au-dessus desquels le familier marche vraiment
local WALK_BLEND = 8 -- vitesse du passage arrêt <-> marche

local PetAnimator = {}
PetAnimator.__index = PetAnimator
PetAnimator.BASE_HEIGHT = "BaseHeight" -- attribut du modèle : hauteur du pivot au-dessus des pieds

type Piece = { group: string, rest: CFrame }
type Fields = {
	parts: { BasePart },
	pieces: { Piece },
	pivots: { [string]: Vector3 },
	phase: number,
	walk: number,
}
export type Animator = typeof(setmetatable({} :: Fields, PetAnimator))

-- nil si le modèle n'a pas de parties mobiles (cube provisoire).
function PetAnimator.new(model: Model): Animator?
	local root = model.PrimaryPart
	if root == nil or model:GetAttribute(PetAnimator.BASE_HEIGHT) == nil then
		return nil
	end
	local parts: { BasePart } = {}
	local pieces: { Piece } = {}
	local pivots: { [string]: Vector3 } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local group = part:GetAttribute("Group")
			local pivot = part:GetAttribute("Pivot")
			local name = if typeof(group) == "string" then group else "Root"
			table.insert(parts, part)
			table.insert(pieces, { group = name, rest = root.CFrame:ToObjectSpace(part.CFrame) })
			pivots[name] = if typeof(pivot) == "Vector3" then pivot else Vector3.zero
		end
	end
	local fields: Fields = { parts = parts, pieces = pieces, pivots = pivots, phase = 0, walk = 0 }
	return setmetatable(fields, PetAnimator)
end

-- moved : distance horizontale parcourue pendant dt
function PetAnimator.advance(self: Animator, dt: number, moved: number)
	local speed = if dt > 0 then moved / dt else 0
	local target = math.clamp(speed / WALK_SPEED, 0, 1)
	self.walk += (target - self.walk) * (1 - math.exp(-WALK_BLEND * dt))
	self.phase = (self.phase + math.min(moved, 1) * PetMotion.STRIDE) % (2 * math.pi)
end

function PetAnimator.hop(self: Animator): number
	return PetMotion.hop(self.phase, self.walk)
end

function PetAnimator.pose(self: Animator, cframe: CFrame, t: number)
	local turns: { [string]: CFrame } = {}
	local function turn(group: string): CFrame
		local known = turns[group]
		if known then
			return known
		end
		local pivot = CFrame.new(self.pivots[group] or Vector3.zero)
		local result = pivot * CFrame.Angles(PetMotion.angles(group, t, self.phase, self.walk)) * pivot:Inverse()
		local parent = PetMotion.PARENTS[group]
		if parent then
			result = turn(parent) * result
		end
		turns[group] = result
		return result
	end
	local cframes: { CFrame } = {}
	for index, piece in self.pieces do
		cframes[index] = cframe * turn(piece.group) * piece.rest
	end
	Workspace:BulkMoveTo(self.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

return PetAnimator
