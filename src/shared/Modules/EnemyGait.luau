--!strict
-- EnemyGait : démarche des ennemis à membres articulés (gobelins), calculée sans API Roblox.
-- `cycle` = nombre de pas doubles déjà faits (avance avec la distance parcourue, voir STRIDE) ; `now` = secondes, pour ce
-- qui bouge aussi à l'arrêt ; `effort` = 0..1, capacité en cours (rage du coureur, appel aux armes du chef).
-- Angles en radians autour de l'articulation : X > 0 = un membre qui pend part vers l'avant ; X < 0 = le corps se penche
-- vers l'avant. Module PUR : utilisé par EnemyVisualsController, l'aperçu Blender et les tests Lune.

export type Rotation = { number } -- X, Y, Z
export type Pose = {
	lift: number, -- hauteur du corps (part de la taille de l'ennemi)
	body: Rotation,
	limbs: { [string]: Rotation },
}

local EnemyGait = {}

-- Distance d'un pas double, en part de la taille de l'ennemi ; nil = style sans membres (slimes)
EnemyGait.STRIDE = table.freeze({
	Walk = 0.9,
	Sprint = 1.7,
	March = 0.95,
	Waddle = 0.7,
	Drift = 0.6,
} :: { [string]: number })

function EnemyGait.pose(style: string, cycle: number, now: number, effort: number): Pose
	local a = cycle * math.pi * 2
	local s, bounce = math.sin(a), math.abs(math.cos(a))
	local breath = math.sin(now * 2.4)
	if style == "Sprint" then
		-- Penché en avant, grandes foulées, bras opposés aux jambes
		local lean = 0.38 + effort * 0.2
		return {
			lift = bounce * 0.05,
			body = { -lean, 0, s * 0.04 },
			limbs = {
				Head = { lean * 0.8, -s * 0.06, 0 },
				LegR = { lean * 0.6 + s * 0.95, 0, 0 },
				LegL = { lean * 0.6 - s * 0.95, 0, 0 },
				ArmR = { -0.1 - s * 0.8, 0, 0.12 },
				ArmL = { -0.1 + s * 0.8, 0, -0.12 },
			},
		}
	elseif style == "March" then
		-- Pas lourds : le corps bascule d'un pied sur l'autre ; appel aux armes : bras droit levé
		return {
			lift = bounce * 0.018,
			body = { -0.05, s * 0.05, s * 0.05 },
			limbs = {
				Head = { 0.03 * breath, -s * 0.06, -s * 0.03 },
				LegR = { s * 0.42, 0, 0 },
				LegL = { -s * 0.42, 0, 0 },
				ArmR = { -s * 0.2 * (1 - effort) + effort * 2.1, 0, 0 },
				ArmL = { s * 0.12, 0, 0 },
				Cape = { -0.16 - bounce * 0.08 - effort * 0.2, 0, s * 0.03 },
			},
		}
	elseif style == "Waddle" then
		-- Dandinement sous le poids de la bombe ; l'allumette tremble
		return {
			lift = bounce * 0.03,
			body = { -0.12, 0, s * 0.1 },
			limbs = {
				Head = { 0.08, s * 0.1, -s * 0.07 },
				LegR = { 0.1 + s * 0.55, 0, 0 },
				LegL = { 0.1 - s * 0.55, 0, 0 },
				ArmR = { 0.3 + breath * 0.06, 0, 0.1 },
				ArmL = { s * 0.45, 0, -0.12 },
			},
		}
	elseif style == "Drift" then
		-- Petits pas cachés par la cape ; le bâton frappe le sol, l'autre main jette le sort
		return {
			lift = bounce * 0.012,
			body = { -0.06, s * 0.03, s * 0.025 },
			limbs = {
				Head = { breath * 0.04, breath * 0.08, 0 },
				LegR = { s * 0.35, 0, 0 },
				LegL = { -s * 0.35, 0, 0 },
				ArmR = { 0.06 + s * 0.08, 0, 0 },
				ArmL = { 0.25 + breath * 0.18, 0, breath * 0.1 },
			},
		}
	end
	-- Walk : marche sautillante de l'éclaireur
	return {
		lift = bounce * 0.03,
		body = { -0.08, s * 0.04, s * 0.06 },
		limbs = {
			Head = { 0.04 + breath * 0.02, -s * 0.05, -s * 0.05 },
			LegR = { s * 0.6, 0, 0 },
			LegL = { -s * 0.6, 0, 0 },
			ArmR = { 0.12 - s * 0.4, 0, 0.06 },
			ArmL = { s * 0.5, 0, -0.06 },
		},
	}
end

return table.freeze(EnemyGait)
