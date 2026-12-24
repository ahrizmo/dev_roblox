--!nocheck
-- Recherche des réglages de la courbe des ennemis qui tiennent les objectifs de progression (TARGETS).
--   lune run tools/sim/calibrate
-- Charge les modules du jeu avec des valeurs de config remplacées (copies non gelées), sans toucher aux fichiers :
-- reporter ensuite les meilleurs réglages dans BattleConfig / CampaignConfig, puis relancer les tests Lune.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function makeLoader(overrides: { [string]: { [string]: any } })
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
		local patch = overrides[path]
		if patch then
			result = table.clone(result)
			for key, value in patch do
				result[key] = value
			end
		end
		cache[path] = result
		return result
	end
	return loadModule
end

local function makeRng(seed: number)
	local state = seed
	return function(): number
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end

local FOREST = { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }
-- Objectifs : vague de campagne atteinte (min..max) par une composition à un niveau donné
local TARGETS = {
	{ name = "1 Commun niv. 1", rarities = { "Common" }, level = 1, min = 3, max = 6 },
	{ name = "C+PC+R niv. 3", rarities = { "Rare", "Uncommon", "Common" }, level = 3, min = 10, max = 16 },
	{ name = "Forêt niv. 5", rarities = FOREST, level = 5, min = 66, max = 82 },
	{ name = "Forêt niv. 10", rarities = FOREST, level = 10, min = 116, max = 140 },
}

local BATTLE = "src/shared/Config/BattleConfig.luau"
local CAMPAIGN = "src/shared/Config/CampaignConfig.luau"

local function evaluate(battle, campaign, verbose: boolean?)
	local loadModule = makeLoader({ [BATTLE] = battle, [CAMPAIGN] = campaign })
	local BattleSim = loadModule("src/shared/Modules/BattleSim.luau")
	local score = 0
	local results = {}
	for _, target in TARGETS do
		local defenders = BattleSim.defendersFor(target.rarities, target.level)
		local reached = BattleSim.campaign(defenders, makeRng(12345), target.max + 15).maxWave
		table.insert(results, reached)
		if reached < target.min then
			score += (target.min - reached) / target.min
		elseif reached > target.max then
			score += (reached - target.max) / target.max
		end
		if verbose then
			print(string.format("  %-18s vague %3d (objectif %d..%d)", target.name, reached, target.min, target.max))
		end
	end
	return score, results
end

local best = nil
local LOW = {
	{ Common = { 6, 40, 1.0 }, Uncommon = { 9, 45, 0.95 }, Rare = { 14, 50, 0.9 } },
	{ Common = { 8, 42, 1.0 }, Uncommon = { 12, 46, 0.95 }, Rare = { 17, 50, 0.9 } },
	{ Common = { 10, 45, 1.0 }, Uncommon = { 14, 48, 0.95 }, Rare = { 19, 52, 0.9 } },
}
for lowIndex, low in LOW do
	for _, power in { 1.5, 2 } do
		for _, ramp in { 30, 40 } do
			local defenders = {
				Epic = { damage = 22, range = 55, cooldown = 0.85 },
				Legendary = { damage = 35, range = 60, cooldown = 0.8 },
				Mythic = { damage = 55, range = 65, cooldown = 0.75 },
				Secret = { damage = 90, range = 70, cooldown = 0.7 },
			}
			for rarity, v in low do
				defenders[rarity] = { damage = v[1], range = v[2], cooldown = v[3] }
			end
			local battle = {
				HP_LINEAR = 0.03,
				HP_GROWTH = 1.03,
				SPEED_GROWTH = 0.04,
				DEFENDERS = defenders,
				DEFENDER_LEVEL = {
					LEVEL_MAX = 10,
					DAMAGE_PER_LEVEL = 0.1,
					DAMAGE_PER_LEVEL_SQ = 0.07,
					COOLDOWN_PER_LEVEL = 0.03,
					RANGE_PER_LEVEL = 1,
				},
			}
			local campaign =
				{ BOSS_HP_MULT_START = 1.5, BOSS_HP_MULT = 40, BOSS_HP_RAMP = ramp, BOSS_HP_RAMP_POWER = power }
			local score, results = evaluate(battle, campaign)
			print(
				string.format(
					"petites raretés n°%d  rampe %d  puissance %.1f  -> %s  (écart %.3f)",
					lowIndex,
					ramp,
					power,
					table.concat(results, " / "),
					score
				)
			)
			if best == nil or score < best.score then
				best = { score = score, battle = battle, campaign = campaign }
			end
		end
	end
end

print("\nMeilleur réglage :")
for key, value in best.battle do
	if typeof(value) == "table" then
		print(`  BattleConfig.{key} : +{value.DAMAGE_PER_LEVEL} par niveau, +{value.DAMAGE_PER_LEVEL_SQ} × s²`)
	else
		print(`  BattleConfig.{key} = {value}`)
	end
end
for key, value in best.campaign do
	print(`  CampaignConfig.{key} = {value}`)
end
evaluate(best.battle, best.campaign, true)
