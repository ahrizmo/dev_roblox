--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de CinderPuff (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "Tail", "LegL", "LegR", "Motes" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 0.613, 0),
		Head = Vector3.new(0, 3.37, 0),
		ArmL = Vector3.new(-1.532, 1.94, -0.061),
		ArmR = Vector3.new(1.532, 1.94, -0.061),
		Tail = Vector3.new(0, 0.858, 1.43),
		LegL = Vector3.new(-0.858, 0.613, -0.204),
		LegR = Vector3.new(0.858, 0.613, -0.204),
		Motes = Vector3.new(0, 0.817, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.487, -1.8), -- depuis l'articulation de collarBone
	face = Vector3.new(0, -1.17, -1.8), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.9, 0, -0.9),
		Vector3.new(-0.9, 0, -0.9),
		Vector3.new(0.9, 0, 0.9),
		Vector3.new(-0.9, 0, 0.9),
	},
	spin = { -- degrés par seconde autour de la verticale
		Motes = 40,
	} :: { [string]: number },
}
