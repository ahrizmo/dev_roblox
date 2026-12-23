--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de VoidSovereign (studs, sol en Y = 0, face à -Z).
return {
	bones = {
		"Torso",
		"Head",
		"Halo",
		"ArmL",
		"ArmR",
		"HandL",
		"HandR",
		"OrbAL",
		"OrbAR",
		"OrbBL",
		"OrbBR",
		"Swirl",
		"Motes",
	},
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 14, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 5.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 3.568, 0),
		Head = Vector3.new(0, 5.867, -0.277),
		Halo = Vector3.new(0, 7.69, 1.467),
		ArmL = Vector3.new(-1.903, 5.193, 0),
		ArmR = Vector3.new(1.903, 5.193, 0),
		HandL = Vector3.new(-3.528, 5.193, 1.189),
		HandR = Vector3.new(3.528, 5.193, 1.189),
		OrbAL = Vector3.new(-4.123, 4.202, -1.229),
		OrbAR = Vector3.new(4.123, 4.202, -1.229),
		OrbBL = Vector3.new(-4.241, 6.461, 1.308),
		OrbBR = Vector3.new(4.241, 6.461, 1.308),
		Swirl = Vector3.new(0, 1.189, 0),
		Motes = Vector3.new(0, 3.964, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 1.032, -1.9), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.333, -1.723), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.6, 0, -1.4),
		Vector3.new(-1.6, 0, -1.4),
		Vector3.new(1.6, 0, 1.4),
		Vector3.new(-1.6, 0, 1.4),
	},
	spin = { -- degrés par seconde autour de la verticale
		Swirl = 60,
		Motes = -30,
	} :: { [string]: number },
}
