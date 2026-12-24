--!strict
-- Grappins sans modèle 3D propre : ils reprennent un des modèles de GrappleModelData (même forme)
-- avec leurs propres couleurs, assorties à la corde et au projectile de GrappleConfig. Aucun mesh à uploader.
-- parts : nom de pièce -> nouvelle couleur (et matériau facultatif). Pièce absente = couleur d'origine.
-- Les pièces lumineuses gardent le matériau Neon.

export type PartOverride = { color: Color3, material: Enum.Material? }
export type Variant = { base: string, parts: { [string]: PartOverride } }

local function c(hex: string, material: Enum.Material?): PartOverride
	return { color = Color3.fromHex(hex), material = material }
end

local VARIANTS: { [string]: Variant } = {
	-- Grappin d'apprenti (Commun) : modèle du désert, acier et lueur bleu clair
	Starter = {
		base = "Amber",
		parts = {
			Desert_Body = c("#6E7480", Enum.Material.Metal),
			Desert_Plate = c("#9AA1AD"),
			Desert_Medal = c("#4A4F58"),
			Desert_MedalInner = c("#C9D2DC"),
			Desert_ClawL = c("#7C838F", Enum.Material.Metal),
			Desert_ClawR = c("#7C838F", Enum.Material.Metal),
			Desert_Bands = c("#78C8FF"),
		},
	},
	-- Grappin de givre (Épique) : modèle du désert, glace
	Frost = {
		base = "Amber",
		parts = {
			Desert_Body = c("#5C7FA8"),
			Desert_Plate = c("#BFE3F5", Enum.Material.Ice),
			Desert_Medal = c("#3E5C82"),
			Desert_MedalInner = c("#E8F8FF", Enum.Material.Glass),
			Desert_ClawL = c("#9FD3EE", Enum.Material.Ice),
			Desert_ClawR = c("#9FD3EE", Enum.Material.Ice),
			Desert_Bands = c("#6EDCFF"),
		},
	},
	-- Ancre astrale (Mythique) : modèle industriel, violet nuit et lueurs roses
	Astral = {
		base = "Ember",
		parts = {
			Industrial_Iron = c("#2E2547"),
			Industrial_Brass = c("#B79CFF"),
			Industrial_Loop = c("#3D2F63"),
			Industrial_Rope = c("#D9CCFF", Enum.Material.SmoothPlastic),
			Industrial_ClawCapL = c("#B79CFF"),
			Industrial_ClawCapR = c("#B79CFF"),
			Industrial_ClawL = c("#2E2547"),
			Industrial_ClawR = c("#2E2547"),
			Industrial_ClawM = c("#2E2547"),
			Industrial_Lamp = c("#9A5CFF"),
			Industrial_Lights = c("#FF8CF0"),
		},
	},
	-- Fil du destin (Divin) : modèle de la forêt, lianes d'or
	Destiny = {
		base = "Vine",
		parts = {
			Forest_Core = c("#3B2F20"),
			Forest_Vines = c("#E8C04A", Enum.Material.Metal),
			Forest_VinesDark = c("#B8902A", Enum.Material.Metal),
			Forest_Leaves = c("#FFE48A", Enum.Material.Metal),
			Forest_ClawL = c("#D9A93A", Enum.Material.Metal),
			Forest_ClawR = c("#D9A93A", Enum.Material.Metal),
			Forest_Gem = c("#FFD23C"),
		},
	},
}

return table.freeze(VARIANTS)
