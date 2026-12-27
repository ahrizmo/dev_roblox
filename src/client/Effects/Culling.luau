--!strict
-- Culling : évite de calculer et de déplacer ce que le joueur ne peut pas voir (décor animé, monstres, parcours).
-- - Culling.nearby : liste des éléments proches de la caméra, refaite de temps en temps au lieu d'être triée à chaque image.
-- - Culling.view / isInView : un objet est-il dans le champ de la caméra ?

local Workspace = game:GetService("Workspace")

local Culling = {}

local REFRESH_INTERVAL = 0.4 -- s
local REFRESH_MOVE = 40 -- studs : la caméra s'est téléportée, la liste est refaite tout de suite

export type View = { position: Vector3, look: Vector3, slope: number }

-- Renvoie une fonction à appeler une fois par image : elle donne les éléments à moins de `radius` studs de la caméra.
-- À l'image où la liste est refaite, elle donne TOUS les éléments : ceux qui sont loin restent ainsi à jour, lentement.
function Culling.nearby<T>(
	all: { [Instance]: T },
	positionOf: (item: T) -> Vector3,
	radius: number
): () -> { [Instance]: T }
	local near: { [Instance]: T } = {}
	local refreshedAt = -math.huge
	local refreshedFrom = Vector3.zero
	return function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return all
		end
		local eye, now = camera.CFrame.Position, os.clock()
		if now - refreshedAt < REFRESH_INTERVAL and (eye - refreshedFrom).Magnitude < REFRESH_MOVE then
			return near
		end
		refreshedAt, refreshedFrom = now, eye
		near = {}
		for instance, item in all do
			if (positionOf(item) - eye).Magnitude <= radius then
				near[instance] = item
			end
		end
		return all
	end
end

-- Champ de la caméra à cet instant : un cône qui contient tout l'écran, coins compris.
function Culling.view(camera: Camera): View
	local size = camera.ViewportSize
	local aspect = size.X / math.max(1, size.Y)
	return {
		position = camera.CFrame.Position,
		look = camera.CFrame.LookVector,
		slope = math.tan(math.rad(camera.FieldOfView) / 2) * math.sqrt(1 + aspect * aspect),
	}
end

-- `radius` : rayon de l'objet, marge comprise (prévoir large : son ombre peut être visible sans lui).
function Culling.isInView(view: View, position: Vector3, radius: number): boolean
	local offset = position - view.position
	local depth = offset:Dot(view.look)
	if depth < -radius then
		return false
	end
	local aside = (offset - view.look * depth).Magnitude
	-- Distance au bord du cône, mesurée perpendiculairement à ce bord
	return aside - math.max(0, depth) * view.slope <= radius * math.sqrt(1 + view.slope * view.slope)
end

return Culling
