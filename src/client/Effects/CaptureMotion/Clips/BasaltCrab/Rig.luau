--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de BasaltCrab (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "ClawL", "ClawR", "LegFL", "LegFR", "LegML", "LegMR", "LegBL", "LegBR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 13, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 2.571, 0.143),
		Head = Vector3.new(0, 2.857, -1.714),
		ClawL = Vector3.new(-1.829, 2.643, -1.571),
		ClawR = Vector3.new(1.829, 2.643, -1.571),
		LegFL = Vector3.new(-1.486, 2.357, -0.429),
		LegFR = Vector3.new(1.486, 2.357, -0.429),
		LegML = Vector3.new(-1.486, 2.357, 0.714),
		LegMR = Vector3.new(1.486, 2.357, 0.714),
		LegBL = Vector3.new(-1.486, 2.357, 1.786),
		LegBR = Vector3.new(1.486, 2.357, 1.786),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.029, -2.843), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.043, -1.386), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-2.571, 0, -0.707),
		Vector3.new(2.571, 0, -0.707),
		Vector3.new(-2.571, 0, 0.916),
		Vector3.new(2.571, 0, 0.836),
		Vector3.new(-2.25, 0, 2.379),
		Vector3.new(2.282, 0, 2.459),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
