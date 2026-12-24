--!strict
-- SpawnShape : forme d'une aire de monstres = un disque, plus des rectangles facultatifs (module pur, testé).
-- Coordonnées au sol, relatives au centre du disque. Les rectangles doivent toucher le disque : les monstres passent
-- de l'un à l'autre en marchant.

export type Rect = {
	x: number, -- centre du rectangle
	z: number,
	ux: number, -- axe de la largeur (unitaire) ; la profondeur est perpendiculaire
	uz: number,
	halfWidth: number,
	halfDepth: number,
}

local SpawnShape = {}

local MAX_DRAWS = 50

local function toLocal(rect: Rect, x: number, z: number): (number, number)
	local dx, dz = x - rect.x, z - rect.z
	return dx * rect.ux + dz * rect.uz, dz * rect.ux - dx * rect.uz
end

local function fromLocal(rect: Rect, along: number, across: number): (number, number)
	return rect.x + along * rect.ux - across * rect.uz, rect.z + along * rect.uz + across * rect.ux
end

local function inRect(rect: Rect, x: number, z: number, margin: number): boolean
	local along, across = toLocal(rect, x, z)
	return math.abs(along) <= rect.halfWidth + margin and math.abs(across) <= rect.halfDepth + margin
end

function SpawnShape.contains(radius: number, rects: { Rect }, x: number, z: number, margin: number): boolean
	if math.sqrt(x * x + z * z) <= radius + margin then
		return true
	end
	for _, rect in rects do
		if inRect(rect, x, z, margin) then
			return true
		end
	end
	return false
end

-- Point de l'aire le plus proche de (x, z) : lui-même s'il est dedans.
function SpawnShape.clamp(radius: number, rects: { Rect }, x: number, z: number): (number, number)
	if SpawnShape.contains(radius, rects, x, z, 0) then
		return x, z
	end
	local length = math.sqrt(x * x + z * z)
	local bestX, bestZ = x / length * radius, z / length * radius
	local best = length - radius
	for _, rect in rects do
		local along, across = toLocal(rect, x, z)
		local px, pz = fromLocal(
			rect,
			math.clamp(along, -rect.halfWidth, rect.halfWidth),
			math.clamp(across, -rect.halfDepth, rect.halfDepth)
		)
		local distance = math.sqrt((px - x) ^ 2 + (pz - z) ^ 2)
		if distance < best then
			bestX, bestZ, best = px, pz, distance
		end
	end
	return bestX, bestZ
end

-- Point tiré uniformément dans l'aire entière. `nextNumber` : nombre au hasard entre 0 et 1.
-- Une forme est choisie selon sa surface ; un point déjà couvert par une forme précédente est retiré, sinon les
-- parties communes seraient plus peuplées.
function SpawnShape.random(radius: number, rects: { Rect }, nextNumber: () -> number): (number, number)
	local disc = math.pi * radius * radius
	local total = disc
	for _, rect in rects do
		total += 4 * rect.halfWidth * rect.halfDepth
	end
	for _ = 1, MAX_DRAWS do
		local pick = nextNumber() * total - disc
		if pick < 0 then
			break
		end
		for index, rect in rects do
			pick -= 4 * rect.halfWidth * rect.halfDepth
			if pick < 0 or index == #rects then
				local x, z =
					fromLocal(rect, (nextNumber() * 2 - 1) * rect.halfWidth, (nextNumber() * 2 - 1) * rect.halfDepth)
				local covered = math.sqrt(x * x + z * z) <= radius
				for previous = 1, index - 1 do
					covered = covered or inRect(rects[previous], x, z, 0)
				end
				if not covered then
					return x, z
				end
				break
			end
		end
	end
	local angle = nextNumber() * 2 * math.pi
	local distance = radius * math.sqrt(nextNumber())
	return math.cos(angle) * distance, math.sin(angle) * distance
end

return table.freeze(SpawnShape)
