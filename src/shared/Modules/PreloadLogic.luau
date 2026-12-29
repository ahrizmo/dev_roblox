--!strict
-- PreloadLogic : règles de l'écran de chargement, sans API Roblox (testées par tests/run.luau).

local PreloadLogic = {}

local ASSET_PREFIX = "rbxassetid://"
local TAIL_WAIT = 5 -- secondes sans progrès avant de renoncer aux tout derniers assets

-- Tous les ids d'assets écrits dans une config, à toute profondeur, chacun une seule fois (`seen` : ids déjà pris).
function PreloadLogic.collectIds(config: any, seen: { [string]: boolean }): { string }
	local ids: { string } = {}
	local function visit(value: any)
		if type(value) == "string" then
			if string.sub(value, 1, #ASSET_PREFIX) == ASSET_PREFIX and #value > #ASSET_PREFIX and not seen[value] then
				seen[value] = true
				table.insert(ids, value)
			end
		elseif type(value) == "table" then
			for _, child in value do
				visit(child)
			end
		end
	end
	visit(config)
	return ids
end

-- Pourcentage affiché : 100 seulement quand tout est vraiment fini
function PreloadLogic.percent(done: number, total: number): number
	if total <= 0 or done >= total then
		return 100
	end
	return math.min(99, math.floor(done / total * 100))
end

-- Vrai quand l'écran n'a plus à attendre : tout est fini, ou il ne reste que des téléchargements déjà lancés (pas plus que
-- `workers`) et aucun n'a abouti depuis `idle` secondes.
function PreloadLogic.isSettled(done: number, total: number, workers: number, idle: number): boolean
	return done >= total or (total - done <= workers and idle >= TAIL_WAIT)
end

return table.freeze(PreloadLogic)
