--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SnowSeal (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "Tail" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 11, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.1, 0.4),
		Head = Vector3.new(0, 1.5, -0.7),
		ArmL = Vector3.new(-1.28, 0.78, -0.92),
		ArmR = Vector3.new(1.28, 0.78, -0.92),
		Tail = Vector3.new(0, 0.96, 1.96),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.1, -1.4), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.7, -2.1), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.3, 0, -1.6),
		Vector3.new(-1.3, 0, -1.6),
		Vector3.new(1.3, 0, 1.8),
		Vector3.new(-1.3, 0, 1.8),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
