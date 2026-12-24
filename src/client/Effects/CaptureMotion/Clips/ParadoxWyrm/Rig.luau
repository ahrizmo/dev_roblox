--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de ParadoxWyrm (studs, sol en Y = 0, face à -Z).
return {
	bones = {
		"Torso",
		"Neck",
		"Head",
		"Beard",
		"Halo",
		"HaloIn",
		"Core",
		"GearL",
		"GearR",
		"DialL",
		"DialR",
		"WingL",
		"WingR",
		"ScytheL",
		"ScytheR",
		"Tail0",
		"Tail1",
		"Tail2",
		"Astro",
		"Debris",
	},
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 33, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 18.612, 0),
		Neck = Vector3.new(0, 24.32, 1.191),
		Head = Vector3.new(0, 25.412, -5.757),
		Beard = Vector3.new(0, 22.136, -9.926),
		Halo = Vector3.new(0, 31.268, -2.283),
		HaloIn = Vector3.new(0, 31.268, -2.283),
		Core = Vector3.new(0, 18.612, 0),
		GearL = Vector3.new(-10.224, 22.93, 1.688),
		GearR = Vector3.new(10.224, 22.93, 1.688),
		DialL = Vector3.new(-10.224, 22.93, 1.688),
		DialR = Vector3.new(10.224, 22.93, 1.688),
		WingL = Vector3.new(-8.735, 22.632, 2.779),
		WingR = Vector3.new(8.735, 22.632, 2.779),
		ScytheL = Vector3.new(-11.018, 15.783, -0.397),
		ScytheR = Vector3.new(11.018, 15.783, -0.397),
		Tail0 = Vector3.new(0, 13.004, 0.794),
		Tail1 = Vector3.new(-1.247, 9.008, 8.394),
		Tail2 = Vector3.new(7.467, 5.213, 4.445),
		Astro = Vector3.new(-5.162, 4.566, -4.169),
		Debris = Vector3.new(0, 16.875, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, -4.862, -3.5), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.188, -7.243), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(5, 0, -6),
		Vector3.new(-5, 0, -6),
		Vector3.new(5, 0, 6),
		Vector3.new(-5, 0, 6),
	},
	spin = { -- degrés par seconde autour de la verticale
		Debris = 34,
	} :: { [string]: number },
}
