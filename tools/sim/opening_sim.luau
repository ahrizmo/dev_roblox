--!nocheck
-- Ouverture de la Campagne (vagues 1 à 15, slimes) : PV restants de la base par composition et par vague.
--   lune run tools/sim/opening_sim
-- S'appuie sur src/shared/Modules/BattleSim.luau (mêmes règles que le serveur). Graine fixe : résultats reproductibles.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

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
}

print("PV restants de la base (sur 20) après chaque vague ; -- = défaite (médiane de 9 graines)")
for _, entry in LINEUPS do
	local defenders = BattleSim.defendersFor(entry[2], entry[3])
	local cells = {}
	for wave = 1, 18 do
		local results = {}
		for seed = 1, 9 do
			local result = BattleSim.campaignWave(defenders, wave, makeRng(1000 * seed + wave))
			table.insert(results, if result.won then result.baseHp else -1)
		end
		table.sort(results)
		local median = results[5]
		table.insert(cells, if median < 0 then " --" else string.format("%3d", math.ceil(median)))
	end
	print(string.format("%-24s %s", entry[1], table.concat(cells, " ")))
end
