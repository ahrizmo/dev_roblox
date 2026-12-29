--!strict
-- Pièces 3D des attaques d'Aegis-Core (tools/blender/build_aegis_attacks.py), publiées sur le compte du porteur : asset
-- 77856283433552. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Retoucher une forme = republier, changer l'id. L'étoile et le cercle fin viennent d'Astral-Nexus.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "AegisFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://138283470106542",
	PIECES = table.freeze({
		Cube = piece("116031018472526", 2, 2, 2), -- cube de combat à noyau
		Plate = piece("119322755414071", 0.84, 0.49, 2), -- plaque de blindage, nez vers -Z, dehors = +Y
		Missile = piece("137087951977858", 0.8, 0.8, 2), -- ogive vers -Z
		Disc = piece("115159709399898", 2, 0.4, 2), -- disque d'énergie à plat
		Launcher = piece("90204325778593", 2.06, 0.48, 2.06), -- lanceur annulaire à plat
		Barrel = piece("105848845665266", 1.1, 1.1, 2.02), -- canon, bouche vers -Z
		Hex = piece("133565711629845", 2, 0.2, 2), -- alvéole de bouclier, dehors = +Y
		Net = piece("73029569194804", 2.06, 2.06, 2.06, true), -- sphère alvéolée
		DomeNet = piece("111601540686170", 2.06, 0.975, 2.06, true), -- dôme alvéolé, centre du maillage à mi-hauteur
		Reticle = piece("100269829402835", 2, 0.04, 2, true), -- mire au sol
		Marks = piece("120081788433777", 2, 0.05, 2, true), -- repères orange de la mire
		Chunk = piece("79487977156679", 1.8, 1.2, 1.8), -- morceau de blindage
		Core = piece("101161500319511", 2, 2, 2), -- réacteur fendu
		Fire = piece("96283795478112", 2, 2, 2, true), -- boule de feu en blocs
		Sweep = piece("79781395374410", 2, 0.14, 2, true), -- croissant d'énergie à plat, dos vers -Z
		Bolt = piece("122665083667127", 0.48, 0.48, 2, true), -- éclair, axe Z
		Crater = piece("136921466975811", 2, 0.26, 2), -- couronne de roche brûlée
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
