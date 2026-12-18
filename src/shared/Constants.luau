--!strict
-- Constantes partagées entre serveur et client (ReplicatedStorage.Shared.Constants).
-- Ne jamais y mettre de secret : tout ce qui est dans ReplicatedStorage est lisible par le client.

local Constants = {
	GAME_NAME = "Hook Hunters",

	-- Tags CollectionService
	TAGS = table.freeze({
		-- Toute cible que le grappin peut accrocher (mannequins de test, puis monstres à l'étape 4).
		-- Le Model tagué doit avoir un PrimaryPart.
		GRABBABLE = "Grabbable",
	}),

	-- Noms des attributs répliqués sur l'objet Player (écrits uniquement par le serveur).
	ATTRIBUTES = table.freeze({
		STAMINA = "Stamina",
		IS_SPRINTING = "IsSprinting",
		IS_EXHAUSTED = "IsExhausted",
		IS_CAPTURING = "IsCapturing", -- vrai pendant un mini-jeu de capture (le joueur est immobilisé)
	}),

	-- Attributs des cibles attrapables (Model tagué Grabbable)
	TARGET_ATTRIBUTES = table.freeze({
		DISPLAY_NAME = "DisplayName", -- string : nom affiché
		RARITY = "Rarity", -- string : identifiant de RarityConfig (Common, Rare…)
		IS_HOOKED = "IsHooked", -- boolean (écrit par le serveur) : la cible doit s'immobiliser
	}),
}

return table.freeze(Constants)
