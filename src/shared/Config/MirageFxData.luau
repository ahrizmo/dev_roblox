--!strict
-- Pièces 3D des attaques de Mirage-Seraph (tools/blender/build_mirage_attacks.py), publiées sur le compte du porteur : asset
-- 99528031342204. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Toutes texturées, sauf Web et Sigil (Neon) ; l'étoile et le cercle fin viennent d'Astral-Nexus. Retoucher une forme = republier,
-- changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "MirageFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://138022774951857",
	PIECES = table.freeze({
		Shard = piece("114528837518417", 0.68, 0.6, 2), -- prisme irisé, axe Z
		Bit = piece("118687562841898", 0.9, 2, 0.8), -- petit éclat turquoise, axe Y
		Sand = piece("111171425524653", 2, 2, 0.385), -- croissant de sable, plan XY
		Ring = piece("87598142815537", 2, 2, 0.2), -- auréole à pointes, plan XY
		Gate = piece("132964546105624", 2, 2, 0.2), -- grande roue sertie, plan XY
		Braid = piece("125299513896642", 1.94, 1.94, 2.685), -- tresse, axe Z (pas de 2, raccordable)
		Dome = piece("119777871578144", 2, 1.001, 2), -- demi-sphère de verre, centrée à mi-hauteur
		Web = piece("108025859296750", 2.08, 1.056, 2.08, true), -- joints lumineux du dôme
		Bloom = piece("117260451413696", 2, 2, 2), -- fleur de cristal
		Spire = piece("132365403358937", 1.8, 2.053, 1.8), -- gerbe de cristaux, pied vers -Y
		Blade = piece("113036002182942", 0.2, 1.1, 2.031), -- lame, pointe vers -Z
		Feather = piece("105475751602920", 0.56, 0.12, 2), -- plume, pointe vers -Z
		Cube = piece("85205798122129", 1.99, 1.991, 1.99), -- bloc de pierre fendu
		Dust = piece("83443127317852", 2, 2, 2), -- bouffée de sable
		Sigil = piece("137046311032500", 2, 0.1, 2, true), -- cadran de lumière au sol
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
