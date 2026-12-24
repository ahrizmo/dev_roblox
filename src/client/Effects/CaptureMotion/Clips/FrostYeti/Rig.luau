--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de FrostYeti (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "Tail", "LegL", "LegR", "Motes" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 13.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.965, 0.151),
		Head = Vector3.new(0, 3.96, 0),
		ArmL = Vector3.new(-1.935, 4.534, 0.091),
		ArmR = Vector3.new(1.935, 4.534, 0.091),
		Tail = Vector3.new(0, 2.267, 1.965),
		LegL = Vector3.new(-1.149, 1.814, 0.06),
		LegR = Vector3.new(1.149, 1.814, 0.06),
		Motes = Vector3.new(0, 3.476, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.935, -2.151), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.04, -2.2), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.4, 0, -1.1),
		Vector3.new(-1.4, 0, -1.1),
		Vector3.new(1.4, 0, 1),
		Vector3.new(-1.4, 0, 1),
	},
	spin = { -- degrés par seconde autour de la verticale
		Motes = 30,
	} :: { [string]: number },
}
