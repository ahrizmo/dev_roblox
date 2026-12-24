--!strict
-- WorldShape : emprise au sol d'un monde (module pur, testé). Un monde = ses îles (disques) ET l'espace entre elles :
-- escaliers, ponts et grottes sont entre les disques et doivent compter comme « dans le monde ».

export type Disc = { x: number, z: number, radius: number }

local WorldShape = {}

-- Bande qui relie deux îles, aussi large qu'elles à chaque bout
local function inLink(a: Disc, b: Disc, x: number, z: number, margin: number): boolean
	local dx, dz = b.x - a.x, b.z - a.z
	local lengthSquared = dx * dx + dz * dz
	local t = if lengthSquared > 0 then math.clamp(((x - a.x) * dx + (z - a.z) * dz) / lengthSquared, 0, 1) else 0
	local reach = a.radius + (b.radius - a.radius) * t + margin
	return (x - a.x - dx * t) ^ 2 + (z - a.z - dz * t) ^ 2 <= reach * reach
end

local function side(a: Disc, b: Disc, x: number, z: number): number
	return (b.x - a.x) * (z - a.z) - (b.z - a.z) * (x - a.x)
end

local function inTriangle(a: Disc, b: Disc, c: Disc, x: number, z: number): boolean
	local s1, s2, s3 = side(a, b, x, z), side(b, c, x, z), side(c, a, x, z)
	return (s1 >= 0 and s2 >= 0 and s3 >= 0) or (s1 <= 0 and s2 <= 0 and s3 <= 0)
end

function WorldShape.contains(discs: { Disc }, x: number, z: number, margin: number): boolean
	for i, a in discs do
		for j = i, #discs do
			if inLink(a, discs[j], x, z, margin) then
				return true
			end
		end
	end
	-- Milieu du monde, loin de toutes les bandes
	for i = 1, #discs - 2 do
		for j = i + 1, #discs - 1 do
			for k = j + 1, #discs do
				if inTriangle(discs[i], discs[j], discs[k], x, z) then
					return true
				end
			end
		end
	end
	return false
end

return table.freeze(WorldShape)
