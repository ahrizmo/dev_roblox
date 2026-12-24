--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de CipherLeviathan (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "WingL", "WingR", "Chain", "Tail0", "Tail1", "Tail2", "Tail3", "Tail4" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 17, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 7, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 5.074, -3.318),
		Head = Vector3.new(0, 7.26, -3.318),
		WingL = Vector3.new(-1.639, 6.362, -2.927),
		WingR = Vector3.new(1.639, 6.362, -2.927),
		Chain = Vector3.new(0, 4.488, -3.435),
		Tail0 = Vector3.new(0, 2.108, -2.927),
		Tail1 = Vector3.new(0, 1.327, -0.703),
		Tail2 = Vector3.new(0, 2.03, 1.522),
		Tail3 = Vector3.new(0, 3.279, 3.24),
		Tail4 = Vector3.new(0, 3.942, 5.113),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, -0.474, -1.682), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.54, -1.782), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.4, 0, -4.4),
		Vector3.new(-1.4, 0, -4.4),
		Vector3.new(1.2, 0, 0.8),
		Vector3.new(-1.2, 0, 0.8),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
