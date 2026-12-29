--!strict
-- Pièces 3D des attaques de Sylvan-Sovereign (tools/blender/build_sylvan_attacks.py), publiées sur le compte du porteur : asset
-- 105374113422637. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Toutes texturées, sauf Sigil et Wisp (Neon) ; l'étoile et le cercle fin viennent d'Astral-Nexus. Retoucher une forme =
-- republier, changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "SylvanFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://85993430137789",
	PIECES = table.freeze({
		Braid = piece("85300035057432", 2.003, 2.044, 2.647), -- tresse de racines, axe Z (pas de 2, raccordable)
		Blossom = piece("112958329287203", 2, 2, 0.44), -- fleur, plan XY, cœur vers +Z
		Petal = piece("78509910161509", 1, 0.44, 2), -- pétale, axe Z
		Leaf = piece("102714824470249", 0.84, 0.25, 2), -- feuille, axe Z
		Lantern = piece("110142769465022", 1.418, 2.17, 1.461), -- lanterne vide (sa flamme est ajoutée en jeu)
		Wreath = piece("107599633000754", 2, 2, 0.48), -- couronne de fleurs, plan XY
		Crescent = piece("134195118738815", 2, 2.025, 0.376), -- croissant de pétales, plan XY
		Roots = piece("93075321428915", 1.8, 2.109, 1.8), -- gerbe de racines, pied vers -Y
		Tree = piece("78829424123395", 1.76, 2.226, 1.872), -- arbre sacré, pied vers -Y
		Dome = piece("126626186367901", 2, 1.001, 2), -- demi-sphère de lumière, centrée à mi-hauteur
		Vines = piece("77519663297908", 2.131, 1.132, 2.165), -- lianes fleuries posées sur le dôme
		Burst = piece("114465769702422", 2, 2, 2), -- boule de cerisier et de branches
		Moss = piece("129632971002188", 2, 2, 2), -- touffe de mousse et de fleurs
		Log = piece("110821695445670", 0.934, 0.88, 2), -- bûche brisée, axe Z
		Sigil = piece("108101918118172", 2, 0.1, 2, true), -- cercle de fées au sol
		Wisp = piece("119137428518203", 1.3, 2, 1.351, true), -- flamme menthe, pied vers -Y
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
