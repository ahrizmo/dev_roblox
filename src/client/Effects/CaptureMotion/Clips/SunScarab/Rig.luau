--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de SunScarab (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "LegFL", "LegFR", "LegML", "LegMR", "LegBL", "LegBR", "Orb" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 11, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 1.441, 0.665),
		Head = Vector3.new(0, 2.217, -0.887),
		LegFL = Vector3.new(-1.153, 1.552, -1.108),
		LegFR = Vector3.new(1.153, 1.552, -1.108),
		LegML = Vector3.new(-1.153, 1.552, 0.266),
		LegMR = Vector3.new(1.153, 1.552, 0.266),
		LegBL = Vector3.new(-1.153, 1.552, 1.552),
		LegBR = Vector3.new(1.153, 1.552, 1.552),
		Orb = Vector3.new(0, 0.732, -2.616),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, 1.583, -1.613), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.783, -1.513), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(-1.995, 0, -1.58),
		Vector3.new(1.995, 0, -1.58),
		Vector3.new(-2.261, 0, 0.266),
		Vector3.new(2.261, 0, 0.266),
		Vector3.new(-1.995, 0, 1.967),
		Vector3.new(1.995, 0, 1.967),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
