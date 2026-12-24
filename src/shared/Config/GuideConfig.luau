--!strict
-- GuideConfig : tutoriel guidé (objectifs dans l'ordre, du premier monstre à la vague qui ouvre le Désert).
-- Module PUR (aucune API Roblox), testé par la CI. Le serveur (GuideService) lit la progression dans le profil et verse
-- les primes ; le client n'affiche que l'objectif en cours.

local ZoneWaves = {
	DARK_WOOD = 5, -- ZoneConfig : ouverture du Bois sombre
	DESERT = 15, -- ZoneConfig : ouverture du Désert (égalité vérifiée au démarrage par GuideService)
}

export type StepKind =
	"Captures" -- captures totales
	| "HasBase" -- tient une base
	| "Placed" -- monstres posés sur ses socles
	| "Wave" -- meilleure vague de Campagne validée
	| "BaseLevel"
	| "Grapple" -- possède le grappin grappleId
	| "MonsterLevel" -- niveau de sa meilleure espèce

-- Endroit montré par le repère à l'écran (position calculée par le serveur)
export type Place = "Parkour" | "Base" | "GrappleStore"

export type StepDef = {
	id: string,
	kind: StepKind,
	target: number,
	grappleId: string?,
	title: string,
	hint: string,
	reward: number, -- pièces, versées une seule fois
	place: Place?,
}

local STEPS: { StepDef } = {
	{
		id = "FirstCapture",
		kind = "Captures",
		target = 1,
		title = "Capture ton premier monstre",
		hint = "Saute de champignon en champignon jusqu'à la Forêt, puis vise un monstre avec ton grappin.",
		reward = 25,
		place = "Parkour",
	},
	{
		id = "Captures5",
		kind = "Captures",
		target = 5,
		title = "Capture 5 monstres",
		hint = "Les Communs sont les plus faciles. Capturer d'affilée rapporte plus.",
		reward = 50,
		place = "Parkour",
	},
	{
		id = "ClaimBase",
		kind = "HasBase",
		target = 1,
		title = "Prends une base",
		hint = "Reviens au hub et prends une base libre, sous son arche d'entrée.",
		reward = 50,
		place = "Base",
	},
	{
		id = "PlaceMonster",
		kind = "Placed",
		target = 1,
		title = "Pose un monstre",
		hint = "Ouvre le menu Combat, choisis Campagne, puis pose un monstre sur un socle de ta base.",
		reward = 50,
		place = nil,
	},
	{
		id = "StartFight",
		kind = "Wave",
		target = 1,
		title = "Lance le combat",
		hint = "Appuie sur le bouton vert « Commencer », en haut de l'écran, et bats la vague 1 et son boss.",
		reward = 50,
		place = nil,
	},
	{
		id = "Wave3",
		kind = "Wave",
		target = 3,
		title = "Valide la vague 3",
		hint = "Les vagues s'enchaînent seules : va capturer pendant ce temps. Base détruite ? Relance avec « Commencer ».",
		reward = 50,
		place = nil,
	},
	{
		id = "Base2",
		kind = "BaseLevel",
		target = 2,
		title = "Base au niveau 2",
		hint = "Ton mécanicien débloque un 2e socle contre des pièces.",
		reward = 50,
		place = "Base",
	},
	{
		id = "Wave5",
		kind = "Wave",
		target = ZoneWaves.DARK_WOOD,
		title = `Valide la vague {ZoneWaves.DARK_WOOD}`,
		hint = "Menu Combat > Campagne : pose un 2e monstre, d'une autre espèce, puis « Commencer ». Ouvre le Bois sombre.",
		reward = 100,
		place = nil,
	},
	{
		id = "BuyVine",
		kind = "Grapple",
		target = 1,
		grappleId = "Vine",
		title = "Achète le Crochet de liane",
		hint = "Au magasin de grappins : il rend les monstres rares bien plus faciles à capturer.",
		reward = 100,
		place = "GrappleStore",
	},
	{
		id = "MonsterLevel2",
		kind = "MonsterLevel",
		target = 2,
		title = "Entraîne un monstre au niveau 2",
		hint = "Chez ton mécanicien, avec des pièces et l'EXP gagnée en capturant.",
		reward = 50,
		place = "Base",
	},
	{
		id = "Base3",
		kind = "BaseLevel",
		target = 3,
		title = "Base au niveau 3",
		hint = "Un 3e socle : poses-y ton monstre le plus rare.",
		reward = 150,
		place = "Base",
	},
	{
		id = "Wave10",
		kind = "Wave",
		target = 10,
		title = "Valide la vague 10",
		hint = "Pose trois monstres entraînés, puis « Commencer ». Le Chef de guerre gobelin t'attend.",
		reward = 300,
		place = nil,
	},
	{
		id = "Wave15",
		kind = "Wave",
		target = ZoneWaves.DESERT,
		title = `Valide la vague {ZoneWaves.DESERT}`,
		hint = "La condition du Désert mystérieux. Un 4e socle et un monstre Épique aident beaucoup.",
		reward = 500,
		place = nil,
	},
}

for _, step in STEPS do
	table.freeze(step)
end

return table.freeze({
	STEPS = table.freeze(STEPS),
	ZONE_WAVES = table.freeze(ZoneWaves),
	CHECK_INTERVAL = 1, -- secondes entre deux lectures de la progression
})
