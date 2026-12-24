--!strict
-- MonsterGait : démarches propres à certains monstres (MonsterDef.anim.gait), jouées seulement quand ils avancent.
-- Module PUR (aucune API Roblox), utilisé par MonsterVisualsController et testé par tests/run.luau.
-- `phase` avance avec la distance parcourue (rad, un tour = un pas double) : les pattes ne patinent pas, et la démarche
-- accélère toute seule en fuite. `weight` = 0 (arrêté) .. 1 (en marche) : à 0, rien ne bouge.
-- Déplacements en part de la hauteur du monstre, angles en radians. Avant = -Z : X < 0 penche le corps vers l'avant,
-- X > 0 envoie vers l'avant un membre qui pend.

export type Offset = { x: number, y: number, z: number, pitch: number, yaw: number, roll: number }

local MonsterGait = {}

-- Distance d'un pas double, en part de la hauteur du monstre
MonsterGait.STRIDE = table.freeze({
	Crawl = 0.9, -- chenille : se ramasse puis se détend
	Stalk = 0.95, -- lézard : pattes en diagonale, corps qui roule
	March = 1.1, -- colosse sans jambes : avance à coups de poing
	Skitter = 0.65, -- insecte : petits pas rapides, faux en garde
	Slither = 1.2, -- serpent : ondule de gauche à droite
	Glide = 1.1, -- spectre : penché en avant, bras et orbes à la traîne
} :: { [string]: number })

local TAU = 2 * math.pi
local MAX_CADENCE = 4 -- pas doubles par seconde : au-delà, l'œil ne voit plus qu'un tremblement

-- Diagonales : avant gauche avec arrière droite
local LEG_PHASE: { [string]: number } = { legFL = 0, legBR = 0, legFR = math.pi, legBL = math.pi }
local LEG_SWING: { [string]: number } = { Stalk = 0.55, Skitter = 0.6 }

local function offset(x: number, y: number, z: number, pitch: number, yaw: number, roll: number, w: number): Offset
	return { x = x * w, y = y * w, z = z * w, pitch = pitch * w, yaw = yaw * w, roll = roll * w }
end

-- Avance de la phase (rad) pour `dt` secondes à `pace` studs / s.
function MonsterGait.advance(gait: string, pace: number, height: number, dt: number): number
	local stride = MonsterGait.STRIDE[gait]
	if stride == nil or height <= 0 then
		return 0
	end
	return math.min(MAX_CADENCE, pace / (stride * height)) * TAU * dt
end

-- Mouvement du corps entier.
function MonsterGait.body(gait: string, phase: number, weight: number): Offset
	local s, c = math.sin(phase), math.cos(phase)
	if gait == "Crawl" then
		return offset(0, 0.05 + 0.07 * (1 - c), -0.1 * s, 0.16 * s, 0, 0, weight)
	elseif gait == "Stalk" then
		return offset(
			0,
			0.025 * math.abs(s),
			0.03 * math.sin(2 * phase),
			0.03 * math.sin(2 * phase),
			0.09 * s,
			0.07 * s,
			weight
		)
	elseif gait == "March" then
		return offset(0.03 * s, 0.05 + 0.06 * math.abs(c), 0, -0.2, 0.16 * s, 0.09 * s, weight)
	elseif gait == "Skitter" then
		return offset(0, 0.03 + 0.025 * math.abs(s), 0, -0.05 + 0.03 * math.sin(2 * phase), 0.06 * s, 0.05 * s, weight)
	elseif gait == "Slither" then
		return offset(0.07 * s, 0.09 + 0.04 * math.sin(2 * phase), 0, -0.16, 0.2 * c, 0.12 * s, weight)
	elseif gait == "Glide" then
		return offset(0.03 * s, 0.11 + 0.04 * math.sin(2 * phase), 0, -0.22, 0.05 * c, 0.08 * s, weight)
	end
	return offset(0, 0, 0, 0, 0, 0, 0)
end

-- Mouvement d'un rôle autour de son articulation (s'ajoute à celui du corps), nil = ce rôle garde son animation.
function MonsterGait.role(gait: string, role: string, phase: number, weight: number): Offset?
	local swing = LEG_SWING[gait]
	local legPhase = LEG_PHASE[role]
	if swing and legPhase then
		local p = phase + legPhase
		-- la patte se lève en revenant vers l'avant, et reste posée quand elle pousse
		return offset(0, 0.05 * math.max(0, math.cos(p)), 0, swing * math.sin(p), 0, 0, weight)
	end
	local side = if string.sub(role, -1) == "L" then -1 else 1
	local s, c = math.sin(phase), math.cos(phase)
	if role == "head" then
		if gait == "Stalk" or gait == "Skitter" then
			return offset(0, 0, 0, 0.08 * math.sin(2 * phase + 0.6), -0.1 * s, 0, weight) -- regarde droit devant
		elseif gait == "March" or gait == "Glide" then
			return offset(0, 0, 0, 0.14, -0.1 * s, 0, weight)
		elseif gait == "Slither" then
			return offset(0, 0, 0, 0.1, -0.16 * c, 0, weight)
		end
	elseif role == "hoverL" or role == "hoverR" then
		if gait == "March" then
			-- un poing part devant et retombe pendant que l'autre pousse vers l'arrière
			return offset(0, 0.12 * math.max(0, side * c), -0.24 * side * s, 0.35 * side * s, 0, 0, weight)
		elseif gait == "Glide" then
			return offset(0.03 * side, 0.05 * math.sin(phase + side), 0.1 + 0.05 * side * s, 0, 0, 0, weight)
		end
	elseif (role == "scytheL" or role == "scytheR") and gait == "Skitter" then
		return offset(0, 0, 0, 0.22 * side * s, 0, 0, weight)
	elseif (role == "armL" or role == "armR") and gait == "Glide" then
		return offset(0, 0, 0, -0.4 + 0.14 * side * s, 0, 0, weight)
	elseif (role == "wingFoldL" or role == "wingFoldR") and gait == "Slither" then
		return offset(0, 0, 0, 0, 0, side * (0.25 + 0.35 * math.sin(2 * phase)), weight) -- un battement par ondulation
	end
	return nil
end

-- Lacet et tangage ajoutés au segment `index` d'une queue de `count` segments (onde qui court vers le bout).
function MonsterGait.tail(gait: string, index: number, count: number, phase: number, weight: number): (number, number)
	local wave = math.sin(phase - (index + 1) * 0.9) * weight
	local share = 1 / math.max(1, count)
	if gait == "Crawl" then
		return 0, 1.1 * share * wave
	elseif gait == "Slither" then
		return 1.2 * share * wave, 0
	elseif gait == "Stalk" then
		return 0.5 * share * wave, 0
	elseif gait == "Skitter" then
		return 0.1 * wave, 0.05 * wave
	end
	return 0, 0
end

return table.freeze(MonsterGait)
