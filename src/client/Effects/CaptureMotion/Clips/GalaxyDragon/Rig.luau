--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de GalaxyDragon (studs, sol en Y = 0, face à -Z).
return {
	bones = {
		"Torso",
		"Neck",
		"Head",
		"Galaxy",
		"Tail0",
		"Tail1",
		"Tail2",
		"LegFL",
		"LegFR",
		"LegBL",
		"LegBR",
		"Comets",
	},
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 26, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 5.038, 0),
		Neck = Vector3.new(0, 8.244, -5.038),
		Head = Vector3.new(0, 15.481, -4.122),
		Galaxy = Vector3.new(0, 9.527, -10.809),
		Tail0 = Vector3.new(0, 4.58, 8.061),
		Tail1 = Vector3.new(0, 2.473, 12),
		Tail2 = Vector3.new(0, 4.214, 15.115),
		LegFL = Vector3.new(-3.389, 4.58, -4.397),
		LegFR = Vector3.new(3.389, 4.58, -4.397),
		LegBL = Vector3.new(-3.573, 5.038, 5.954),
		LegBR = Vector3.new(3.573, 5.038, 5.954),
		Comets = Vector3.new(0, 10.992, 2.748),
	} :: { [string]: Vector3 },
	collarBone = "Neck",
	collar = Vector3.new(0, 3.256, -1.562), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 2.019, -7.378), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-3.851, 0, -7.028),
		Vector3.new(3.851, 0, -7.028),
		Vector3.new(-4.024, 0, 3.69),
		Vector3.new(4.024, 0, 3.69),
	},
	spin = { -- degrés par seconde autour de la verticale
		Comets = 34,
	} :: { [string]: number },
}
