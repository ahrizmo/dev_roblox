--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SnowballPenguin (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "WingL", "WingR", "Tail", "LegL", "LegR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 0.569, 0),
		Head = Vector3.new(0, 1.991, 0),
		WingL = Vector3.new(-1.555, 2.541, 0),
		WingR = Vector3.new(1.555, 2.541, 0),
		Tail = Vector3.new(0, 0.872, 1.612),
		LegL = Vector3.new(-0.683, 0.379, -0.284),
		LegR = Vector3.new(0.683, 0.379, -0.284),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.731, -1.95), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.809, -1.8), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.8, 0, -1),
		Vector3.new(-0.8, 0, -1),
		Vector3.new(0.8, 0, 0.6),
		Vector3.new(-0.8, 0, 0.6),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
