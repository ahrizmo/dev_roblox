--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de EchoJelly (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "TentFL", "TentFR", "TentBL", "TentBR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 10.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.788, 0),
		Head = Vector3.new(0, 1.888, 0),
		TentFL = Vector3.new(-0.854, 1.808, -0.695),
		TentFR = Vector3.new(0.854, 1.808, -0.695),
		TentBL = Vector3.new(-0.854, 1.808, 0.695),
		TentBR = Vector3.new(0.854, 1.808, 0.695),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, 0.512, -1.7), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.012, -1.9), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.2, 0, -1.2),
		Vector3.new(-1.2, 0, -1.2),
		Vector3.new(1.2, 0, 1.2),
		Vector3.new(-1.2, 0, 1.2),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
