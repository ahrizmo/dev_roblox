--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de FrostCorsair (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Cape", "ArmL", "ArmR", "LegL", "LegR" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 13.5, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2.5, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 2.657, 0.166),
		Head = Vector3.new(0, 4.782, 0),
		Cape = Vector3.new(0, 4.583, 1.162),
		ArmL = Vector3.new(-1.793, 4.35, 0.166),
		ArmR = Vector3.new(1.793, 4.35, 0.166),
		LegL = Vector3.new(-0.83, 1.992, 0),
		LegR = Vector3.new(0.83, 1.992, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.843, -1.316), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 1.018, -1.4), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1, 0, -0.9),
		Vector3.new(-1, 0, -0.9),
		Vector3.new(1, 0, 0.9),
		Vector3.new(-1, 0, 0.9),
	},
	spin = { -- degrés par seconde autour de la verticale
	} :: { [string]: number },
}
