--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de VoidLarva (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Flame", "Tail0", "Tail1", "Tail2", "Tail3", "Motes" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.741, 0.387),
		Head = Vector3.new(0, 1.644, 0.193),
		Flame = Vector3.new(0, 3.191, -0.851),
		Tail0 = Vector3.new(0, 1.654, 0.832),
		Tail1 = Vector3.new(0, 1.48, 1.315),
		Tail2 = Vector3.new(0, 1.296, 1.76),
		Tail3 = Vector3.new(0, 1.102, 2.166),
		Motes = Vector3.new(0, 1.741, 0.58),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, -0.144, -1.593), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.356, -1.693), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1, 0, -0.9),
		Vector3.new(-1, 0, -0.9),
		Vector3.new(1, 0, 1.2),
		Vector3.new(-1, 0, 1.2),
	},
	spin = { -- degrés par seconde autour de la verticale
		Motes = 40,
	} :: { [string]: number },
}
