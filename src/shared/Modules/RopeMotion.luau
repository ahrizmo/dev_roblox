--!strict
-- RopeMotion : place des blocs lumineux autour d'une corde de grappin stylée (pur, sans API Roblox, testé par Lune).
-- Tout dépend seulement du temps et du numéro du bloc : rien n'est mémorisé d'une image à l'autre.
-- L'affichage (pièces, couleurs, éclats) est dans client/Effects/RopeFx.

export type Kind =
	"Embers"
	| "Waves"
	| "Ribbons"
	| "Crystals"
	| "Chain"
	| "Galaxy"
	| "Vines"
	| "Sand"
	| "Icicles"
	| "Lava"
	| "Storm"
	| "Rift"
	| "Chaos"

-- along : place sur la corde (0 = grappin, 1 = bout) ; right, up : écart en studs ; width, height, depth : taille
-- (depth suit la corde) ; spin : rotation autour de la corde (radians) ; shade : place dans la palette (0 à 1).
-- Une largeur de 0 = bloc caché.
type Mover = (
	index: number,
	count: number,
	time: number,
	length: number
) -> (number, number, number, number, number, number, number, number)

local TAU = 2 * math.pi

local RopeMotion = {}

local function frac(value: number): number
	return value - math.floor(value)
end

-- Nombre « au hasard » entre 0 et 1, toujours le même pour un bloc donné
local function hash(index: number, salt: number): number
	return frac(math.sin(index * 12.9898 + salt * 78.233) * 43758.5453)
end
RopeMotion.hash = hash

local function hidden(): (number, number, number, number, number, number, number, number)
	return 0, 0, 0, 0, 0, 0, 0, 0
end

-- Distance du bloc `k` sur `n`, régulièrement répartis, jamais plus serrés que `gap`. nil = au-delà du bout de la corde.
local function spread(k: number, n: number, length: number, gap: number): (number?, number)
	local step = math.max(length / n, gap)
	local distance = (k - 0.5) * step
	return if distance > length then nil else distance, step
end

local MOVERS: { [Kind]: Mover } = {}

-- Braise : charbons qui courent sur la corde, étincelles qui montent et refroidissent
function MOVERS.Embers(index, _count, time, length)
	if index % 3 == 0 then
		local along = frac(hash(index, 1) + time * 7 / math.max(length, 6))
		local size = 0.24 + 0.08 * math.sin(time * 11 + index)
		return along, 0, 0, size, size, size * 1.8, index, 0.12
	end
	local life = frac(time * (0.7 + 0.5 * hash(index, 2)) + hash(index, 3))
	local sway = math.sin(time * 5 + index * 2.1) * 0.22 * life
	local size = 0.27 * (1 - life) ^ 0.8
	return hash(index, 4), (hash(index, 5) - 0.5) * 0.3 + sway, 0.08 + 1.25 * life, size, size, size, life * 5, life
end

-- Lagon : vague qui ondule le long de la corde, gouttes qui giclent puis retombent
function MOVERS.Waves(index, count, time, length)
	if index % 3 ~= 0 then
		local k = index - math.floor(index / 3)
		local side = if k % 2 == 0 then 1 else -1
		local distance, step = spread(math.ceil(k / 2), math.ceil(count / 3), length, 0.4)
		if distance == nil then
			return hidden()
		end
		local swell = math.sin(distance * 1.5 - time * 8)
		local size = 0.17 + 0.07 * math.abs(swell)
		return distance / length,
			0.12 * side,
			swell * 0.34 * side,
			size,
			size,
			math.min(step, 0.7),
			0,
			0.5 - 0.5 * swell
	end
	local life = frac(time * 1.1 + hash(index, 1))
	local size = 0.2 * (1 - life * 0.7)
	local up = 0.2 + 2.2 * life - 3 * life * life
	return hash(index, 2), (hash(index, 3) - 0.5) * 1.6 * life, up, size, size * 1.4, size, 0, 0.9 - 0.6 * life
end

-- Aurore : deux voiles de lumière qui flottent de part et d'autre de la corde
function MOVERS.Ribbons(index, count, time, length)
	local side = if index % 2 == 0 then 1 else -1
	local distance, step = spread(math.ceil(index / 2), math.ceil(count / 2), length, 0.3)
	if distance == nil then
		return hidden()
	end
	local drift = distance * 0.75 - time * 2.6 * side
	local height = 0.42 + 0.3 * math.sin(drift * 1.7 + side)
	local right = side * 0.2 + math.sin(drift) * 0.24
	local up = 0.12 + height / 2 + 0.12 * math.sin(drift * 0.6)
	local shade = 0.5 + 0.5 * math.sin(distance * 0.5 - time * 1.8 + side * 0.8)
	return distance / length, right, up, 0.07, height, math.min(step * 0.82, 0.9), 0, shade
