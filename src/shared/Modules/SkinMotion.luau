--!strict
-- Mouvements des skins de grappin (pur, sans API Roblox : testé par Lune). SkinRig en fait des CFrame.
-- Repère : celui de la poignée. X = droite, Y = haut, Z = arrière (le tir part vers -Z). Une rotation est un vecteur
-- (axe × angle, en radians) autour du pivot de la partie ; +X lève l'avant. Parties : groupes de tools/blender/skins.
-- La partie « Head » et ses enfants forment la tête : elle quitte l'objet et vole au bout de la corde.

export type State = {
	t: number, -- temps (secondes)
	open: number, -- 0..1 : tête en vol
	pull: number, -- 0..1 : monstre accroché
	kick: number, -- 1 au lancer, puis 0 en KICK_TIME secondes
	spin: number, -- angle accumulé (moulinet, manivelle, yo-yo), voir spinRate
}

export type Pose = { rx: number, ry: number, rz: number, x: number, y: number, z: number, roll: number }

export type Group = { name: string, parent: string? }

local SkinMotion = {}

SkinMotion.KICK_TIME = 0.6
SkinMotion.ARM_TIME = 0.45 -- durée du geste du bras
SkinMotion.HEAD = "Head"
SkinMotion.REST = table.freeze({ t = 0, open = 0, pull = 0, kick = 0, spin = 0 }) :: State

local sin, cos, abs, rad = math.sin, math.cos, math.abs, math.rad

local function list(...: string | Group): { Group }
	local groups: { Group } = {}
	for _, item in { ... } do
		table.insert(groups, if typeof(item) == "string" then { name = item } else item :: Group)
	end
	return groups
end

local function on(parent: string, name: string): Group
	return { name = name, parent = parent }
end

-- Parents toujours avant leurs enfants
local GROUPS: { [string]: { Group } } = {
	FishingRod = list("Handle", "Reel", "Charm", "Rod1", on("Rod1", "Rod2"), on("Rod2", "Rod3"), on("Rod3", "Head")),
	Plunger = list("Handle", "Drops", "Head", on("Head", "EyeL"), on("Head", "EyeR")),
	Umbrella = list("Handle", "Rib1", "Rib2", "Rib3", "Rib4", "Rib5", "Rib6", "Rib7", "Rib8", "Head"),
	Magnet = list("Handle", "Gear", "Head", on("Head", "Arc1"), on("Head", "Arc2")),
	SpringGlove = list("Handle", "Crank", "Coil1", "Coil2", "Coil3", "Coil4", "Coil5", "Coil6", "Head"),
	Kraken = list("Handle", "Head"),
	Dragonet = list("Handle", "WingL", "WingR", "Head", on("Head", "Jaw")),
	CosmicYoyo = list("Handle", "Orbit", "Head"),
}
for i = 1, 4 do
	table.insert(GROUPS.SpringGlove, on("Head", `Finger{i}`))
end
for i = 1, 6 do
	table.insert(GROUPS.Kraken, on("Head", `Arm{i}`))
	table.insert(GROUPS.Kraken, on(`Arm{i}`, `Tip{i}`))
end
SkinMotion.GROUPS = GROUPS

local inHead: { [string]: { [string]: boolean } } = {}
for id, groups in GROUPS do
	local set: { [string]: boolean } = { [SkinMotion.HEAD] = true }
	for _, group in groups do
		if group.parent and set[group.parent] then
			set[group.name] = true
		end
	end
	inHead[id] = set
end

-- Vrai si cette partie s'envole avec la tête.
function SkinMotion.isInHead(skinId: string, group: string): boolean
	local set = inHead[skinId]
	return set ~= nil and set[group] == true
end

-- Vitesse de `spin` (radians / s) : vite au lancer, à l'envers quand on tire.
function SkinMotion.spinRate(open: number, pull: number): number
	return 26 * open - 11 * pull
end

local function pose(rx: number?, ry: number?, rz: number?, x: number?, y: number?, z: number?, roll: number?): Pose
	return { rx = rx or 0, ry = ry or 0, rz = rz or 0, x = x or 0, y = y or 0, z = z or 0, roll = roll or 0 }
end

-- Penche une partie depuis l'avant vers l'azimut `a` (degrés : 0 = droite, 90 = haut).
local function lean(a: number, angle: number, roll: number?): Pose
	return pose(sin(rad(a)) * angle, -cos(rad(a)) * angle, 0, 0, 0, 0, roll)
