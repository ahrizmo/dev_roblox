--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de AuroraPhoenix (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "WingL", "WingR", "Legs", "Tail0", "Tail1", "Motes" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 25, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 10.015, 0.954),
		Head = Vector3.new(0, 14.594, -1.622),
		WingL = Vector3.new(-2.766, 12.495, 0.668),
		WingR = Vector3.new(2.766, 12.495, 0.668),
		Legs = Vector3.new(0, 5.723, 0),
		Tail0 = Vector3.new(0, 7.154, 4.96),
		Tail1 = Vector3.new(0, 4.578, 11.923),
		Motes = Vector3.new(0, 12.4, 2.862),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.485, -5.954), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 2.206, -4.378), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(3, 0, -3),
		Vector3.new(-3, 0, -3),
		Vector3.new(3, 0, 3),
		Vector3.new(-3, 0, 3),
	},
	spin = { -- degrés par seconde autour de la verticale
		Motes = 26,
	} :: { [string]: number },
}