end

-- Améthyste : double hélice d'éclats de cristal, gonflée par une onde qui file vers la cible
function MOVERS.Crystals(index, count, time, length)
	local side = index % 2
	local distance = spread(math.ceil(index / 2), math.ceil(count / 2), length, 0.42)
	if distance == nil then
		return hidden()
	end
	local angle = distance * 1.15 - time * 4 + side * math.pi
	local gap = distance - frac(time * 0.9) * (length + 4) + 2
	local surge = math.exp(-gap * gap * 0.5)
	local radius = 0.34 + 0.16 * surge
	local long = 0.26 + 0.12 * hash(index, 1) + 0.3 * surge
	local thin = 0.13 + 0.08 * surge
	return distance / length,
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		long,
		thin,
		thin,
		angle,
		math.min(1, 0.25 * side + 0.35 * hash(index, 2) + 0.6 * surge)
end

-- Or royal : maillons qui défilent, paillettes qui scintillent autour
function MOVERS.Chain(index, count, time, length)
	if index % 3 ~= 0 then
		local k = index - math.floor(index / 3)
		local links = math.ceil(count * 2 / 3)
		local distance, step = spread(k, links, length, 0.42)
		if distance == nil then
			return hidden()
		end
		-- Un maillon sur deux est à plat, l'autre debout ; un reflet court le long de la chaîne
		local gleam = math.max(0, math.sin(distance * 0.7 - time * 6)) ^ 6
		return distance / length,
			0,
			0,
			0.4,
			0.13,
			math.min(step * 0.92, 0.75),
			if k % 2 == 0 then math.pi / 2 else 0,
			0.3 + 0.7 * gleam
	end
	local life = frac(time * 0.8 + hash(index, 1))
	local size = 0.2 * math.sin(math.pi * life)
	local angle = hash(index, 2) * TAU + time
	local radius = 0.45 + 0.35 * hash(index, 3)
	return hash(index, 4),
		math.cos(angle) * radius,
		math.sin(angle) * radius - 0.5 * life * life,
		size,
		size,
		size,
		math.pi / 4,
		1
end

-- Nébuleuse : trois bras en spirale qui respirent, étoiles qui s'allument autour
function MOVERS.Galaxy(index, count, time, length)
	if index % 4 ~= 0 then
		local k = index - math.floor(index / 4)
		local arm = k % 3
		local distance, step = spread(math.ceil(k / 3), math.ceil(count / 4), length, 0.36)
		if distance == nil then
			return hidden()
		end
		local angle = distance * 0.95 - time * 5 + arm * TAU / 3
		local radius = 0.42 + 0.14 * math.sin(distance * 0.6 - time * 3)
		local size = 0.17 + 0.07 * math.sin(distance * 2 - time * 7 + arm)
		return distance / length,
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			size,
			size,
			math.min(step * 0.8, 0.8),
			angle,
			frac(arm / 3 + distance * 0.05 - time * 0.25)
	end
	local life = frac(time * 0.6 + hash(index, 1))
	local size = 0.24 * math.sin(math.pi * life) ^ 2
	local angle = hash(index, 2) * TAU + time * 0.8
	local radius = 0.55 + 0.6 * hash(index, 3)
	return hash(index, 4), math.cos(angle) * radius, math.sin(angle) * radius, size, size, size, math.pi / 4, 0
end

-- Liane fleurie : deux tiges enroulées, feuilles qui battent, pétales qui tombent en tournoyant
function MOVERS.Vines(index, count, time, length)
	local role = index % 4
	if role == 0 then
		local life = frac(time * 0.55 + hash(index, 1))
		local size = 0.24 * math.sin(math.pi * life) ^ 0.6
		local right = math.sin(time * 2.4 + index) * 0.35 + (hash(index, 2) - 0.5) * 0.5
		return hash(index, 3),
			right,
			0.35 - 1.3 * life,
			size,
			size * 0.35,
			size,
			time * 3 + index,
			0.7 + 0.3 * hash(index, 4)
	end
	local k = (index - role) / 4 + 1
	local distance, step = spread(k, math.ceil(count / 4), length, 0.4)
	if distance == nil then
		return hidden()
	end
	local side = if role == 1 then 0 else math.pi
	if role < 3 then
		local angle = distance * 1.3 - time * 1.5 + side
		return distance / length,
			math.cos(angle) * 0.17,
			math.sin(angle) * 0.17,
			0.14,
			0.14,
			math.min(step * 1.05, 0.8),
			angle,
			0.12
	end
	-- Feuille plate tournée vers l'extérieur ; une sur trois est une fleur qui s'ouvre et se ferme
	local flower = k % 3 == 0
	local angle = distance * 2.1 - time * 1.5
	local beat = 0.5 + 0.5 * math.sin(time * 4 + k * 1.7)
	local width = if flower then 0.26 + 0.12 * beat else 0.42
	return distance / length,
		math.cos(angle) * 0.38,
		math.sin(angle) * 0.38,
		width,
		if flower then width else 0.08,
		if flower then width else 0.24,
		angle + (if flower then math.pi / 4 else (beat - 0.5) * 0.7),
		if flower then 0.85 else 0.4
