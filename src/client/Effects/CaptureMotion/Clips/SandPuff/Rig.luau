--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SandPuff (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "EarL", "EarR", "ArmL", "ArmR", "LegL", "LegR", "Tail", "Puff" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 0.526, 0.175),
		Head = Vector3.new(0, 1.49, -0.263),
		EarL = Vector3.new(-0.745, 2.629, 0),
		EarR = Vector3.new(0.745, 2.629, 0),
		ArmL = Vector3.new(-0.92, 0.92, -0.657),
		ArmR = Vector3.new(0.92, 0.92, -0.657),
		LegL = Vector3.new(-0.92, 0.701, 0.526),
		LegR = Vector3.new(0.92, 0.701, 0.526),
		Tail = Vector3.new(0, 0.964, 1.227),
		Puff = Vector3.new(0, 1.314, 2.541),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.274, -1.025), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.71, -1.237), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.95, 0, -0.4),
		Vector3.new(-0.95, 0, -0.4),
		Vector3.new(0.8, 0, 0.8),
		Vector3.new(-0.8, 0, 0.8),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
