--!nocheck
-- Époques de la Campagne (une famille d'ennemis par zone, vagues 1 à 120) : PV restants de la base par composition et par vague.
--   lune run tools/sim/opening_sim [première vague] [dernière vague]   (1 à 20 par défaut)
-- Une équipe battue STOP_AFTER vagues de suite n'est plus simulée (« .. »). Lancer une zone par processus, en parallèle.
-- S'appuie sur src/shared/Modules/BattleSim.luau (mêmes règles que le serveur). Graine fixe : résultats reproductibles.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local FIRST, LAST = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 20

local cache = {}
local function loadModule(path: string)
	if cache[path] then
		return cache[path]
	end
	local folder = path:match("^(.*)/[^/]+$")
	local function child(dir: string)
		return setmetatable({ __path = `{dir}.luau` }, {
			__index = function(_, name)
				if name == "Parent" then
					return child(dir:match("^(.*)/[^/]+$"))
				end
				return child(`{dir}/{name}`)
			end,
		})
	end
	local env = setmetatable({
		script = { Parent = child(folder) },
		require = function(target)
			return loadModule(target.__path)
		end,
	}, { __index = _G })
	local result = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	cache[path] = result
	return result
end

local BattleSim = loadModule("src/shared/Modules/BattleSim.luau")

local function makeRng(seed: number)
	local state = seed
	return function(): number
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end

-- Équipes qu'un joueur a typiquement pendant ces vagues
local LINEUPS = {
	{ "1 Commun niv. 1", { "Common" }, 1 },
	{ "1 Commun niv. 3", { "Common" }, 3 },
	{ "C + PC niv. 2", { "Uncommon", "Common" }, 2 },
	{ "C + PC + R niv. 1", { "Rare", "Uncommon", "Common" }, 1 },
	{ "C + PC + R niv. 3", { "Rare", "Uncommon", "Common" }, 3 },
	{ "C + PC + R + E niv. 3", { "Epic", "Rare", "Uncommon", "Common" }, 3 },
	{ "C à L niv. 3", { "Legendary", "Epic", "Rare", "Uncommon", "Common" }, 3 },
	{ "C à L niv. 5", { "Legendary", "Epic", "Rare", "Uncommon", "Common" }, 5 },
	{ "Forêt complète niv. 3", { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }, 3 },
	{ "Forêt complète niv. 5", { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }, 5 },
}

-- Vagues 41 et plus : équipes du rang de la zone et du précédent (4e valeur, Modules/ZonePower)
if FIRST > 40 then
	local FIVE = { "Legendary", "Epic", "Rare", "Uncommon", "Common" }
	local ALL = { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }
	local rank = math.min(6, (FIRST - 1) // 20 + 1)
	local before = rank - 1
	LINEUPS = {
		{ `Rang {before}, C à L niv. 5`, FIVE, 5, before },
		{ `Rang {before}, complète niv. 3`, ALL, 3, before },
		{ `Rang {before}, complète niv. 5`, ALL, 5, before },
		{ `Rang {before}, complète niv. 8`, ALL, 8, before },
		{ `Rang {rank}, C à L niv. 1`, FIVE, 1, rank },
		{ `Rang {rank}, C à L niv. 3`, FIVE, 3, rank },
		{ `Rang {rank}, C à L niv. 5`, FIVE, 5, rank },
		{ `Rang {rank}, complète niv. 5`, ALL, 5, rank },
	}
end
local STOP_AFTER = 3

print("PV restants de la base (sur 20) après chaque vague ; -- = défaite (médiane de 9 graines)")
for _, entry in LINEUPS do
	local defenders = BattleSim.defendersFor(entry[2], entry[3], nil, nil, entry[4])
	local cells = {}
	local losses = 0
	for wave = FIRST, LAST do
		if losses >= STOP_AFTER then
			table.insert(cells, " ..")
			continue
		end
		local results = {}
		for seed = 1, 9 do
			local result = BattleSim.campaignWave(defenders, wave, makeRng(1000 * seed + wave))
			table.insert(results, if result.won then result.baseHp else -1)
		end
		table.sort(results)
		local median = results[5]
		losses = if median < 0 then losses + 1 else 0
		table.insert(cells, if median < 0 then " --" else string.format("%3d", math.ceil(median)))
	end
	print(string.format("%-24s %s", entry[1], table.concat(cells, " ")))
end
