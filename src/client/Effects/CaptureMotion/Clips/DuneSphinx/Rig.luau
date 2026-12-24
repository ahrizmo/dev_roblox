--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de DuneSphinx (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Halo", "WingL", "WingR", "Tail", "TailTip", "LegFL", "LegFR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 11, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 0.966, 0.724),
		Head = Vector3.new(0, 3.622, -0.241),
		Halo = Vector3.new(0, 5.965, -0.845),
		WingL = Vector3.new(-0.676, 3.164, 0.362),
		WingR = Vector3.new(0.676, 3.164, 0.362),
		Tail = Vector3.new(-0.362, 0.266, 1.992),
		TailTip = Vector3.new(-0.724, 0.724, 3.574),
		LegFL = Vector3.new(-0.459, 2.053, -0.604),
		LegFR = Vector3.new(0.459, 2.053, -0.604),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 1.584, -2.374), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.778, -1.759), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.5, 0, -1.2),
		Vector3.new(-0.5, 0, -1.2),
		Vector3.new(1, 0, 1.2),
		Vector3.new(-1, 0, 1.2),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
