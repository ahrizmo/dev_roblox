--!strict
-- Pièces 3D des attaques de Spore-Sovereign (tools/blender/build_spore_attacks.py), publiées sur le compte du porteur : asset
-- 96422716354091. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Toutes texturées, sauf Veins (Neon) ; l'étoile et le cercle fin viennent d'Astral-Nexus. Retoucher une forme = republier,
-- changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "SporeFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://119386309244955",
	PIECES = table.freeze({
		Mushroom = piece("80423745546058", 1.808, 2.016, 1.849), -- champignon debout, pied vers -Y
		Jelly = piece("131067177414922", 1.72, 2, 1.72), -- champignon volant à filaments
		Cap = piece("90384102931720", 2.01, 1.04, 2.01), -- chapeau seul
		Bomb = piece("128442609206888", 2, 2, 2), -- spore géante prise dans des racines
		Pod = piece("96820423519849", 2, 2, 2), -- grappe de poches lumineuses
		Braid = piece("133399729016848", 2.091, 2.179, 2.439), -- un tour de racines tressées, axe Z (pas de 2, raccordable)
		Root = piece("72062271828982", 0.9, 2.049, 1.4), -- racine épineuse, base vers -Y
		Crackle = piece("105859273744375", 2, 0.203, 2), -- racines lumineuses au ras du sol
		Puff = piece("103318628420868", 2, 2, 2), -- nuage de spores vertes
		Haze = piece("140228289963187", 2, 2, 2), -- nuage violet
		Log = piece("108073863698182", 1, 0.9, 2), -- morceau de tronc, axe Z
		Seed = piece("127773559587971", 1.849, 1.848, 1.833), -- petite spore à tiges
		Veins = piece("104250965412449", 2.08, 2.085, 2.08, true), -- fissures lumineuses en boule
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
