--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de ObsidianImp (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "WingL", "WingR", "Tail", "Tip", "LegL", "LegR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.271, 0),
		Head = Vector3.new(0, 2.196, -0.231),
		ArmL = Vector3.new(-1.109, 1.988, 0),
		ArmR = Vector3.new(1.109, 1.988, 0),
		WingL = Vector3.new(-0.693, 2.196, 0.832),
		WingR = Vector3.new(0.693, 2.196, 0.832),
		Tail = Vector3.new(0, 1.04, 0.809),
		Tip = Vector3.new(0, 1.109, 2.38),
		LegL = Vector3.new(-0.485, 0.971, 0),
		LegR = Vector3.new(0.485, 0.971, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.329, -0.85), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.304, -1.469), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.6, 0, -0.5),
		Vector3.new(-0.6, 0, -0.5),
		Vector3.new(0.6, 0, 0.5),
		Vector3.new(-0.6, 0, 0.5),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
