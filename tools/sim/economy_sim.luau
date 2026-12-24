--!nocheck
-- Équilibrage de l'économie : partie complète simulée (tools/sim/EconomyModel) avec les vraies configs.
--   lune run tools/sim/economy_sim [heures] [casual | average | expert]      (14 h, les trois par défaut)
-- Montre l'heure d'arrivée dans chaque zone, les sources et les dépenses de pièces, et les revenus de l'Infini.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local EconomyModel = require("./EconomyModel")

-- Les types de l'API Roblox ne servent ici qu'à charger les configs (positions, couleurs, touches)
local anything
anything = setmetatable({}, {
	__index = function()
		return anything
	end,
	__call = function()
		return anything
	end,
})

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
		Vector2 = anything,
		Vector3 = anything,
		Color3 = anything,
		Enum = anything,
	}, { __index = _G })
	local result = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	cache[path] = result
	return result
end

local model = EconomyModel(loadModule, fs.readFile)
local hours = tonumber(process.args[1]) or 14
local only = process.args[2]

print("Capture, joueur moyen (chance de réussite / durée), grappin de la zone")
for _, setup in { { "Starter", 1 }, { "Vine", 1 }, { "Vine", 5 }, { "Vine", 10 } } do
	local line = string.format("  %-8s niv. %-2d", setup[1], setup[2])
	for _, rarity in model.RARITIES do
		local odds = model.captureOdds(rarity, setup[1], setup[2], "EnchantedForest", "average")
		line ..= string.format(" | %s %3.0f%% %2.0fs", rarity:sub(1, 4), odds.chance * 100, odds.time)
	end
	print(line)
end

local function sorted(bag)
	local list, total = {}, 0
	for key, value in bag do
		table.insert(list, { key, value })
		total += value
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local parts = {}
	for _, entry in list do
		table.insert(parts, string.format("%s %.0f (%.0f %%)", entry[1], entry[2], entry[2] / total * 100))
	end
	return string.format("%.0f = ", total) .. table.concat(parts, ", ")
end

for _, playerId in if only then { only } else { "casual", "average", "expert" } do
	print(`\n===== Joueur {playerId}, {hours} h =====`)
	local run = model.play({ player = playerId, hours = hours, seed = 11 })
	for i, zone in run.zones do
		local next = run.zones[i + 1]
		local duration = (if next then next.at else hours * 3600) - zone.at
		local total = 0
		for _, value in run.zoneSources[i] or {} do
			total += value
		end
		print(
			string.format(
				"  %-17s arrivée %5.2f h, vague %2d, base %d | %4.2f h sur place, %7.0f pièces/h",
				zone.id,
				zone.at / 3600,
				zone.wave,
				zone.base,
				duration / 3600,
				total / duration * 3600
			)
		)
		print("      " .. sorted(run.zoneSources[i] or {}))
		if zone.team then
			print(
				string.format(
					"      Infini avec l'équipe d'arrivée : %.0f pièces/h",
					(model.infiniteIncome(zone.team))
				)
			)
		end
	end
	print("  Quêtes : fin de chaque chapitre")
	for _, chapter in model.GuideConfig.CHAPTERS do
		local at = run.guideTimes[chapter.first + chapter.count - 1]
		print(
			string.format("    %-24s %s", chapter.title, if at then string.format("%5.2f h", at / 3600) else "pas fini")
		)
	end
	local stuck = model.GuideConfig.STEPS[run.state.guide + 1]
	print(`    Objectif en cours à la fin : {if stuck then stuck.id else "aucun"}`)
	print("  Sources  : " .. sorted(run.sources))
	print("  Dépenses : " .. sorted(run.sinks))
	for hour = 0, hours - 1 do
		local e = run.hours[hour]
		if e and (playerId == "average" or hour % 4 == 0) then
			print(
				string.format(
					"    %2d h : zone %d, vague %2d, base %d, grappin niv. %d, %4d captures, %7.0f pièces, %5.0f / capture, %4d fragments",
					hour,
					e.zone,
					e.best,
					e.base,
					e.grapple,
					e.captures,
					e.coins,
					e.income,
					e.fragments
				)
			)
		end
	end
	local perHour, result = model.infiniteIncome(run.state.lineup)
	print(string.format("  Infini, équipe finale : %.0f pièces/h (partie de %.0f min)", perHour, result.time / 60))
end