end

-- Désert : blocs de grès posés sur la corde, tourbillon de sable qui s'élargit vers la cible puis se resserre
function MOVERS.Sand(index, count, time, length)
	if index % 4 == 0 then
		local distance = spread(index / 4, math.ceil(count / 4), length, 0.7)
		if distance == nil then
			return hidden()
		end
		local size = 0.2 + 0.1 * hash(index, 1)
		return distance / length, 0, 0, size, size, size * 1.7, distance * 0.6 + time * 0.8, 0.1
	end
	local travel = frac(hash(index, 2) + time * (5 + 3 * hash(index, 3)) / math.max(length, 6))
	local radius = (0.22 + 0.5 * math.sin(math.pi * frac(travel * 2))) * (0.7 + 0.3 * hash(index, 4))
	local angle = hash(index, 5) * TAU + time * 6 + travel * 9
	local size = 0.09 + 0.12 * hash(index, 6)
	return travel,
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		size,
		size,
		size * 2.2,
		angle,
		0.35 + 0.65 * hash(index, 7)
end

-- Montagnes glacées : stalactites qui poussent sous la corde, flocons (deux barres croisées) qui tombent
function MOVERS.Icicles(index, count, time, length)
	if index % 5 < 3 then
		local k = index - 2 * math.floor(index / 5)
		local distance, step = spread(k, math.ceil(count * 3 / 5) + 1, length, 0.32)
		if distance == nil then
			return hidden()
		end
		local grow = 0.5 + 0.5 * math.sin(distance * 0.9 - time * 2.5)
		local height = 0.18 + 0.3 * hash(index, 1) + 0.28 * grow
		return distance / length,
			(hash(index, 2) - 0.5) * 0.12,
			0.08 - height / 2,
			0.13,
			height,
			math.min(step * 0.6, 0.2),
			0,
			0.15 + 0.5 * grow
	end
	local flake = math.floor(index / 5)
	local life = frac(time * 0.45 + hash(flake, 3))
	local size = 0.4 * math.sin(math.pi * life) ^ 0.5
	local right = (hash(flake, 4) - 0.5) * 1.2 + math.sin(time * 2 + flake) * 0.15
	-- Une barre debout, une barre dans le sens de la corde : la croix se voit de côté
	local upright = index % 5 == 3
	return hash(flake, 5),
		right,
		0.6 - 1.5 * life,
		0.09,
		if upright then size else 0.09,
		if upright then 0.09 else size,
		0,
		1
end

-- Volcan : croûte de roche qui s'ouvre sur la lave au passage d'une poussée, gouttes qui tombent
function MOVERS.Lava(index, count, time, length)
	local role = index % 5
	if role == 0 then
		local life = frac(time * 0.9 + hash(index, 1))
		local size = 0.2 * (1 - 0.6 * life)
		return hash(index, 2),
			(hash(index, 3) - 0.5) * 0.3,
			-0.1 - 1.2 * life * life,
			size,
			size * 1.5,
			size,
			0,
			1 - 0.45 * life
	end
	local distance, step = spread((index - role) / 5 + 1, math.ceil(count / 5), length, 0.45)
	if distance == nil then
		return hidden()
	end
	local surge = math.max(0, math.sin(distance * 0.8 - time * 3.5)) ^ 2
	if role == 4 then
		local size = 0.2 + 0.12 * surge
		return distance / length, 0, 0, size, size, math.min(step, 1), 0, 0.6 + 0.4 * surge
	end
	local angle = role * TAU / 3 + 0.5 * hash(index, 4)
	local radius = 0.17 + 0.2 * surge
	local place = math.clamp((distance + (hash(index, 5) - 0.5) * step * 0.4) / length, 0, 1)
	return place,
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		0.13,
		0.27,
		math.min(step * 0.7, 0.6),
		angle,
		0.08 * hash(index, 6)
end

