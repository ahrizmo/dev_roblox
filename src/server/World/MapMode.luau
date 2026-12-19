--!strict
-- MapMode : bascule entre l'ancienne map construite par le code (camp des chasseurs, île de la forêt, zones)
-- et la nouvelle map construite à la main dans Studio (chantier « Map », voir CLAUDE.md).
-- La nouvelle map est active dès que la place contient un dossier Workspace.Map au démarrage du serveur :
-- l'ancien camp et les anciennes zones ne sont alors plus construits (ils occupent les mêmes emplacements).
-- Les monstres et les zones reviendront avec les mondes (étape 5 du chantier), à leurs nouvelles coordonnées.

local Workspace = game:GetService("Workspace")

local LobbyConfig = require(game:GetService("ReplicatedStorage").Shared.Config.LobbyConfig)

local MAP_FOLDER = "Map"

local newMap: boolean? = nil

local MapMode = {}

-- Vrai si la place contient la nouvelle map. Lu une seule fois : la décision vaut pour toute la vie du serveur.
function MapMode.isNewMap(): boolean
	if newMap == nil then
		newMap = Workspace:FindFirstChild(MAP_FOLDER) ~= nil
	end
	return newMap == true
end

-- Dossier de la nouvelle map, ou nil.
function MapMode.getMapFolder(): Instance?
	return if MapMode.isNewMap() then Workspace:FindFirstChild(MAP_FOLDER) else nil
end

-- Zone sûre (grappin rangé, tirs refusés) : le camp de l'ancienne map, ou tout le hub de la nouvelle.
function MapMode.isInSafeZone(position: Vector3): boolean
	if MapMode.isNewMap() then
		return LobbyConfig.isInsideHub(position)
	end
	return LobbyConfig.isInside(position)
end

return MapMode
