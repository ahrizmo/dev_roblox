--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SandstormScorpion (studs, sol en Y = 0, face à -Z).
return {
	bones = {
		"Torso",
		"Head",
		"ClawL",
		"ClawR",
		"Tail0",
		"Tail1",
		"Tail2",
		"Tail3",
		"Tail4",
		"Tail5",
		"LegFL",
		"LegFR",
		"LegML",
		"LegMR",
		"LegBL",
		"LegBR",
		"Dust",
		"Storm",
	},
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 14, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 4, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 3.378, 0.676),
		Head = Vector3.new(0, 3.547, -1.013),
		ClawL = Vector3.new(-1.317, 3.479, -0.946),
		ClawR = Vector3.new(1.317, 3.479, -0.946),
		Tail0 = Vector3.new(0, 4.425, 2.668),
		Tail1 = Vector3.new(0, 5.371, 2.972),
		Tail2 = Vector3.new(0, 6.283, 3.006),
		Tail3 = Vector3.new(0, 7.195, 2.533),
		Tail4 = Vector3.new(0, 7.701, 1.655),
		Tail5 = Vector3.new(0, 7.735, 0.676),
		LegFL = Vector3.new(-1.047, 3.31, 0.169),
		LegFR = Vector3.new(1.047, 3.31, 0.169),
		LegML = Vector3.new(-1.047, 3.31, 1.25),
		LegMR = Vector3.new(1.047, 3.31, 1.25),
		LegBL = Vector3.new(-1.047, 3.31, 2.229),
		LegBR = Vector3.new(1.047, 3.31, 2.229),
		Dust = Vector3.new(0, 0.676, 0.676),
		Storm = Vector3.new(0, 4.391, 1.182),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, -0.347, -1.787), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.153, -1.887), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-2.976, 0, -0.091),
		Vector3.new(2.976, 0, -0.091),
		Vector3.new(-3.483, 0, 1.806),
		Vector3.new(3.483, 0, 1.806),
		Vector3.new(-3.314, 0, 3.527),
		Vector3.new(3.314, 0, 3.527),
	},
	spin = { -- degrés par seconde autour de la verticale
		Storm = 55,
		Dust = 34,
	} :: { [string]: number },
}
