--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de RiftMantis (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Abdomen", "Ring", "ArmL", "ArmR", "LegFL", "LegFR", "LegBL", "LegBR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 13, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 3, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 3.257, -0.326),
		Head = Vector3.new(0, 4.821, -2.247),
		Abdomen = Vector3.new(0, 2.997, 0.391),
		Ring = Vector3.new(0, 6.254, 1.987),
		ArmL = Vector3.new(-0.717, 4.071, -1.987),
		ArmR = Vector3.new(0.717, 4.071, -1.987),
		LegFL = Vector3.new(-0.651, 2.28, -0.228),
		LegFR = Vector3.new(0.651, 2.28, -0.228),
		LegBL = Vector3.new(-0.651, 2.28, 0.749),
		LegBR = Vector3.new(0.651, 2.28, 0.749),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.943, -0.674), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.579, 0.647), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-2.255, 0, -1.992),
		Vector3.new(2.255, 0, -1.992),
		Vector3.new(-2.386, 0, 2.746),
		Vector3.new(2.386, 0, 2.746),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
