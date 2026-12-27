--!strict
-- Pièces 3D des attaques du Chrono-Kraken (tools/blender/build_kraken_attacks.py), publiées sur le compte du porteur : asset
-- 134694264598714. Rayon de 1 stud, centrées ; anneaux dans le plan XY, chiffres lus depuis -Z. size = taille d'origine.
-- Les cristaux, l'orbe et les lueurs sont les formes d'Astral-Nexus : même palette, donc teintées ici par cette texture.
-- glow : pièce lumineuse sans texture (Neon), teintée par Effects/KrakenAttackFx. Retoucher une forme = republier, changer l'id.

local NexusFxData = require(script.Parent.NexusFxData)

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): NexusFxData.Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

local PIECES: { [string]: NexusFxData.Piece } = {
	Gear = piece("117754207586951", 2, 2, 0.26), -- rouage à cœur de cristal
	Toothed = piece("122586512040819", 2, 2, 0.14), -- grand anneau fin cranté
	Broken = piece("75333061709408", 2, 2, 0.14), -- un quart d'anneau cranté, centré sur l'anneau entier
	Dial = piece("72961777962316", 2, 2, 0.1), -- cadran ajouré à douze chiffres
	Hand = piece("134486603673357", 0.26, 2, 0.14), -- aiguille vers +Y, axe au centre
	Ribbon = piece("121926356611902", 2.042, 2.042, 2.34), -- un tour de ruban denté (pas de 2, raccordable)
	Energy = piece("74554645048853", 1.42, 1.42, 2.26, true), -- un tour de filet lumineux
	Segment = piece("89276051104123", 1, 1.21, 1.08), -- anneau de tentacule, dos vers +Y
	Tip = piece("87283786496184", 1.12, 0.97, 2), -- dard, pointe vers +Z
	Pendulum = piece("78196946252485", 1.5, 2.3, 0.5), -- masse du balancier
	NumI = piece("79759083011281", 0.516, 2.06, 0.4),
	NumIII = piece("112792423737340", 1.716, 2.06, 0.4),
	NumV = piece("121896608504527", 1.38, 2.06, 0.4),
	NumVII = piece("74709366754232", 2.568, 2.06, 0.4),
	NumX = piece("120144101490802", 1.38, 2.06, 0.4),
	NumXII = piece("74632398593947", 2.568, 2.06, 0.4),
}
for _, name in { "Shard", "Cluster", "Burst", "Dome", "Cracks", "DomeCracks", "Star", "Halo" } do
	PIECES[name] = NexusFxData.PIECES[name]
end

return table.freeze({
	FOLDER = "KrakenFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://99256464453056",
	PIECES = table.freeze(PIECES),
})
