--!strict
-- WorldAreas : lit dans la nouvelle map (Workspace.Map.Worlds.<dossier>.Island) les îles d'un monde où vivent
-- les monstres. Les positions ne sont jamais recopiées dans la config : si une île est déplacée dans Studio,
-- le gameplay suit. Chaque île est un modèle `Isle_<Id>` qui porte les attributs `CenterWorld` (centre, y = dessus
-- du sol), `Radius`, `Label` et `Tier`, et contient un modèle `Top` (le sol où l'on marche).
--
-- Le dessus d'une île n'est pas un disque parfait (contour arrondi bruité) : le rayon utilisable est mesuré au
-- démarrage par des rayons lancés vers le bas tout autour du centre, puis réduit d'une marge. Les monstres restent
-- dans ce disque : ils ne vont jamais sur les ponts ni dans le vide.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local SpawnShape = require(Shared.Modules.SpawnShape)
local ZoneConfig = require(Shared.Config.ZoneConfig)

export type WorldArea = {
	id: string, -- ex. "Clearing" (modèle Isle_Clearing)
	label: string, -- nom affiché (attribut Label)
	tier: string, -- Beginner, Intermediate, Advanced, Landmark (attribut Tier)
	center: Vector3, -- centre de l'île, y = dessus du sol
	radius: number, -- disque où les monstres apparaissent et se déplacent (marge déjà retirée)
	extensions: { SpawnShape.Rect }, -- rectangles ajoutés au disque (coordonnées relatives au centre)
	def: ZoneConfig.WorldAreaDef,
}

local ANGLE_STEPS = 72 -- tous les 5°
local RADIUS_STEP = 1
local EDGE_MARGIN = 4 -- distance minimale au bord mesuré
local GROUND_TOLERANCE = 0.6 -- un impact plus haut ou plus bas que TopY n'est pas le sol de l'île
local COVER_HEIGHT = 40 -- un décor plus haut (feuillage) ne « bouche » pas un trou du sol
local MAX_GAP = 2 -- studs sans sol tolérés d'affilée : un rayon pile sur la jointure de deux bandes passe au travers

local WorldAreas = {}

local cache: { [string]: { WorldArea } } = {}

-- Distance au bord la plus courte, mesurée sur ANGLE_STEPS directions (le sol doit être continu depuis le centre).
-- `cover` = le modèle Island du monde : un trou dans le sol recouvert par son décor (ex. le sous-sol creusé sous la
-- butte de l'Arbre-mère) n'est pas le bord de l'île, la mesure continue au-delà.
local function measureRadius(top: Instance, cover: Instance, center: Vector3, maxRadius: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { top }
	local coverParams = RaycastParams.new()
	coverParams.FilterType = Enum.RaycastFilterType.Include
	coverParams.FilterDescendantsInstances = { cover }
	coverParams.RespectCanCollide = true
	local shortest = math.huge
	for step = 0, ANGLE_STEPS - 1 do
		local angle = step / ANGLE_STEPS * 2 * math.pi
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local reached = 0
		local missed = 0
		for distance = 0, maxRadius, RADIUS_STEP do
			local origin = Vector3.new(center.X, center.Y + 20, center.Z) + direction * distance
			local hit = Workspace:Raycast(origin, Vector3.new(0, -40, 0), params)
			if hit == nil or math.abs(hit.Position.Y - center.Y) > GROUND_TOLERANCE then
				local roof = Workspace:Raycast(
					Vector3.new(origin.X, center.Y + COVER_HEIGHT, origin.Z),
					Vector3.new(0, -COVER_HEIGHT, 0),
					coverParams
				)
				if roof == nil or roof.Position.Y < center.Y + GROUND_TOLERANCE then
					missed += RADIUS_STEP
					if missed > MAX_GAP then
						break
					end
					continue
				end
			end
			missed = 0
			reached = distance
		end
		shortest = math.min(shortest, reached)
	end
	return shortest
end

-- Rectangles de la config, tournés selon l'orientation du monde (attribut `Frame` du modèle Island).
local function readExtensions(island: Instance, def: ZoneConfig.WorldAreaDef): { SpawnShape.Rect }
	local rects: { SpawnShape.Rect } = {}
	if def.extensions == nil then
		return rects
	end
	local frame = island:GetAttribute("Frame")
	if typeof(frame) ~= "CFrame" then
		warn(`[WorldAreas] {def.id} : attribut Frame absent, extensions ignorées`)
		return rects
	end
	local right, ahead = frame.RightVector, frame.LookVector
	for _, extension in def.extensions do
		local offset = right * extension.x + ahead * extension.z
		table.insert(rects, {
			x = offset.X,
			z = offset.Z,
			ux = right.X,
			uz = right.Z,
			halfWidth = extension.width / 2,
			halfDepth = extension.depth / 2,
		})
	end
	return rects
end

local function findIsland(zone: ZoneConfig.ZoneDef): Instance?
	local world = zone.world
	local map = Workspace:FindFirstChild("Map")
	local worlds = map and map:FindFirstChild("Worlds")
	local folder = if world and worlds then worlds:FindFirstChild(world.folder) else nil
	return folder and folder:FindFirstChild("Island")
end

-- Îles de la zone, dans l'ordre de la config. Une île absente ou mal formée est signalée et ignorée.
-- Lu une seule fois (les rayons coûtent quelques milliers de raycasts).
function WorldAreas.get(zone: ZoneConfig.ZoneDef): { WorldArea }
	local cached = cache[zone.id]
	if cached then
		return cached
	end
	local result: { WorldArea } = {}
	local world = zone.world
	local island = findIsland(zone)
	if world == nil or island == nil then
		cache[zone.id] = result
		return result
	end
	for _, def in world.areas do
		local isle = island:FindFirstChild("Isle_" .. def.id)
		local top = isle and isle:FindFirstChild("Top")
		local center = isle and isle:GetAttribute("CenterWorld")
		local maxRadius = isle and isle:GetAttribute("Radius")
		if isle == nil or top == nil or typeof(center) ~= "Vector3" or typeof(maxRadius) ~= "number" then
			warn(`[WorldAreas] {zone.id} : île Isle_{def.id} introuvable ou incomplète (Top, CenterWorld, Radius)`)
			continue
		end
		local measured = measureRadius(top, island, center, maxRadius + 10)
		local label = isle:GetAttribute("Label")
		local tier = isle:GetAttribute("Tier")
		table.insert(result, {
			id = def.id,
			label = if typeof(label) == "string" then label else def.id,
			tier = if typeof(tier) == "string" then tier else "",
			center = center,
			radius = math.max(4, measured - EDGE_MARGIN),
			extensions = readExtensions(island, def),
			def = def,
		})
		task.wait() -- laisse respirer le serveur entre deux îles
	end
	cache[zone.id] = result
	return result
end

-- Modèle Island du monde de cette zone (pour relever les obstacles du décor), ou nil.
function WorldAreas.getIslandFolder(zone: ZoneConfig.ZoneDef): Instance?
	return findIsland(zone)
end

-- Île d'une zone par son identifiant, ou nil.
function WorldAreas.find(zone: ZoneConfig.ZoneDef, areaId: string): WorldArea?
	for _, area in WorldAreas.get(zone) do
		if area.id == areaId then
			return area
		end
	end
	return nil
end

return WorldAreas
