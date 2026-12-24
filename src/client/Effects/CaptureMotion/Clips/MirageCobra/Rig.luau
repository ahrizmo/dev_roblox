--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de MirageCobra (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Coil", "Neck", "Head", "Gem", "Tail", "Sand" },
	root = "Coil", -- os qui porte le corps
	scaleBone = "Coil", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 12, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 1, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Coil = Vector3.new(0, 0.502, 0.376),
		Neck = Vector3.new(0, 1.129, -0.878),
		Head = Vector3.new(0, 5.019, -0.502),
		Gem = Vector3.new(0, 6.274, -0.979),
		Tail = Vector3.new(-1.38, 0.878, 1.506),
		Sand = Vector3.new(0, 0, 0),
	} :: { [string]: Vector3 },
	collarBone = "Neck",
	collar = Vector3.new(0, 1.571, -0.972), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.481, -1.798), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.7, 0, -1.4),
		Vector3.new(-1.7, 0, -1.4),
		Vector3.new(1.7, 0, 1.8),
		Vector3.new(-1.7, 0, 1.8),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
