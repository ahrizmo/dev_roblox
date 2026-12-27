--!strict
-- SkinRig : transforme les poses de SkinMotion en CFrame (repère de la poignée), pour le serveur (modèles immobiles) et le
-- client (objet en main, tête en vol). Une pièce de skin porte les attributs Group et Pivot.

local SkinMotion = require(script.Parent.SkinMotion)

export type Pivots = { [string]: Vector3 }

local SkinRig = {}

SkinRig.GROUP = "SkinGroup" -- string : partie mobile de la pièce
SkinRig.PIVOT = "SkinPivot" -- Vector3 : pivot de cette partie, repère de la poignée
SkinRig.TOOL_SKIN = "GrappleSkin" -- string, sur l'outil
SkinRig.PART_COUNT = "SkinPartCount" -- number, sur l'outil : nombre de pièces du skin

-- Déplacement de chaque partie, à appliquer AVANT la place d'origine de la pièce (repère de la poignée).
-- base : mouvement de tout l'objet dans la main (facultatif).
-- headOnly : seulement la tête et ses enfants, comme si elle était détachée de l'objet.
function SkinRig.transforms(
	skinId: string,
	pivots: Pivots,
	state: SkinMotion.State,
	headOnly: boolean?,
	base: CFrame?
): { [string]: CFrame }
	local result: { [string]: CFrame } = {}
	for _, group in SkinMotion.GROUPS[skinId] or {} do
		local name = group.name
		if headOnly and not SkinMotion.isInHead(skinId, name) then
			continue
		end
		local parent = if group.parent then result[group.parent] else nil
		local frame = parent or base or CFrame.identity
		local pose = SkinMotion.pose(skinId, name, state)
		local pivot = pivots[name]
		if pose and pivot then
			local turn = Vector3.new(pose.rx, pose.ry, pose.rz)
			local angle = turn.Magnitude
			local rotation = if angle > 1e-5 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
			frame *= CFrame.new(pivot + Vector3.new(pose.x, pose.y, pose.z)) * CFrame.Angles(0, 0, pose.roll) * rotation * CFrame.new(
				-pivot
			)
		end
		result[name] = frame
	end
	return result
end

-- Point d'attache de la corde : le pivot de la tête, porté par son parent (bout de la canne).
function SkinRig.ropePoint(skinId: string, pivots: Pivots, transforms: { [string]: CFrame }): Vector3
	local pivot = pivots[SkinMotion.HEAD] or Vector3.zero
	for _, group in SkinMotion.GROUPS[skinId] or {} do
		if group.name == SkinMotion.HEAD and group.parent then
			local parent = transforms[group.parent]
			return if parent then parent * pivot else pivot
		end
	end
	return pivot
end

return table.freeze(SkinRig)
