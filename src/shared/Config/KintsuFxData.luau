--!strict
-- Pièces 3D des attaques de Kintsu-Revenant (tools/blender/build_kintsu_attacks.py), publiées sur le compte du porteur : asset
-- 102051339131019. Centrées, rayon de 1 stud environ ; size = taille d'origine (relevée dans Studio).
-- Toutes texturées, sauf Seams et Flame (Neon) ; l'étoile et le cercle fin viennent d'Astral-Nexus. Retoucher une forme = republier,
-- changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "KintsuFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://90335409422053",
	PIECES = table.freeze({
		Brush = piece("114223698603475", 0.68, 0.68, 2.003), -- pinceau géant, pointe vers -Z
		Ink = piece("115124307453969", 2.027, 2.14, 2.642), -- coulée d'encre, axe Z (pas de 2, raccordable)
		Swirl = piece("121616098697570", 2, 2, 0.484), -- tourbillon d'encre, plan XY
		Talisman = piece("128021369155569", 0.9, 2.02, 0.35), -- talisman debout, plan XY
		Lantern = piece("135515366481013", 1.2, 2, 1.2),
		Plate = piece("77150825250899", 2, 2.029, 2), -- un douzième de sphère de porcelaine, dehors = +Y, arête vers +X
		Chip = piece("136789901288572", 2, 0.48, 2), -- tesson à tranche dorée
		Seams = piece("98773144473325", 2.1, 2.1, 2.1, true), -- fêlures lumineuses en boule
		Seal = piece("121873769689638", 2, 0.12, 2.001), -- sceau peint au sol
		Runes = piece("115855172044340", 2, 0.22, 2), -- bandeau de signes d'or
		Tail = piece("100300904116871", 0.925, 2.105, 1.5), -- queue d'encre, pied vers -Y, pointe vers -Z
		Flame = piece("74817850890398", 1.242, 2.082, 1.33, true), -- feu follet, pied vers -Y
		Splat = piece("101274307877312", 2, 2, 2), -- éclaboussure d'encre
		Smoke = piece("122689519649384", 2, 2, 2), -- nuage d'encre
		Leaf = piece("114416175212043", 1.84, 0.12, 2), -- feuille d'érable
		Ash = piece("79230502852469", 1.6, 0.43, 2), -- papier brûlé
		Star = NexusFxData.PIECES.Star,
		Halo = NexusFxData.PIECES.Halo,
	} :: { [string]: NexusFxData.Piece }),
})
