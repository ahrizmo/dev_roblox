--!strict
-- EnemyGait : démarche des ennemis à membres articulés (gobelins, Gelés, Cendreux, Garde des nuées, Échos), calculée sans API Roblox.
-- `cycle` = nombre de pas doubles déjà faits (avance avec la distance parcourue, voir STRIDE) ; `now` = secondes, pour ce
-- qui bouge aussi à l'arrêt ; `effort` = 0..1, capacité en cours (rage du coureur, appel aux armes du chef,
-- coque brisée du Coque-givre, armure du Colosse, bond de l'Éclaireur du vent, ruée de l'Archonte, brume du Premier Écho,
-- effondrement d'un ennemi qui va se relever).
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
	Shiver = 0.5,
	Skate = 2.4,
	Haul = 0.8,
	Husk = 1.1,
	Chant = 0.55,
	Colossus = 0.95,
	Kindle = 0.6,
	Blaze = 1.6,
	Ashwalk = 0.65,
	Forge = 0.95,
	Parade = 0.7,
	Tiptoe = 1.5,
	Hover = 1,
	Toll = 0.6,
	Archon = 1,
	Glitch = 0.9,
	Limp = 0.7,
	Totter = 0.55,
	Backward = 0.8,
	Tick = 0.6,
	Origin = 0.95,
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
	elseif style == "Shiver" then
		-- Tremble de froid et trottine ; le seau trop grand ballotte
		local tremble = math.sin(now * 38) * 0.022
		return {
			lift = bounce * 0.025,
			body = { -0.03, tremble, s * 0.09 + tremble },
			limbs = {
				Head = { bounce * 0.05, 0, -s * 0.09 - tremble * 1.5 },
				LegR = { s * 0.65, 0, 0 },
				LegL = { -s * 0.65, 0, 0 },
				ArmR = { 0.15 - s * 0.25, 0, 0.12 + tremble * 3 },
				ArmL = { 0.15 + s * 0.25, 0, -0.12 + tremble * 3 },
			},
		}
	elseif style == "Skate" then
		-- Longues poussées en alternance, buste plongé en avant, bras en balancier, écharpe au vent
		local lean = 0.42 + effort * 0.22
		local flutter = math.sin(now * 9)
		return {
			lift = 0.05 + bounce * 0.03,
			body = { -lean, s * 0.12, s * 0.12 },
			limbs = {
				Head = { lean * 0.85, -s * 0.1, -s * 0.1 },
				LegR = { lean * 0.75 + s * 0.55, 0, 0.1 + math.max(0, -s) * 0.22 },
				LegL = { lean * 0.75 - s * 0.55, 0, -0.1 - math.max(0, s) * 0.22 },
				ArmR = { -s * 0.75 - effort * 0.5, 0, 0.3 },
				ArmL = { s * 0.75 - effort * 0.5, 0, -0.3 },
				Scarf = { lean * 0.9 + flutter * 0.1, s * 0.12 + breath * 0.06, flutter * 0.12 },
			},
		}
	elseif style == "Haul" then
		-- Pas très lourds derrière la plaque : les bras ne bougent pas, le dos bascule
		return {
			lift = bounce * 0.014,
			body = { -0.03 - bounce * 0.025, s * 0.03, s * 0.04 },
			limbs = {
				Head = { 0.04 + breath * 0.03, -s * 0.1, 0 },
				LegR = { s * 0.38, 0, 0 },
				LegL = { -s * 0.38, 0, 0 },
				ArmR = { 0, 0, 0 },
				ArmL = { 0, 0, 0 },
			},
		}
	elseif style == "Husk" then
		-- Pris dans la glace : raide, il se dandine. Coque brisée (effort) : course penchée, grandes foulées
		local lean = effort * 0.5
		local swing = 0.22 + effort * 0.75
		return {
			lift = bounce * (0.012 + effort * 0.045),
			body = { -lean, 0, s * 0.09 * (1 - effort) },
			limbs = {
				Head = { lean * 0.8, 0, 0 },
				LegR = { lean * 0.6 + s * swing, 0, 0 },
				LegL = { lean * 0.6 - s * swing, 0, 0 },
				ArmR = { effort * (0.3 - s * 0.9), 0, 0 },
				ArmL = { effort * (0.3 + s * 0.9), 0, 0 },
			},
		}
	elseif style == "Chant" then
		-- Petits pas sous la robe (le bas glisse) ; le flocon tourne, la main libre appelle le vent
		return {
			lift = 0.012 + bounce * 0.012,
			body = { -0.04, s * 0.04, s * 0.03 },
			limbs = {
				Head = { breath * 0.05, breath * 0.1, 0 },
				ArmL = { 0.45 + breath * 0.3, 0, -0.15 + breath * 0.1 },
				Flake = { 0, 0, now * 2.2 },
			},
		}
	elseif style == "Colossus" then
		-- Pas de géant ; la tempête tourne dans son torse, l'armure (effort) croise ses bras devant elle
		return {
			lift = bounce * 0.016,
			body = { -0.05 - effort * 0.06, s * 0.05, s * 0.045 },
			limbs = {
				Head = { 0.03 * breath + effort * 0.08, -s * 0.06, -s * 0.03 },
				Storm = { 0, 0, -now * (2 + effort * 6) },
				LegR = { s * 0.38, 0, 0 },
				LegL = { -s * 0.38, 0, 0 },
				ArmR = { -s * 0.14 * (1 - effort) + effort * 0.55, effort * 0.6, effort * -0.15 },
				ArmL = { s * 0.22 * (1 - effort) + effort * 0.9, -effort * 0.7, effort * 0.2 },
			},
		}
	elseif style == "Kindle" then
		-- Trottine en se dandinant ; la flamme se couche en arrière et vacille
		local flicker = math.sin(now * 13) * 0.08 + math.sin(now * 21) * 0.05
		return {
			lift = bounce * 0.045,
			body = { -0.08, 0, s * 0.1 },
			limbs = {
				Flame = { 0.38 + flicker, 0, -s * 0.12 + flicker },
				LegR = { s * 0.8, 0, 0 },
				LegL = { -s * 0.8, 0, 0 },
				ArmR = { -s * 0.6, 0, 0.25 },
				ArmL = { s * 0.6, 0, -0.25 },
			},
		}
	elseif style == "Blaze" then
		-- Course penchée, mains qui traînent derrière ; blessé (effort), il se couche presque et ses flammes s'affolent
		local lean = 0.36 + effort * 0.24
		local flicker = math.sin(now * (14 + effort * 10)) * (0.07 + effort * 0.1)
		return {
			lift = bounce * 0.05,
			body = { -lean, 0, s * 0.05 },
			limbs = {
				Head = { lean * 0.8, -s * 0.06, flicker * 0.4 },
				Flame = { 0.25 + effort * 0.35 + flicker, 0, flicker },
				Trail = { 0.1 + flicker, s * 0.15, 0 },
				LegR = { lean * 0.6 + s * 0.95, 0, 0 },
				LegL = { lean * 0.6 - s * 0.95, 0, 0 },
				ArmR = { -0.85 - effort * 0.4 + s * 0.12, 0, 0.18 },
				ArmL = { -0.85 - effort * 0.4 - s * 0.12, 0, -0.18 },
			},
		}
	elseif style == "Ashwalk" then
		-- Traîne les pieds, tête basse ; abattu (effort), il s'affaisse en tas puis se redresse
		return {
			lift = bounce * 0.01 - effort * 0.3,
			body = { -0.1 - effort * 0.35, 0, s * 0.05 * (1 - effort) },
			limbs = {
				Head = { -0.18 + breath * 0.03 - effort * 0.7, s * 0.05, 0.06 },
				LegR = { s * 0.35 * (1 - effort) + effort * 1.7, 0, effort * 0.2 },
				LegL = { -s * 0.35 * (1 - effort) + effort * 1.7, 0, -effort * 0.2 },
				ArmR = { 0.22 - s * 0.12 + effort * 0.5, 0, effort * 0.35 },
				ArmL = { 0.12 + s * 0.12 + effort * 0.5, 0, -effort * 0.35 },
			},
		}
	elseif style == "Forge" then
		-- Pas de géant, marteau porté haut ; éteint (effort), il tombe à genoux, puis se rallume
		return {
			lift = bounce * 0.016 - effort * 0.2,
			body = { -0.05 - effort * 0.3, s * 0.05 * (1 - effort), s * 0.045 * (1 - effort) },
			limbs = {
				Head = { 0.03 * breath - effort * 0.4, -s * 0.06, -s * 0.03 },
				LegR = { s * 0.38 * (1 - effort) + effort * 1.2, 0, 0 },
				LegL = { -s * 0.38 * (1 - effort) + effort * 1.2, 0, 0 },
				ArmR = { 0.15 + bounce * 0.14 + effort * 0.35, 0, 0 },
				ArmL = { s * 0.25 * (1 - effort) + effort * 0.5, 0, -0.05 },
			},
		}
	elseif style == "Parade" then
		-- Marche au pas : genoux hauts, lance droite, rebond de nuage
		return {
			lift = bounce * 0.05,
			body = { 0.03, 0, s * 0.05 },
			limbs = {
				Head = { bounce * 0.05, 0, -s * 0.05 },
				LegR = { math.max(0, s) * 1.1 - 0.15, 0, 0 },
				LegL = { math.max(0, -s) * 1.1 - 0.15, 0, 0 },
				ArmR = { 0.08, 0, 0.04 },
				ArmL = { s * 0.7, 0, -0.08 },
			},
		}
	elseif style == "Tiptoe" then
		-- Course sur la pointe des pieds, foulard au vent ; bond (effort) : corps tendu, bras en arrière
		local lean = 0.2 + effort * 0.6
		local flutter = math.sin(now * 10)
		return {
			lift = 0.03 + bounce * 0.06 + effort * 0.45,
			body = { -lean, 0, s * 0.03 },
			limbs = {
				Head = { lean * 0.85, -s * 0.04, 0 },
				Scarf = { lean * 0.7 + flutter * 0.08, flutter * 0.1, flutter * 0.1 },
				LegR = { (lean * 0.6 + s) * (1 - effort) - effort * 0.7, 0, 0 },
				LegL = { (lean * 0.6 - s) * (1 - effort) + effort * 0.5, 0, 0 },
				ArmR = { -s * 0.75 * (1 - effort) - effort * 1.4, 0, 0.12 + effort * 0.4 },
				ArmL = { s * 0.75 * (1 - effort) - effort * 1.4, 0, -0.12 - effort * 0.4 },
			},
		}
	elseif style == "Hover" then
		-- Flotte sans toucher le sol ; chaque pièce d'armure dérive un peu de son côté
		return {
			lift = 0.05 + breath * 0.02,
			body = { -0.07, math.sin(now * 0.9) * 0.08, math.sin(now * 1.3) * 0.04 },
			limbs = {
				Head = { breath * 0.06, math.sin(now * 1.1) * 0.18, math.sin(now * 1.7) * 0.05 },
				Cape = { -0.22 - breath * 0.08, 0, math.sin(now * 1.6) * 0.06 },
				ArmR = { 0.2 + math.sin(now * 1.9) * 0.14, 0, 0.1 + breath * 0.06 },
				ArmL = { 0.2 + math.sin(now * 1.9 + 1.6) * 0.14, 0, -0.1 - breath * 0.06 },
			},
		}
	elseif style == "Toll" then
		-- Avance lentement, la robe glisse ; les cloches balancent chacune à son tour
		return {
			lift = bounce * 0.012,
			body = { -0.03, 0, s * 0.03 },
			limbs = {
				Head = { -0.08 + breath * 0.04, 0, -s * 0.03 },
				BellR = { math.sin(now * 4) * 0.3, 0, math.sin(now * 4) * 0.12 },
				BellL = { math.sin(now * 4 + 2.1) * 0.3, 0, math.sin(now * 4 + 2.1) * 0.12 },
				BellC = { math.sin(now * 4 + 4.2) * 0.34, 0, 0 },
			},
		}
	elseif style == "Archon" then
		-- Porté par son nuage ; le disque tourne lentement. Ruée (effort) : penché, éclairs pointés vers l'avant
		return {
			lift = 0.02 + breath * 0.012,
			body = { -0.04 - effort * 0.28, math.sin(now * 0.8) * 0.05, math.sin(now * 1.2) * 0.025 },
			limbs = {
				Head = { breath * 0.03 + effort * 0.2, math.sin(now * 0.7) * 0.1, 0 },
				Disc = { 0, 0, now * (0.5 + effort * 4) },
				Cloud = { effort * 0.2, math.sin(now * 0.6) * 0.12, math.sin(now * 2.1) * 0.03 },
				ArmR = { 0.1 + breath * 0.05 + effort * 0.9, 0, 0.06 },
				ArmL = { 0.1 - breath * 0.05 + effort * 0.9, 0, -0.06 },
				LowR = { math.sin(now * 1.8) * 0.1 + effort * 0.3, 0, 0.05 },
				LowL = { math.sin(now * 1.8 + 1.5) * 0.1 + effort * 0.3, 0, -0.05 },
			},
		}
	elseif style == "Glitch" then
		-- Image qui saute : la marche n'avance que par crans, avec un sursaut de temps en temps
		local q = math.sin(math.floor(cycle * 6) / 6 * math.pi * 2)
		local jump = if math.sin(now * 5.3) > 0.93 then 1 else 0
		return {
			lift = math.abs(q) * 0.02 + jump * 0.03,
			body = { -0.06, jump * 0.35, q * 0.04 - jump * 0.08 },
			limbs = {
				Head = { 0, -q * 0.12 - jump * 0.5, 0 },
				LegR = { q * 0.65, 0, 0 },
				LegL = { -q * 0.65, 0, 0 },
				ArmR = { -q * 0.55, 0, 0.05 },
				ArmL = { q * 0.55 + jump * 0.8, 0, -0.05 },
			},
		}
	elseif style == "Limp" then
		-- Boite : les deux moitiés avancent l'une après l'autre, chacune sur sa jambe
		return {
			lift = bounce * 0.03,
			body = { -0.05, s * 0.12, s * 0.07 },
			limbs = {
				HalfR = { s * 0.2, 0, -0.03 - math.max(0, s) * 0.08 },
				HalfL = { -s * 0.2, 0, 0.03 + math.max(0, -s) * 0.08 },
			},
		}
	elseif style == "Totter" then
		-- Bascule d'un pied sur l'autre, comme un meuble qu'on déplace ; scellé (effort), il ferme les bras devant lui
		return {
			lift = bounce * 0.012,
			body = { -0.02, s * 0.12, s * 0.13 },
			limbs = {
				LegR = { s * 0.35, 0, -s * 0.13 },
				LegL = { -s * 0.35, 0, -s * 0.13 },
				ArmR = { breath * 0.1 + effort * 1.5, 0, 0.12 + math.max(0, s) * 0.45 * (1 - effort) },
				ArmL = { -breath * 0.1 + effort * 1.5, 0, -0.12 - math.max(0, -s) * 0.45 * (1 - effort) },
			},
		}
	elseif style == "Backward" then
		-- Ses pas se déroulent à l'envers et il penche en arrière ; les aiguilles remontent le temps
		return {
			lift = bounce * 0.025,
			body = { 0.13, -s * 0.05, -s * 0.04 },
			limbs = {
				Head = { -0.12, s * 0.08, breath * 0.05 },
				HandLong = { 0, 0, now * 3 },
				HandShort = { 0, 0, now * 0.6 },
				Coat = { 0.12 + bounce * 0.08, 0, -s * 0.05 },
				LegR = { -s * 0.6, 0, 0 },
				LegL = { s * 0.6, 0, 0 },
				ArmR = { 0.1 + s * 0.4, 0, 0.1 },
				ArmL = { 0.1 - s * 0.4, 0, -0.1 },
			},
		}
	elseif style == "Tick" then
		-- Avance en rythme ; le balancier bat la mesure
		return {
			lift = bounce * 0.03,
			body = { -0.03, 0, s * 0.05 },
			limbs = {
				Pendulum = { 0, 0, math.sin(now * 5) * 0.55 },
				LegR = { s * 0.4, 0, 0 },
				LegL = { -s * 0.4, 0, 0 },
				LegF = { math.cos(a) * 0.4, 0, 0 },
			},
		}
	elseif style == "Origin" then
		-- Pas immenses ; disque et morceaux de mémoire tournent. Hors du temps (effort) : bras ouverts, tout s'emballe
		return {
			lift = bounce * 0.016 + effort * 0.05,
			body = { -0.05 + effort * 0.1, s * 0.05, s * 0.04 },
			limbs = {
				Head = { breath * 0.03 - effort * 0.12, -s * 0.06, -s * 0.03 },
				Disc = { 0, 0, -now * 0.6 },
				Shards = { 0, now * 0.9, breath * 0.08 },
				LegR = { s * 0.38 * (1 - effort), 0, 0 },
				LegL = { -s * 0.38 * (1 - effort), 0, 0 },
				ArmR = { -s * 0.22 * (1 - effort) + effort * 0.4, 0, 0.04 + effort * 0.9 },
				ArmL = { s * 0.22 * (1 - effort) + effort * 0.4, 0, -0.04 - effort * 0.9 },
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
