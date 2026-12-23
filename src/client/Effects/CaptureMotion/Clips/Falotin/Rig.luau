--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de Falotin (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Legs", "Torso", "Eyes", "Extras", "Head" },
	root = "Legs", -- os qui porte le corps
	scaleBone = "Head", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 9.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Legs = Vector3.new(0, 0, 0),
		Torso = Vector3.new(0, 0, 0),
		Eyes = Vector3.new(0, 1.391, -0.78),
		Extras = Vector3.new(0, 2.001, 1.085),
		Head = Vector3.new(0, 2.001, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.9, -0.75), -- depuis l'articulation de collarBone
	face = Vector3.new(0, -0.301, -0.8), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(0.8, 0, -0.7),
		Vector3.new(-0.8, 0, -0.7),
		Vector3.new(0.8, 0, 0.8),
		Vector3.new(-0.8, 0, 0.8),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
