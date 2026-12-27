--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de FrostfireLich (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Cape", "Loin", "ArmL", "ArmR", "Staff", "LegL", "LegR", "Disc" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 31.25, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 9.668, 0.744),
		Head = Vector3.new(0, 17.551, -2.231),
		Cape = Vector3.new(0, 19.485, 4.462),
		Loin = Vector3.new(0, 9.817, -3.719),
		ArmL = Vector3.new(-8.33, 18.146, 0.446),
		ArmR = Vector3.new(8.33, 18.146, 0.446),
		Staff = Vector3.new(-13.535, 10.561, -4.462),
		LegL = Vector3.new(-4.165, 8.33, 0),
		LegR = Vector3.new(4.165, 8.33, 0),
		Disc = Vector3.new(0, 0, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 5.957, -7.494), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 5.574, -5.894), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(5, 0, -5),
		Vector3.new(-5, 0, -5),
		Vector3.new(5, 0, 3.75),
		Vector3.new(-5, 0, 3.75),
	},
	spin = { -- degrés par seconde autour de la verticale
		Disc = 24,
	} :: { [string]: number },
}
