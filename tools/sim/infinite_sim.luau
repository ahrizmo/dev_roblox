--!nocheck
-- Équilibrage du mode Infini : niveau atteint, survie et pièces par heure d'équipes types, des débutants aux plus fortes.
--   lune run tools/sim/infinite_sim [équipe] [n° de graine, 1 à 4]      (sans argument : tout, très long)
-- Une équipe et une graine par processus, en parallèle : les équipes fortes jouent plus d'une heure. Règles : src/shared/Modules/BattleSim.luau (mêmes que le serveur).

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

local BattleRewards = loadModule("src/shared/Modules/BattleRewards.luau")
local BattleSim = loadModule("src/shared/Modules/BattleSim.luau")

local function makeRng(seed: number)
	local state = seed
	return function(): number
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end

local FOREST = { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }
local STRONG = { "Secret", "Secret", "Secret", "Secret", "Secret", "Secret", "Mythic", "Mythic" }
-- { nom, raretés, niveau, rang de zone, mutation }
local TEAMS = {
	{ "debut", { "Uncommon", "Common", "Common" }, 2, 1 },
	{ "foret5", FOREST, 5, 1 },
	{ "rang3", FOREST, 5, 3 },
	{ "rang6", FOREST, 5, 6 },
	{ "rang6max", FOREST, 10, 6 },
	-- L'équipe qui gagne tout juste la vague 120 (tests/run.luau, FINAL_TEAM)
	{ "final5", { "Secret", "Secret", "Secret", "Secret", "Mythic", "Legendary", "Epic", "Rare" }, 5, 6 },
	{ "op", STRONG, 10, 6 },
	{ "opmax", STRONG, 10, 6, "Prismatic" }, -- avec les deux monstres exclusifs (150 % et 125 %)
}
local SEEDS = { 678, 91, 4242, 77001 }
local LIMIT = 10800 -- secondes : au-delà, l'équipe est jugée invincible

local args = require("@lune/process").args
local only = args[1]
if args[2] then
	SEEDS = { SEEDS[tonumber(args[2])] }
end
for _, team in TEAMS do
	if only == nil or only == team[1] then
		local defenders = BattleSim.defendersFor(team[2], team[3], team[5], nil, team[4])
		if team[1] == "opmax" then
			for slot, power in { [7] = 1.5, [8] = 1.25 } do
				defenders[slot] = table.clone(defenders[1])
				defenders[slot].damage *= power
				defenders[slot].area = 8
			end
		end
		local times, coins, total, start, level = {}, 0, 0, 0, 0
		for _, seed in SEEDS do
			local result = BattleSim.infinite(defenders, makeRng(seed), LIMIT, nil, function(spec, at, rank)
				local reward = if spec.boss
					then BattleRewards.infiniteBoss(rank, at, spec.family, false)
					else BattleRewards.infiniteKill(spec.kind, at, false, spec.champion)
				coins += reward.coins
			end)
			table.insert(times, string.format("%.1f", result.time / 60))
			total += result.time
			start = result.start
			level += result.level / #SEEDS
		end
		print(
			string.format(
				"%-9s départ niv. %3d -> %5.1f | survie (min) %s | %.0f pièces/h",
				team[1],
				start,
				level,
				table.concat(times, " / "),
				coins / (total + 30 * #SEEDS) * 3600
			)
		)
	end
end
