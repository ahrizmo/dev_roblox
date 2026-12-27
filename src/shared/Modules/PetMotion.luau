--!strict
-- PetMotion : angles des parties mobiles d'un familier (radians), selon le nom de son groupe Blender.
-- Module PUR (aucune API Roblox), testé par la CI. Repère Roblox : avant = -Z, côté gauche du familier (« L ») = -X.

local PetMotion = {}

-- Parties qui suivent une autre partie (mêmes parents que dans les scripts Blender)
PetMotion.PARENTS = table.freeze({
	EarL = "Head",
	EarR = "Head",
	Moon = "Head",
	Curl = "Body",
	FinL = "Body",
	FinR = "Body",
	Sun = "Tail",
}) :: { [string]: string }

PetMotion.STRIDE = 3.2 -- radians de foulée par stud parcouru

local LEG_SWING = 0.6

local LEGS: { [string]: number } = { LegFL = 1, LegBR = 1, LegFR = -1, LegBL = -1 }

-- phase : foulée accumulée ; walk : 0 (immobile) à 1 (en marche) ; t : temps en secondes.
-- Renvoie les rotations autour de X (tangage), Y (lacet) et Z (roulis).
function PetMotion.angles(group: string, t: number, phase: number, walk: number): (number, number, number)
	local side = if string.sub(group, -1) == "L" then -1 else 1
	local leg = LEGS[group]
	if leg then
		return math.sin(phase) * LEG_SWING * walk * leg, 0, 0
	elseif group == "Head" then
		return math.sin(t * 1.6) * 0.04, math.sin(t * 0.7) * 0.2 * (1 - walk), 0
	elseif group == "EarL" or group == "EarR" then
		-- petit frémissement de temps en temps
		local twitch = math.max(0, math.sin(t * 0.9 + side)) ^ 12 * math.sin(t * 22) * 0.12
		return walk * 0.15, 0, side * (math.sin(t * 2.1) * 0.05 + twitch)
	elseif group == "WingL" or group == "WingR" then
		return 0, 0, side * (0.22 + math.sin(t * 8) * 0.28)
	elseif group == "AngelL" or group == "AngelR" then
		-- grandes ailes d'un marcheur : elles respirent, et s'ouvrent un peu en marche
		return 0, side * math.sin(t * 1.5) * 0.08, side * (math.sin(t * 1.5) * 0.09 + walk * 0.1)
	elseif group == "FinL" or group == "FinR" then
		return 0, 0, side * math.sin(t * 4) * 0.35
	elseif group == "Tail" then
		return math.sin(t * 2) * 0.06, math.sin(t * 3) * (0.16 + 0.12 * walk), 0
	elseif group == "TailA" or group == "TailB" then
		local shift = if group == "TailA" then 0 else 1.4
		return math.sin(t * 1.8 + shift) * 0.1, math.sin(t * 2.4 + shift) * 0.16, 0
	elseif group == "Sun" then
		return 0, 0, t * 1.2 % (2 * math.pi)
	elseif group == "Halo" then
		return 0, t * 0.8 % (2 * math.pi), 0
	elseif group == "Moon" then
		return 0, math.sin(t * 1.2) * 0.3, 0
	elseif group == "Curl" then
		return math.sin(t * 2.6) * 0.08, 0, math.sin(t * 2.2) * 0.12
	elseif group == "Body" then
		return math.sin(t * 1.7) * 0.03, 0, math.sin(t * 2.2) * 0.05
	elseif group == "LegL" or group == "LegR" then
		return math.sin(t * 2 + side) * 0.08, 0, 0 -- pattes d'oiseau en vol
	end
	return 0, 0, 0
end

-- Petit rebond d'un marcheur (studs), deux par foulée ; nul à l'arrêt.
function PetMotion.hop(phase: number, walk: number): number
	return math.abs(math.sin(phase)) * 0.12 * walk
end

return table.freeze(PetMotion)
