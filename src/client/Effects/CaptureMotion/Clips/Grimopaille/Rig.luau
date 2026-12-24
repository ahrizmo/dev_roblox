--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de Grimopaille (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ArmL", "ArmR", "Legs", "Tail", "TailLamp", "Disc", "BookL", "BookR", "Ghost" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 12, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.732, 0),
		Head = Vector3.new(0, 3.003, 0),
		ArmL = Vector3.new(-0.962, 2.81, 0),
		ArmR = Vector3.new(0.962, 2.81, 0),
		Legs = Vector3.new(0, 0.962, 0.154),
		Tail = Vector3.new(0, 1.27, 0.885),
		TailLamp = Vector3.new(-3.041, 3.426, 2.464),
		Disc = Vector3.new(0, -0.77, 0),
		BookL = Vector3.new(3.08, 2.464, -0.192),
		BookR = Vector3.new(3.08, 2.464, -0.192),
		Ghost = Vector3.new(0, 4.331, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.367, -1), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.997, -1.6), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.4, 0, -1.2),
		Vector3.new(-1.4, 0, -1.2),
		Vector3.new(1.4, 0, 1.2),
		Vector3.new(-1.4, 0, 1.2),
	},
	spin = { -- degrés par seconde autour de la verticale
		Disc = 30,
	} :: { [string]: number },
}
