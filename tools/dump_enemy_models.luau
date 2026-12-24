--!nocheck
-- Exporte les modèles voxel d'ennemis en JSON pour l'aperçu Blender (tools/blender/preview_enemy_models.py).
--   lune run tools/dump_enemy_models <sortie.json>
-- Chaque modèle : pièces au repos et une pose de marche (Modules/EnemyGait).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local cache = {}
local function loadModule(path: string)
	if cache[path] then
		return cache[path]
	end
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
		script = { Parent = child(path:match("^(.*)/[^/]+$")) },
		require = function(target)
			return loadModule(target.__path)
		end,
	}, { __index = _G })
	cache[path] = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	return cache[path]
end

local config = loadModule("src/shared/Config/EnemyModelConfig.luau")
local gait = loadModule("src/shared/Modules/EnemyGait.luau")
local out = {}
for id, model in config.MODELS do
	out[id] = {
		parts = model.parts,
		pivots = model.pivots,
		pose = if gait.STRIDE[model.style] then gait.pose(model.style, 0.2, 0.4, 0) else nil,
	}
	print(id, `{#model.parts} pièces`)
end
fs.writeFile(process.args[1], serde.encode("json", out))
