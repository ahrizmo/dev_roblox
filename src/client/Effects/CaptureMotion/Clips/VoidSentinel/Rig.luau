--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de VoidSentinel (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "FistL", "FistR", "Rocks" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 12, -- du joueur au monstre
	camera = false, -- caméra propre à ses clips
	back = 2, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 2.693, 0),
		Head = Vector3.new(0, 5.251, -0.269),
		FistL = Vector3.new(-2.989, 3.178, -1.293),
		FistR = Vector3.new(2.989, 3.178, -1.293),
		Rocks = Vector3.new(0, 2.693, 0),
	} :: { [string]: Vector3 },
	collarBone = "Torso",
	collar = Vector3.new(0, 0.507, -1.5), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 0.349, -1.131), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(1.6, 0, -1.2),
		Vector3.new(-1.6, 0, -1.2),
		Vector3.new(1.6, 0, 1.4),
		Vector3.new(-1.6, 0, 1.4),
	},
	spin = { -- degrés par seconde autour de la verticale
		Rocks = 28,
	} :: { [string]: number },
}
