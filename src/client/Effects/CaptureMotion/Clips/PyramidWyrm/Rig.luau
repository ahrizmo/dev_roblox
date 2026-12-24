--!strict
-- GÉNÉRÉ par tools/blender/capture/export_roblox.py : ne pas éditer. Carrure de PyramidWyrm (studs, sol en Y = 0, face à -Z).
return {
	bones = { "Torso", "Head", "Cap", "Seg0", "Seg1", "Seg2", "Tip", "Storm", "Shard", "Sand" },
	root = "Torso", -- os qui porte le corps
	scaleBone = "Torso", -- os dont la hauteur donne la taille du monstre (jamais au ras du sol)
	distance = 22, -- du joueur au monstre
	camera = true, -- caméra propre à ses clips
	back = 0, -- recul de la caméra commune
	pivots = { -- articulations (en jeu, celle d'une tête de serpent est à la base du cou)
		Torso = Vector3.new(0, 2.264, 0.755),
		Head = Vector3.new(0, 6.415, 0.377),
		Cap = Vector3.new(0, 18.491, -1.509),
		Seg0 = Vector3.new(0, 1.509, 3.396),
		Seg1 = Vector3.new(0, 1.509, 8.528),
		Seg2 = Vector3.new(0, 1.509, 11.849),
		Tip = Vector3.new(0, 1.509, 14.943),
		Storm = Vector3.new(0, 9.434, 0),
		Shard = Vector3.new(0, 9.472, 0),
		Sand = Vector3.new(0, 0, 0),
	} :: { [string]: Vector3 },
	collarBone = "Head",
	collar = Vector3.new(0, -0.515, -9.577), -- depuis l'articulation de collarBone
	face = Vector3.new(0, 5.085, -8.877), -- depuis l'articulation de la tête
	feet = {
		Vector3.new(7, 0, -4),
		Vector3.new(-7, 0, -4),
		Vector3.new(6, 0, 7),
		Vector3.new(-6, 0, 7),
	},
	spin = { -- degrés par seconde autour de la verticale
		Storm = 40,
		Shard = -26,
		Cap = 55,
	} :: { [string]: number },
}
