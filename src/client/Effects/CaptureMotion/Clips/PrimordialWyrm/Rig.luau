--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de PrimordialWyrm (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "WingL", "WingR", "Legs", "Tail0", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 27, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 6.391, 0.892),
		Head = Vector3.new(0, 12.782, -7.58),
		WingL = Vector3.new(-3.418, 11.593, -3.567),
		WingR = Vector3.new(3.418, 11.593, -3.567),
		Legs = Vector3.new(0, 4.459, 0),
		Tail0 = Vector3.new(0, 7.431, 5.053),
		Tail1 = Vector3.new(0, 4.756, 7.431),
		Tail2 = Vector3.new(-0.446, 2.973, 10.107),
		Tail3 = Vector3.new(-2.229, 2.497, 12.782),
		Tail4 = Vector3.new(-4.905, 3.329, 15.012),
		Tail5 = Vector3.new(-7.283, 5.797, 16.646),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 2.209, -12.492), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 5.718, -6.92), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(6, 0, -9),
		Vector3.new(-6, 0, -9),
		Vector3.new(6, 0, 3),
		Vector3.new(-6, 0, 3),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