end

-- Numéro à la fin d'un nom de partie (« Arm3 » -> 3)
local function indexOf(name: string): number
	return tonumber(name:match("%d+$")) or 0
end

type Mover = (group: string, s: State) -> Pose?

local MOVERS: { [string]: Mover } = {
	FishingRod = function(group, s)
		local t = s.t
		if group == "Reel" then
			return pose(s.spin)
		elseif group == "Charm" then
			return pose(0.16 * sin(2.1 * t) + 0.8 * s.kick, 0, 0.2 * sin(1.7 * t))
		elseif group == "Head" then
			-- Au repos le bouchon pend au bout du fil ; en vol il file droit
			local rest = 1 - math.max(s.open, s.pull)
			return pose(-rad(112) * rest + 0.1 * rest * sin(2.4 * t), 0, 0.14 * rest * sin(1.9 * t))
		elseif group == "Handle" then
			return nil
		end
		-- Trois brins : coup de fouet au lancer, plie fort quand le monstre tire
		local whip = 0.3 * s.kick * sin(s.kick * 13)
		return pose(0.012 * sin(1.6 * t) + whip - s.pull * (0.14 + 0.04 * sin(9 * t)))
	end,
	Plunger = function(group, s)
		local t = s.t
		if group == "Drops" then
			return pose(0, 0, 0, 0, 0.05 * sin(2.6 * t), 0, 1.1 * t)
		elseif group == "Head" then
			local wobble = 0.03 + 0.12 * s.pull
			return pose(wobble * sin(2.3 * t + 9 * s.pull * t), 0, 0, 0, 0, 0, 0.06 * sin(1.4 * t))
		elseif group == "EyeL" or group == "EyeR" then
			-- Regards qui se croisent, et qui s'affolent une fois collé
			local side = if group == "EyeL" then 1 else -1
			local look = 0.16 * sin(1.3 * t) + 0.12 * side * sin(0.7 * t)
			return pose(0.1 * sin(1.9 * t), 0, look + s.pull * 0.3 * sin(17 * t + side))
		end
		return nil
	end,
	Umbrella = function(group, s)
		if group:sub(1, 3) ~= "Rib" then
			return nil
		end
		local i = indexOf(group)
		local opened = math.max(s.open, s.pull)
		local flutter = 0.05 * opened * sin(12 * s.t + i * 1.7) + 0.25 * s.kick * sin(s.kick * 16)
		-- Fermé au repos ; ouvert, la toile tourne quand on tire
		return lean((i - 1) * 45, rad(52) * (1 - opened) + flutter * opened, 0.35 * s.spin * opened)
	end,
	Magnet = function(group, s)
		local t = s.t
		if group == "Gear" then
			return pose(0.6 * t + s.spin)
		elseif group == "Head" then
			local shake = 0.02 * math.max(s.pull, s.kick)
			return pose(0.02 * sin(1.8 * t), 0, 0, shake * sin(47 * t), shake * sin(39 * t))
		elseif group == "Arc1" or group == "Arc2" then
			-- Éclairs : une nouvelle position 16 fois par seconde
			local step = math.floor(t * 16) + (if group == "Arc1" then 0 else 7)
			return pose(rad((step * 137) % 360), 0, 0, 0, 0, 0.12 * sin(step * 2.4))
		end
		return nil
	end,
	SpringGlove = function(group, s)
		local t = s.t
		-- Ressort : respire au repos, rebondit après le départ de la main
		local stretch = 0.05 + 0.05 * sin(2.4 * t) + 0.45 * s.kick * abs(cos(s.kick * 12)) + 0.05 * s.pull * sin(11 * t)
		if group == "Crank" then
			return pose(0.5 * sin(1.2 * t) + s.spin)
		elseif group == "Head" then
			return pose(0.04 * sin(2 * t), 0, 0, 0, 0, -stretch * (1 - s.open), 0.08 * sin(1.5 * t))
		elseif group:sub(1, 4) == "Coil" then
			return pose(0, 0, 0, 0, 0, -stretch * indexOf(group) / 6)
		elseif group == "Finger4" then
			return pose(-0.5 * s.pull, 0.08 * sin(1.6 * t) - 0.55 * s.pull + 0.3 * s.open)
		elseif group:sub(1, 6) == "Finger" then
			local i = indexOf(group)
			local idle = (1 - s.pull) * (1 - s.open) * 0.14 * sin(2.6 * t - i * 0.8)
			-- Grande ouverte en vol, refermée sur le monstre
			return pose(idle + 0.22 * s.open - (1.15 + 0.12 * sin(8 * t + i)) * s.pull, -0.16 * (i - 2) * s.open)
		end
		return nil
	end,
	Kraken = function(group, s)
		local t = s.t
		if group == "Head" then
			return pose(
				0.05 * sin(1.7 * t),
				0.07 * sin(1.1 * t),
				0,
				0,
				0,
				0,
				0.09 * sin(1.3 * t) + 0.12 * s.pull * sin(7 * t)
			)
		end
		local i = indexOf(group)
		local a = 90 + 60 * (i - 0.5)
		local wave = 1.9 * t - i * 1.05
		if group:sub(1, 3) == "Arm" then
			return lean(a, 0.12 * sin(wave) + 0.4 * s.open - 0.42 * s.pull + 0.07 * s.pull * sin(9 * t + i))
		elseif group:sub(1, 3) == "Tip" then
			return lean(a, 0.24 * sin(wave - 0.9) + 0.35 * s.open - 0.85 * s.pull)
		end
		return nil
	end,
	Dragonet = function(group, s)
		local t = s.t
		if group == "WingL" or group == "WingR" then
			local side = if group == "WingL" then -1 else 1
			local effort = math.max(s.kick, s.pull)
			local flap = 0.16 * sin(3 * t) + 0.5 * effort * sin(18 * t)
			return pose(0, 0, side * (0.1 + flap))
		elseif group == "Head" then
			local calm = 1 - s.open
			return pose(0.08 * sin(1.5 * t) * calm, 0.2 * sin(0.8 * t) * calm, 0, 0, 0, 0, 0.35 * s.pull * sin(9 * t))
		elseif group == "Jaw" then
			-- Halète au repos, gueule grande ouverte en vol, mâchonne sa prise
			local pant = 0.06 * sin(5 * t)
			return pose(pant - 0.55 * s.open * (1 - s.pull) + s.pull * (0.22 - 0.3 * abs(sin(7 * t))))
		end
		return nil
	end,
	CosmicYoyo = function(group, s)
		if group == "Orbit" then
			-- Autour de l'axe de l'anneau (incliné) ; vecteur unitaire × angle
			local angle = (0.9 * s.t + 0.25 * s.spin) % (2 * math.pi)
			local length = math.sqrt(0.45 ^ 2 + 1 + 0.25 ^ 2)
			return pose(0.45 / length * angle, angle / length, -0.25 / length * angle, 0, 0.03 * sin(1.6 * s.t))
		elseif group == "Head" then
			return pose(1.4 * s.t + 1.6 * s.spin)
		end
		return nil
	end,
}

