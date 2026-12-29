--!strict
-- Pièces 3D des attaques de Glacier-Wyrm (tools/blender/build_glacier_attacks.py), publiées sur le compte du porteur : asset
-- 132021096815411. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Toutes texturées, sauf Cells et Bolt (Neon) ; l'étoile et le cercle fin viennent d'Astral-Nexus. Retoucher une forme = republier,
-- changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "GlacierFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://138235275207833",
	PIECES = table.freeze({
		Shard = piece("128468251361975", 0.84, 0.84, 2), -- lance de glace, pointe vers -Z
		Glacier = piece("135321447253076", 2, 2.109, 2), -- pointes sorties du sol, pied vers -Y
		Vortex = piece("72587839958801", 2, 2, 2.122), -- tornade couchée, évasée vers -Z
		Braid = piece("82507338997532", 2.204, 2.135, 2.447), -- ronces d'obsidienne et d'aurore, axe Z (pas de 2)
		Dial = piece("109959641086067", 2, 2, 0.24), -- cadran de pointes, plan XY
		Whirl = piece("102351047365623", 2, 2, 0.24), -- moulinet de lames, plan XY
		Cells = piece("118699387631705", 2.06, 1.021, 2.06, true), -- alvéoles d'un demi-dôme (centre à mi-hauteur)
		Crescent = piece("132118824687051", 2, 2, 0.28), -- croissant, plan XY, tranchant vers +X
		Crown = piece("110324857675653", 2.006, 0.6, 2), -- couronne d'obsidienne, plan XZ
		Cube = piece("82143984286118", 2.12, 2.12, 2.12),
		Orb = piece("103793849302009", 1.933, 2, 2),
		Flake = piece("136726646013185", 2, 2, 0.28), -- flocon, plan XY
		Burst = piece("104932389536436", 2, 2, 2), -- éclat de cristaux
		Bolt = piece("91739125526171", 0.724, 0.403, 2.006, true), -- éclair, axe Z
		Gust = piece("97938008722987", 2, 0.351, 2), -- anneau de vent, plan XZ
		Mist = piece("127212105344259", 2, 2, 2),
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
