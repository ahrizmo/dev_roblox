--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SarcophagusCobra (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Coil", "Neck", "Head" },
	root = "Coil", -- os qui porte le corps
	scaleBone = "Coil", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 13, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Coil = Vector3.new(0, 0.727, 0.873),
		Neck = Vector3.new(0, 0.873, -1.164),
		Head = Vector3.new(0, 6.4, -0.873),
	} :: { [string]: Vector3 },
	collarBone = "Neck",
	collar = Vector3.new(0, 2.727, -1.586), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.6, -2.327), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(2.8, 0, -2.4),
		Vector3.new(-2.8, 0, -2.4),
		Vector3.new(2.8, 0, 3.6),
		Vector3.new(-2.8, 0, 3.6),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
