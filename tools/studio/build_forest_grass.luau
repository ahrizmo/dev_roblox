--!strict
-- Forêt enchantée : herbe animée sur le sol des 4 lieux (demande du porteur du projet le 22/12/2026).
-- Le sol marchable reste celui des pièces `Top` : une couche de Smooth Terrain est glissée DANS la dalle, sa surface
-- 0,08 à 0,2 stud sous l'herbe des pièces. Seuls les brins (Terrain.Decoration) dépassent : hauteurs, collisions, apparition des
-- monstres et dalles des chemins ne changent pas.
-- Pas de brins sur les chemins, la place runique, la mare, l'Arbre-mère (butte, salle secrète), l'entrée, le portail.
-- Outil de construction, PAS mappé par Rojo. Dans Studio (Edit) via le MCP : coller ce fichier, puis appeler build().
-- À lancer après build_forest.luau (dont clearTerrain() efface l'herbe précédente) et build_forest_decor.luau.

local Workspace = game:GetService("Workspace")

local ForestGrass = {}

local RES = 4
local CHUNK = 64
local ISLE_IDS = { "Clearing", "Ruins", "DarkWood", "MotherTree" }
local DISPLAY_OFFSET = 2 -- le terrain s'affiche exactement 2 studs au-dessus de l'occupation écrite (mesuré)
-- Surface du terrain sous le dessus des pièces. Terrain.GrassLength est global et non modifiable en jeu : on enfonce donc
-- l'herbe dans la dalle pour qu'elle paraisse courte (les petits monstres, 4 studs, restent visibles).
local SINK = 1.4
local EDGE = 7 -- marge avant le bord d'une île
local REACH = 220 -- demi-côté exploré autour du centre d'une île
local BARE_DECOR = {
	"Path",
	"MotherTree",
	"ArenaSeal",
	"RunePlaza",
	"FireflyPond",
	"FairyRing",
	"HunterCamp",
	"WitchRing",
	"MushroomHut",
	"HollowLog",
}

function ForestGrass.build(): { [string]: number }
	local world = (Workspace :: any).Map.Worlds.EnchantedForest
	local terrain = Workspace.Terrain
	local result: { [string]: number } = {}
	for _, id in ISLE_IDS do
		local isle = world.Island[`Isle_{id}`]
		local center = isle:GetAttribute("CenterWorld") :: Vector3

		local ground = RaycastParams.new()
		ground.FilterType = Enum.RaycastFilterType.Include
		ground.FilterDescendantsInstances = { isle.Top }

		local bareParts: { Instance } =
			{ world.Island.Stairs, world.Island.Bridges, world.EntryPad, world.ReturnPortalSpot, world.Parkour }
		for _, name in BARE_DECOR do
			local decor = isle.Decor:FindFirstChild(name)
			if decor then
				table.insert(bareParts, decor)
			end
		end
		-- L'eau et les motifs au sol sont en CanQuery = false, donc invisibles pour GetPartBoundsInBox : rétablis le temps du relevé
		local hidden: { BasePart } = {}
		for _, root in bareParts do
			for _, part in root:GetDescendants() do
				if part:IsA("BasePart") and not part.CanQuery then
					part.CanQuery = true
					table.insert(hidden, part)
				end
			end
		end
		local bare = OverlapParams.new()
		bare.FilterType = Enum.RaycastFilterType.Include
		bare.FilterDescendantsInstances = bareParts

		local function onIsle(x: number, z: number): boolean
			return Workspace:Raycast(Vector3.new(x, center.Y + 0.5, z), Vector3.yAxis * -1, ground) ~= nil
		end
		local function wantsGrass(x: number, z: number): boolean
			for dx = -EDGE, EDGE, EDGE do
				for dz = -EDGE, EDGE, EDGE do
					if not onIsle(x + dx, z + dz) then
						return false
					end
				end
			end
			-- Du dessous de la couche de terrain jusqu'aux premiers studs au-dessus du sol
			local box = CFrame.new(x, center.Y - 4.5, z)
			return #Workspace:GetPartBoundsInBox(box, Vector3.new(3, 11, 3), bare) == 0
		end

		local top = center.Y - DISPLAY_OFFSET - SINK
		local surface = math.floor(top / RES) * RES -- bas du voxel de surface
		local fill = (top - surface) / RES
		-- Voxel de surface presque vide : l'herbe y est apparue clairsemée aux essais. On s'arrête alors au voxel plein du
		-- dessous. Sinon le voxel du dessous n'est rempli qu'à moitié, pour ne pas dépasser sous la roche de l'île.
		local below = 0.5
		if fill < 0.1 then
			fill, below = 0, 1
		end
		local lowX = math.floor((center.X - REACH) / CHUNK) * CHUNK
		local lowZ = math.floor((center.Z - REACH) / CHUNK) * CHUNK
		local size = CHUNK / RES
		local cells = 0
		for cx = lowX, center.X + REACH, CHUNK do
			for cz = lowZ, center.Z + REACH, CHUNK do
				local region =
					Region3.new(Vector3.new(cx, surface - RES, cz), Vector3.new(cx + CHUNK, surface + RES, cz + CHUNK))
				local materials, occupancy = terrain:ReadVoxels(region, RES)
				local changed = false
				for ix = 1, size do
					for iz = 1, size do
						if wantsGrass(cx + (ix - 0.5) * RES, cz + (iz - 0.5) * RES) then
							materials[ix][1][iz], occupancy[ix][1][iz] = Enum.Material.Grass, below
							materials[ix][2][iz] = if fill > 0 then Enum.Material.Grass else Enum.Material.Air
							occupancy[ix][2][iz] = fill
							cells += 1
							changed = true
						end
					end
				end
				if changed then
					terrain:WriteVoxels(region, RES, materials, occupancy)
				end
				task.wait()
			end
		end
		for _, part in hidden do
			part.CanQuery = false
		end
		result[id] = cells
	end
	return result
end

return ForestGrass
