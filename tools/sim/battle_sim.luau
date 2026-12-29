--!nocheck
-- Équilibrage du champ de bataille : vague maximale en Campagne et survie en Infini pour des compositions types.
--   lune run tools/sim/battle_sim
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

-- Compositions types (socle 1 = le plus proche de la base ; les plus forts y sont posés)
local LINEUPS = {
	{ "1 Commun", { "Common" } },
	{ "Commun + Peu commun + Rare", { "Rare", "Uncommon", "Common" } },
	{ "Forêt sans Mythique ni Secret (5)", { "Legendary", "Epic", "Rare", "Uncommon", "Common" } },
	{ "Forêt complète (7)", { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" } },
	{
		"8 socles, meilleure collection",
		{ "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Uncommon", "Common" },
	},
}

local args = { ... }
local only = args[1]

print(
	"Composition                              | Campagne : vague max (cause) | Infini : survie, éliminations, boss, niveau"
)
print(string.rep("-", 120))
for _, entry in LINEUPS do
	local name, rarities = entry[1], entry[2]
	if only == nil or name:find(only, 1, true) then
		local defenders = BattleSim.defendersFor(rarities)
		local campaign = BattleSim.campaign(defenders, makeRng(12345), 300)
		local infinite = BattleSim.infinite(defenders, makeRng(678), 10800)
		print(
			string.format(
				"%-40s | %4d (%s)%s | %5.0f s, %4d, %2d, %5.1f",
				name,
				campaign.maxWave,
				campaign.failedBy,
				string.rep(" ", math.max(0, 15 - #campaign.failedBy)),
				infinite.time,
				infinite.kills,
				infinite.bosses,
				infinite.level
			)
		)
	end
end