-- Pose d'une partie par rapport à son parent (nil : immobile).
function SkinMotion.pose(skinId: string, group: string, state: State): Pose?
	local mover = MOVERS[skinId]
	return if mover then mover(group, state) else nil
end

export type Arm = { shoulder: number, side: number, elbow: number }

-- Geste du bras droit `since` secondes après le lancer (radians, ajoutés à l'animation en cours). nil : terminé.
-- La corde part dès le clic : le geste commence donc bras armé et se détend.
function SkinMotion.arm(gesture: string, since: number): Arm?
	local p = since / SkinMotion.ARM_TIME
	if p < 0 or p >= 1 then
		return nil
	end
	local ease = (1 - p) * (1 - p)
	local bump = sin(math.pi * p)
	if gesture == "Cast" then
		return { shoulder = 1.5 * ease - 0.45 * bump * (1 - p), side = 0, elbow = 0.8 * ease }
	elseif gesture == "Raise" then
		return { shoulder = 0.75 * bump, side = 0, elbow = 0.3 * ease }
	elseif gesture == "Recoil" then
		return { shoulder = 0.7 * ease * cos(9 * p), side = 0, elbow = 0.5 * ease }
	elseif gesture == "Fling" then
		return { shoulder = 0.5 * ease - 0.3 * bump * (1 - p), side = 0.8 * ease, elbow = 0.7 * ease }
	end
	-- Thrust : coup droit, le bras se déplie
	return { shoulder = 0.2 * ease, side = 0, elbow = 1.25 * ease - 0.15 * bump * (1 - p) }
end

return table.freeze(SkinMotion)
