--!strict
-- SteerLogic : choix de direction des monstres (module pur, testé par tests/run.luau).
-- Angles en radians dans le plan du sol. Le terrain est connu par `probe(angle)` : distance libre dans cette direction,
-- de 0 à `look` (fournie par MonsterService, tests de volume contre le décor).

local SteerLogic = {}

SteerLogic.ALERT_EXIT = 1.35 -- un monstre inquiet ne se calme qu'au-delà de detectRadius × ce facteur

local OFFSETS = { 0, 25, -25, 50, -50, 75, -75, 100, -100, 125, -125, 150, -150, 180 } -- degrés
local MIN_FREE = 0.3 -- part de `look` : en dessous, la direction est un cul-de-sac
local AVOID_ANGLE = math.rad(20)

-- Écart signé entre deux angles, entre -pi et pi.
function SteerLogic.difference(a: number, b: number): number
	return (a - b + math.pi) % (2 * math.pi) - math.pi
end

-- Joueur assez proche pour inquiéter ? Avec une marge de sortie : sans elle, un monstre juste à la limite bascule
-- entre fuite et promenade à chaque image.
function SteerLogic.isAlert(wasAlert: boolean, distance: number, detectRadius: number): boolean
	return distance < detectRadius * (if wasAlert then SteerLogic.ALERT_EXIT else 1)
end

-- Meilleure direction proche de `desired`, ou nil si tout est bouché. `current` = cap actuel (évite d'hésiter entre la
-- gauche et la droite d'un obstacle) ; `avoid` = cap qui vient d'échouer.
function SteerLogic.choose(
	desired: number,
	current: number?,
	avoid: number?,
	look: number,
	probe: (angle: number) -> number
): number?
	local best: number? = nil
	local bestScore = -math.huge
	for _, offset in OFFSETS do
		local angle = desired + math.rad(offset)
		if avoid and math.abs(SteerLogic.difference(angle, avoid)) < AVOID_ANGLE then
			continue
		end
		local free = math.clamp(probe(angle) / look, 0, 1)
		if free < MIN_FREE then
			continue
		end
		if offset == 0 and free >= 1 then
			return angle -- rien ne gêne : cas courant, un seul relevé
		end
		local score = free + 0.9 * math.cos(math.rad(offset))
		if current then
			score += 0.35 * math.cos(SteerLogic.difference(angle, current))
		end
		if score > bestScore then
			best = angle
			bestScore = score
		end
	end
	return best
end

return table.freeze(SteerLogic)
