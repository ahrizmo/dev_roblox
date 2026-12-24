--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de CraterGolem (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "FistL", "FistR", "LegL", "LegR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 15.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 8, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 2.874, 0.192),
		Head = Vector3.new(0, 7.473, -0.766),
		ArmL = Vector3.new(-3.641, 6.323, 0),
		ArmR = Vector3.new(3.641, 6.323, 0),
		FistL = Vector3.new(-4.714, 3.257, -0.115),
		FistR = Vector3.new(4.714, 3.257, -0.115),
		LegL = Vector3.new(-2.146, 2.874, 0.115),
		LegR = Vector3.new(2.146, 2.874, 0.115),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.226, -1.892), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.327, -1.834), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(2, 0, -1.4),
		Vector3.new(-2, 0, -1.4),
		Vector3.new(2, 0, 1),
		Vector3.new(-2, 0, 1),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