-- Îles célestes : bouffées de nuage qui gonflent, éclair en zigzag qui change de forme (jamais un clignotement franc)
function MOVERS.Storm(index, count, time, length)
	if index % 2 == 0 then
		local distance = spread(index / 2, math.ceil(count / 2), length, 0.36)
		if distance == nil then
			return hidden()
		end
		local puff = 0.5 + 0.5 * math.sin(time * 2.2 + hash(index, 1) * TAU)
		local size = 0.22 + 0.16 * hash(index, 2) + 0.1 * puff
		local angle = hash(index, 3) * TAU + time * 0.4
		return distance / length,
			math.cos(angle) * 0.2,
			math.sin(angle) * 0.14 + 0.06,
			size,
			size * 0.8,
			size * 1.2,
			0,
			0.45 * hash(index, 4)
	end
	local distance, step = spread((index + 1) / 2, math.ceil(count / 2), length, 0.36)
	if distance == nil then
		return hidden()
	end
	-- Zigzag en escalier : traits le long de la corde, reliés par des traits debout, d'un côté puis de l'autre
	local beat = time * 2.2
	local shape = math.floor(beat) % 97
	local k = (index + 1) / 2
	local function level(rung: number): number
		return (if rung % 2 == 0 then 1 else -1) * (0.14 + 0.48 * hash(rung, shape))
	end
	local rung = math.floor(k / 2)
	local thin = 0.11 * math.sin(math.pi * frac(beat)) ^ 0.4
	local angle = math.pi / 2 + (hash(shape, 7) - 0.5)
	local from, to = level(rung), level(rung + 1)
	local flat = k % 2 == 0
	local radius = if flat then from else (from + to) / 2
	return distance / length,
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		if flat then thin else math.min(1, math.abs(to - from) + thin),
		thin,
		if flat then math.min(step * 2, 1) else thin,
		angle,
		1
end

-- Dimension : cadres carrés qui filent sur la corde en tournant, cubes qui se téléportent autour
function MOVERS.Rift(index, count, time, length)
	if index % 6 >= 2 then
		local frame = math.floor(index / 6)
		local distance = spread(frame + 1, math.ceil((count + 1) / 6), length, 1)
		if distance == nil then
			return hidden()
		end
		local along = frac(distance / length + time * 2.2 / math.max(length, 4))
		local radius = (0.3 + 0.14 * math.sin(time * 3 + frame * 1.9)) * math.min(1, 6 * along, 6 * (1 - along))
		local turn = time * (if frame % 2 == 0 then 1.4 else -1.4) + frame * 0.5
		local angle = turn + (index % 6 - 2) * math.pi / 2
		return along,
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			0.09,
			radius * 2,
			0.09,
			angle,
			frac(frame * 0.37 + time * 0.15)
	end
	local beat = time * 1.6 + hash(index, 1)
	local jump = math.floor(beat) % 193
	local life = frac(beat)
	local size = 0.24 * math.min(1, 5 * life, 3 * (1 - life))
	local angle = hash(index, jump + 2) * TAU
	local radius = 0.5 + 0.45 * hash(index, jump + 200)
	return hash(index, jump + 400),
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		size,
		size,
		size,
		0,
		hash(index, jump + 600)
end

-- Infini : trois tresses de six couleurs, l'une à contresens, qui s'ouvrent au passage d'une onde ; éclats qui jaillissent
function MOVERS.Chaos(index, count, time, length)
	local role = index % 4
	if role == 0 then
		local life = frac(time * 0.9 + hash(index, 1))
		local out = math.sin(math.pi * life)
		local angle = hash(index, 2) * TAU + time * 1.5
		local radius = 0.2 + 0.9 * out
		local size = 0.26 * out
		return hash(index, 3),
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			size,
			size,
			size,
			angle,
			math.floor(hash(index, 4) * 6) / 5
	end
	local k = (index - role) / 4 + 1
	local distance, step = spread(k, math.floor(count / 4) + 1, length, 0.42)
	if distance == nil then
		return hidden()
	end
	local pulse = math.max(0, math.sin(distance * 0.5 - time * 4)) ^ 4
	local turn = if role == 2 then -1 else 1
	local angle = distance * 1.2 - time * 4.5 * turn + role * TAU / 3
	local radius = 0.24 + 0.42 * pulse
	local size = 0.16 + 0.14 * pulse
	return distance / length,
		math.cos(angle) * radius,
		math.sin(angle) * radius,
		size,
		size,
		math.min(step * 0.9, 0.7),
		angle + pulse * math.pi,
		((k + role * 2) % 6) / 5
end

RopeMotion.MOVERS = table.freeze(MOVERS)

function RopeMotion.place(
	kind: Kind,
	index: number,
	count: number,
	time: number,
	length: number
): (number, number, number, number, number, number, number, number)
	if length < 0.5 then
		return hidden()
	end
	return MOVERS[kind](index, count, time, length)
end

return table.freeze(RopeMotion)
