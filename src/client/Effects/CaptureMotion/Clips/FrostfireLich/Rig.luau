--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de FrostfireLich (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Cape", "Loin", "ArmL", "ArmR", "Staff", "LegL", "LegR", "Disc" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 25, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 7.735, 0.595),
		Head = Vector3.new(0, 14.041, -1.785),
		Cape = Vector3.new(0, 15.588, 3.57),
		Loin = Vector3.new(0, 7.854, -2.975),
		ArmL = Vector3.new(-6.664, 14.517, 0.357),
		ArmR = Vector3.new(6.664, 14.517, 0.357),
		Staff = Vector3.new(-10.828, 8.449, -3.57),
		LegL = Vector3.new(-3.332, 6.664, 0),
		LegR = Vector3.new(3.332, 6.664, 0),
		Disc = Vector3.new(0, 0, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 4.765, -5.995), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 4.459, -4.715), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(4, 0, -4),
		Vector3.new(-4, 0, -4),
		Vector3.new(4, 0, 3),
		Vector3.new(-4, 0, 3),
	},
	spin = { -- degrés par seconde autour de la verticale
		Disc = 24,
	} :: { [string]: number },
}
