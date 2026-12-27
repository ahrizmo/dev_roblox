--!strict
-- SkinHead : tête d'un skin de grappin (ventouse, bouchon, poulpe…) détachée de l'objet, au bout de la corde.
-- Copies locales et ancrées des pièces de l'outil, placées à chaque image par GrappleVisual (tir) ou par
-- CaptureSceneController (scène de capture). Purement visuel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinMotion = require(ReplicatedStorage.Shared.Modules.SkinMotion)
local SkinRig = require(ReplicatedStorage.Shared.Modules.SkinRig)

type Piece = { original: BasePart, copy: BasePart, group: string, rest: CFrame, size: Vector3 }

export type SkinHead = {
	reach: number, -- longueur de la tête, du bout de la corde à sa pointe (studs)
	-- Place la tête : `frame` = bout de la corde, tourné (-Z) vers la cible. `pull` : 0..1, elle tient le monstre.
	place: (self: SkinHead, frame: CFrame, scale: number, pull: number, dt: number) -> (),
	setAway: (self: SkinHead, away: boolean) -> (), -- vrai : la tête vole, celle de l'objet est masquée
	destroy: (self: SkinHead) -> (),
}

local SkinHead = {}

-- nil si l'outil n'a pas de skin (ou s'il n'est pas complet).
function SkinHead.new(tool: Instance?, parent: Instance): SkinHead?
	local skinId = tool and tool:GetAttribute(SkinRig.TOOL_SKIN)
	if tool == nil or typeof(skinId) ~= "string" then
		return nil
	end
	local handle = tool:FindFirstChild("Handle")
	if handle == nil then
		return nil
	end
	local pieces: { Piece } = {}
	local pivots: SkinRig.Pivots = {}
	for _, motor in handle:GetChildren() do
		local original = if motor:IsA("Motor6D") then motor.Part1 else nil
		local group = original and original:GetAttribute(SkinRig.GROUP)
		local pivot = original and original:GetAttribute(SkinRig.PIVOT)
		if original == nil or typeof(group) ~= "string" or typeof(pivot) ~= "Vector3" then
			continue
		end
		if SkinMotion.isInHead(skinId, group) then
			pivots[group] = pivot
			local copy = original:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.LocalTransparencyModifier = 0
			copy.Transparency = 1
			table.insert(pieces, {
				original = original,
				copy = copy,
				group = group,
				rest = (motor :: Motor6D).C1:Inverse(),
				size = original.Size,
			})
		end
	end
	local origin = pivots[SkinMotion.HEAD]
	if origin == nil then
		return nil
	end
	local reach = 0
	for _, piece in pieces do
		-- Pièces du modèle parallèles aux axes de la poignée : la longueur de l'avant est leur taille Y
		reach = math.max(reach, origin.Z - piece.rest.Position.Z + piece.size.Y / 2)
		piece.copy.Parent = parent
	end

	local away = false
	local clock, spin = 0, 0
	local head = {} :: SkinHead
	head.reach = reach

	function head.place(_self: SkinHead, frame: CFrame, scale: number, pull: number, dt: number)
		clock += dt
		spin += SkinMotion.spinRate(1 - pull, pull) * dt
		local open = 1 - pull * 0.5
		local transforms =
			SkinRig.transforms(skinId, pivots, { t = clock, open = open, pull = pull, kick = 0, spin = spin }, true)
		for _, piece in pieces do
			local move = transforms[piece.group] or CFrame.identity
			local offset = CFrame.new(-origin) * move * piece.rest
			piece.copy.Size = piece.size * scale
			piece.copy.CFrame = frame * (offset.Rotation + offset.Position * scale)
		end
	end

	function head.setAway(_self: SkinHead, value: boolean)
		if away == value then
			return
		end
		away = value
		for _, piece in pieces do
			piece.copy.Transparency = if value then 0 else 1
			piece.original.LocalTransparencyModifier = if value then 1 else 0
		end
	end

	function head.destroy(self: SkinHead)
		self:setAway(false)
		for _, piece in pieces do
			piece.copy:Destroy()
		end
		table.clear(pieces)
	end

	return head
end

return table.freeze(SkinHead)
