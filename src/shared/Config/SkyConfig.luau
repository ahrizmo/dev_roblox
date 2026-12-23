--!strict
-- SkyConfig : image du ciel (skybox), lumière, brume et hauteur de l'herbe selon l'endroit. Appliquée par SkyController, en local : chaque joueur voit le ciel
-- de l'endroit où il est. L'heure de la place ne change jamais ; la lumière et la brume seulement si `light` / `haze` sont donnés.
-- Images originales générées par tools/blender/generate_skies.py (assets/skies/), publiées sur le compte du porteur.

-- Lumière du sol et du décor (l'image du ciel n'est pas assombrie). Absente = lumière de la place.
export type LightDef = {
	brightness: number, -- soleil (place : 3)
	outdoorAmbient: Color3, -- ombres dehors (place : 70, 70, 70)
	environmentDiffuse: number, -- lumière venant du ciel, 0 à 1 (place : 1)
	sunTint: Color3?, -- teinte ajoutée aux faces éclairées (ColorShift_Top ; absente = celle de la place : aucune)
}

-- Brume (objet Atmosphere). Absente = brume de la place.
export type HazeDef = {
	density: number, -- épaisseur (place : 0,3)
	offset: number, -- 0 = le lointain se fond dans le ciel, 1 = il garde sa silhouette (place : 0,25)
	haze: number, -- voile à l'horizon (place : 0)
	glare: number, -- halo autour du soleil (place : 0), visible seulement si haze > 0
	color: Color3,
	decay: Color3, -- couleur à l'opposé du soleil
}

-- Étalonnage de l'image (ColorCorrectionEffect local). Absent = aucun.
export type GradeDef = { saturation: number, contrast: number, brightness: number, tint: Color3 }

