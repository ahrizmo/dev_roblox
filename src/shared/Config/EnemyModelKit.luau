--!strict
-- EnemyModelKit : boîte à outils des modèles voxel d'ennemis (types + assemblage), utilisée par EnemyModelConfig (slimes)
-- et GoblinModelConfig (gobelins). Repère : sol à Y = 0, avant = -Z, droite du personnage = +X.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

export type ModelPart = {
	size: { number },
	offset: { number }, -- centre de la pièce
	color: string, -- hexadécimal
	neon: boolean?,
	alpha: number?, -- transparence (gelée)
	rot: { number }?, -- degrés (X, Y, Z)
	limb: string?, -- membre articulé (clé de EnemyModel.pivots) ; nil = corps
	shield: boolean?, -- pièce du bouclier : disparaît quand il casse (capacité Block)
}

export type EnemyModel = {
	parts: { ModelPart },
	style: string, -- animation du client : slimes "Hop", "Glide", "Stomp" ; gobelins : Modules/EnemyGait
	splash: string, -- couleur des éclats (mort, apparition d'un mini-slime)
	pivots: { [string]: { number } }?, -- articulation de chaque membre
}

export type Options = { neon: boolean?, alpha: number?, rot: { number }?, shield: boolean? }

export type Kit = {
	add: (size: { number }, offset: { number }, color: string, options: Options?) -> (),
	pair: (size: { number }, offset: { number }, color: string, options: Options?) -> (),
	step: (
		w: number,
		d: number,
		y0: number,
		y1: number,
		z: number,
		color: string,
		alpha: number?,
		cut: number?
	) -> (),
	spike: (
		offset: { number },
		rx: number,
		rz: number,
		width: number,
		length: number,
		color: string,
		tip: string?
	) -> (),
	limb: (name: string?, pivot: { number }?) -> (),
	limbs: (name: string, pivot: { number }) -> (),
	finish: (id: string, style: string, splash: string) -> (),
}

local EnemyModelKit = {}

-- Nouvel assembleur : les modèles terminés (finish) sont rangés dans `models`
function EnemyModelKit.new(models: { [string]: EnemyModel }): Kit
	local kit = {} :: any
	local parts: { ModelPart } = {}
	local pivots: { [string]: { number } } = {}
	local current: string? = nil -- membre en cours
	local sided = false -- vrai : `current` + "R" (X > 0) ou "L"

	function kit.add(size: { number }, offset: { number }, color: string, options: Options?)
		local o: Options = options or {}
		local limb = current
		if limb and sided then
			limb ..= if offset[1] >= 0 then "R" else "L"
		end
		table.insert(parts, {
			size = size,
			offset = offset,
			color = color,
			neon = o.neon,
			alpha = o.alpha,
			rot = o.rot,
			limb = limb,
			shield = o.shield,
		})
	end

	-- Pièce et son miroir gauche / droite
	function kit.pair(size: { number }, offset: { number }, color: string, options: Options?)
		kit.add(size, offset, color, options)
		local mirrored: Options = table.clone(options or {} :: Options)
		local rot = mirrored.rot
		if rot then
			mirrored.rot = { rot[1], -rot[2], -rot[3] }
		end
		kit.add(size, { -offset[1], offset[2], offset[3] }, color, mirrored)
	end

	-- Étage aux coins coupés (deux boîtes croisées), de y0 à y1. z = décalage vers l'arrière.
	function kit.step(
		w: number,
		d: number,
		y0: number,
		y1: number,
		z: number,
		color: string,
		alpha: number?,
		cut: number?
	)
		local c = cut or 0.07
		local h, y = y1 - y0, (y0 + y1) / 2
		kit.add({ w, h, d - 2 * c }, { 0, y, z }, color, { alpha = alpha })
		kit.add({ w - 2 * c, h - 0.012, d }, { 0, y, z }, color, { alpha = alpha })
	end

	-- Pointe : base large + bout fin, à partir de `offset` (base), orientée par rx puis rz (degrés, comme CFrame.Angles)
	function kit.spike(
		offset: { number },
		rx: number,
		rz: number,
		width: number,
		length: number,
		color: string,
		tip: string?
	)
		local ax, az = math.rad(rx), math.rad(rz)
		local ux, uy, uz = -math.sin(az), math.cos(ax) * math.cos(az), math.sin(ax) * math.cos(az)
		local function at(t: number): { number }
			return { offset[1] + ux * t, offset[2] + uy * t, offset[3] + uz * t }
		end
		kit.add({ width, length * 0.55, width }, at(length * 0.25), color, { rot = { rx, 0, rz } })
		kit.add({ width * 0.55, length * 0.5, width * 0.55 }, at(length * 0.75), tip or color, { rot = { rx, 0, rz } })
	end

	-- Les pièces suivantes appartiennent au membre `name`, articulé en `pivot` (nil = retour au corps)
	function kit.limb(name: string?, pivot: { number }?)
		current, sided = name, false
		if name and pivot then
			pivots[name] = pivot
		end
	end

	-- Paire de membres `nameR` / `nameL` : chaque pièce va du côté de son X
	function kit.limbs(name: string, pivot: { number })
		current, sided = name, true
		pivots[`{name}R`] = pivot
		pivots[`{name}L`] = { -pivot[1], pivot[2], pivot[3] }
	end

	function kit.finish(id: string, style: string, splash: string)
		for _, part in parts do
			table.freeze(part)
		end
		models[id] = table.freeze({
			parts = table.freeze(parts),
			style = style,
			splash = splash,
			pivots = if next(pivots) then table.freeze(pivots) else nil,
		}) :: any
		parts, pivots, current, sided = {}, {}, nil, false
	end

	return kit
end

return table.freeze(EnemyModelKit)
