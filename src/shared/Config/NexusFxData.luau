--!strict
-- Pièces 3D des attaques d'Astral-Nexus (tools/blender/build_nexus_attacks.py), publiées sur le compte du porteur : asset
-- 129605839359179. Rayon de 1 stud, centrées ; anneaux dans le plan XY. size = taille d'origine (relevée dans Studio).
-- glow : pièce lumineuse sans texture (Neon), teintée par Effects/NexusAttackFx. Retoucher une forme = republier, changer l'id.

export type Piece = { meshId: string, size: Vector3, glow: boolean }

local function piece(id: string, x: number, y: number, z: number, glow: boolean?): Piece
	return { meshId = `rbxassetid://{id}`, size = Vector3.new(x, y, z), glow = glow == true }
end

return table.freeze({
	FOLDER = "NexusFxPieces", -- modèles publiés par le serveur dans ReplicatedStorage (World/NexusFxBuilder)
	TEXTURE = "rbxassetid://118510092915901",
	PIECES = table.freeze({
		Shard = piece("98890338856910", 0.677, 0.617, 2), -- cristal, pointe vers -Z
		Cluster = piece("139381413718031", 2.025, 1.255, 2.008), -- couronne de cristaux qui sort du sol
		Burst = piece("82961448540678", 2, 2, 2), -- explosion de cristaux
		Ring = piece("107720144241597", 2, 2, 0.26), -- anneau d'or à blocs
		Segments = piece("75654533738054", 2, 2, 0.2), -- anneau rouge en morceaux
		Cog = piece("93253940364154", 2, 2, 0.2), -- roue dentée d'or
		Helix = piece("125290488080524", 2.076, 2.111, 2.449), -- un tour de double hélice (pas de 2, raccordable)
		Orb = piece("129581742921297", 1.902, 2, 2),
		Dome = piece("101233035066971", 2.05, 1, 2.05),
		Cube = piece("100802416320766", 2, 2, 2), -- obsidienne en 8 blocs
		Cracks = piece("128012745633592", 2.08, 2.08, 2.08, true),
		DomeCracks = piece("74649494641247", 2.1, 1.057, 2.1, true),
		Star = piece("86081989769642", 2, 2, 0.26, true),
		Flame = piece("93674327542342", 2.1, 2.111, 0.219, true), -- croissant de flammes
		Halo = piece("135096432470908", 2, 2, 0.045, true),
		SunRing = piece("106627970006844", 2, 2, 0.06, true), -- cercle à rayons
	} :: { [string]: Piece }),
})