export type SkyDef = {
	-- Ids des 6 faces ("rbxassetid://…"). Vide = ciel pas encore publié : le ciel de la place reste affiché.
	front: string,
	back: string,
	left: string,
	right: string,
	up: string,
	down: string,
	celestialBodies: boolean, -- soleil et lune de Roblox (false : l'image a déjà les siens)
	light: LightDef?,
	haze: HazeDef?,
	grade: GradeDef?,
	sandWind: boolean?, -- sable porté par le vent autour de la caméra (Effects/SandWind)
	ashFall: boolean?, -- pluie de cendres et braises autour de la caméra (Effects/AshFall)
}

local WORLDS: { [string]: SkyDef } = {
	-- Clé = dossier dans Workspace.Map.Worlds. Nuit enchantée : turquoise et violet, aurores, étoiles, grande lune
	EnchantedForest = {
		front = "rbxassetid://120481743640794",
		back = "rbxassetid://86951121799872",
		left = "rbxassetid://108469238524763",
		right = "rbxassetid://96691064586282",
		up = "rbxassetid://111973649322545",
		down = "rbxassetid://110817865710148",
		celestialBodies = false,
		-- Un peu plus sombre que le hub (demande du porteur, 22/12/2026), monstres et chemins encore bien lisibles
		light = { brightness = 1.4, outdoorAmbient = Color3.fromRGB(42, 42, 54), environmentDiffuse = 0.6 },
		-- Voile vert d'eau : les îlots lointains et le vide se fondent dans la lueur (portée du grappin bien en deçà)
		haze = {
			density = 0.3,
			offset = 0.1,
			haze = 1.2,
			glare = 0,
			color = Color3.fromRGB(96, 176, 158),
			decay = Color3.fromRGB(62, 48, 104),
		},
		grade = { saturation = 0.12, contrast = 0.1, brightness = 0, tint = Color3.fromRGB(240, 250, 255) },
	},
	-- Fin d'après-midi : horizon de sable, turquoise au-dessus, mer de sable en dessous
	AncientDesert = {
		front = "rbxassetid://73065940354391",
		back = "rbxassetid://110764687830727",
		left = "rbxassetid://83014887742871",
		right = "rbxassetid://127743269407310",
		up = "rbxassetid://81945627009540",
		down = "rbxassetid://104360462401712",
		celestialBodies = false, -- soleil peint dans l'image, au même endroit que celui de la place
		light = {
			brightness = 3.6,
			outdoorAmbient = Color3.fromRGB(98, 76, 82),
			environmentDiffuse = 0.7,
			sunTint = Color3.fromRGB(72, 42, 8),
		},
		-- Voile de poussière : cache le lointain sans gêner la visée (portée du grappin bien en deçà)
		haze = {
			density = 0.32,
			offset = 0.15,
			haze = 1.1, -- au-delà de ~1,5, le voile cache l'image du ciel
			glare = 0.5,
			color = Color3.fromRGB(255, 200, 132),
			decay = Color3.fromRGB(214, 112, 66),
		},
		grade = { saturation = 0.22, contrast = 0.1, brightness = 0, tint = Color3.fromRGB(255, 246, 230) },
		sandWind = true,
	},
	-- Volcan maudit : nuages de cendre, braise à l'horizon, presque noir au zénith
	CursedVolcano = {
		front = "rbxassetid://120058025740759",
		back = "rbxassetid://137145351569526",
		left = "rbxassetid://104954982033733",
		right = "rbxassetid://79561570291882",
		up = "rbxassetid://112923771610990",
		down = "rbxassetid://105815901634253",
		celestialBodies = false,
		light = {
			brightness = 1.8,
			outdoorAmbient = Color3.fromRGB(134, 92, 80),
			environmentDiffuse = 0.35,
			sunTint = Color3.fromRGB(70, 34, 10),
		},
		haze = {
			density = 0.24,
			offset = 0,
			haze = 1.8, -- plus bas, l'Atmosphere bleuit les rochers lointains
			glare = 0.3,
			color = Color3.fromRGB(150, 84, 48),
			decay = Color3.fromRGB(96, 44, 30),
		},
		grade = { saturation = 0.08, contrast = 0.12, brightness = 0, tint = Color3.fromRGB(255, 240, 228) },
		ashFall = true,
	},
	-- Montagnes glacées : nuit polaire claire, aurores ; neige bien lisible malgré le ciel sombre
	FrozenMountains = {
		front = "rbxassetid://117843888692553",
		back = "rbxassetid://130770962168166",
		left = "rbxassetid://80944956342893",
		right = "rbxassetid://120873283329101",
		up = "rbxassetid://111425188620878",
		down = "rbxassetid://106913787166109",
		celestialBodies = false,
		light = {
			brightness = 1.9,
			outdoorAmbient = Color3.fromRGB(92, 108, 142),
			environmentDiffuse = 0.45,
			sunTint = Color3.fromRGB(8, 18, 34),
		},
		haze = {
			density = 0.27,
			offset = 0.1,
			haze = 1,
			glare = 0,
			color = Color3.fromRGB(160, 206, 232),
			decay = Color3.fromRGB(70, 96, 160),
		},
		grade = { saturation = 0.1, contrast = 0.1, brightness = 0, tint = Color3.fromRGB(240, 248, 255) },
	},
	-- Îles célestes : soleil bas et doré, marbre chaud, mer de nuages pêche
	SkyIslands = {
		front = "rbxassetid://91771064736443",
		back = "rbxassetid://75655936597454",
		left = "rbxassetid://72568311936015",
		right = "rbxassetid://103191491633548",
		up = "rbxassetid://89100824654449",
		down = "rbxassetid://123688727968107",
		celestialBodies = false, -- soleil peint dans l'image, au même endroit que celui de la place
		light = {
			brightness = 3,
			outdoorAmbient = Color3.fromRGB(148, 118, 112), -- le marbre à l'ombre reste chaud
			environmentDiffuse = 0.35,
			sunTint = Color3.fromRGB(56, 36, 8),
		},
		haze = {
			density = 0.24,
			offset = 0.15,
			haze = 1,
			glare = 0.4,
			color = Color3.fromRGB(255, 214, 160),
			decay = Color3.fromRGB(224, 150, 150),
		},
		grade = { saturation = 0.14, contrast = 0.06, brightness = 0, tint = Color3.fromRGB(255, 248, 236) },
	},
	-- Dimension mystérieuse (dossier ForgottenDimension) : néant violet, lueurs magenta
	ForgottenDimension = {
		front = "rbxassetid://122470452046514",
		back = "rbxassetid://89184963720049",
		left = "rbxassetid://83204066895731",
		right = "rbxassetid://77089192662686",
		up = "rbxassetid://86885486067027",
		down = "rbxassetid://102101762383183",
		celestialBodies = false,
		light = {
			brightness = 2.4,
			outdoorAmbient = Color3.fromRGB(180, 154, 208),
			environmentDiffuse = 0.5,
			sunTint = Color3.fromRGB(28, 10, 40),
		},
		haze = {
			density = 0.29,
			offset = 0.05,
			haze = 1.3,
			glare = 0,
			color = Color3.fromRGB(122, 66, 148),
			decay = Color3.fromRGB(48, 28, 84),
		},
		grade = { saturation = 0.1, contrast = 0, brightness = 0.03, tint = Color3.fromRGB(248, 240, 255) },
	},
}

local SkyConfig = {
	WORLDS = table.freeze(WORLDS),
	-- Hub, bases et mondes sans ciel propre : grand jour, nuages voxel blancs
	DEFAULT = {
		front = "rbxassetid://76418015076999",
		back = "rbxassetid://102856436104590",
		left = "rbxassetid://102169108642336",
		right = "rbxassetid://134658482286255",
		up = "rbxassetid://74002874696376",
		down = "rbxassetid://103577129027660",
		celestialBodies = true,
	} :: SkyDef,
	LIGHT_FADE = 1.5, -- s pour passer d'une lumière (et d'une brume) à l'autre
	CHECK_INTERVAL = 0.5, -- s entre deux vérifications de la position
	ENTER_MARGIN = 40, -- studs autour d'une île : le ciel du monde commence là
	EXIT_MARGIN = 80, -- et ne finit que là (évite les allers-retours au bord)
}

return table.freeze(SkyConfig)
