--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de DuneScarab (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "LegFL", "LegFR", "LegML", "LegMR", "LegBL", "LegBR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 11, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.029, 0.561),
		Head = Vector3.new(0, 1.403, -1.309),
		LegFL = Vector3.new(-1.215, 1.029, -1.197),
		LegFR = Vector3.new(1.215, 1.029, -1.197),
		LegML = Vector3.new(-1.215, 1.029, 0),
		LegMR = Vector3.new(1.215, 1.029, 0),
		LegBL = Vector3.new(-1.215, 1.029, 1.309),
		LegBR = Vector3.new(1.215, 1.029, 1.309),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, 1.397, -1.091), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.497, -1.191), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-1.569, 0, -1.45),
		Vector3.new(1.569, 0, -1.45),
		Vector3.new(-1.702, 0, -0.048),
		Vector3.new(1.702, 0, -0.048),
		Vector3.new(-1.569, 0, 1.467),
		Vector3.new(1.569, 0, 1.467),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
