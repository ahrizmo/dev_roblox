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
		MONSTER = "Monster", -- monstre géré par MonsterService (animé par MonsterVisualsController)
		ZONE_BARRIER = "ZoneBarrier", -- mur d'une zone verrouillée (attribut ZoneId ; rendu traversable localement)
		LOBBY_PORTAL = "LobbyPortal", -- portail du camp vers une zone (attribut ZoneId ; panneau mis à jour localement)
	}),

	-- Attribut des ProximityPrompt du camp : ce que fait le prompt ("Portal", "Return", "Gacha")
	LOBBY_ACTION = "LobbyAction",

	-- Noms des attributs répliqués sur l'objet Player (écrits uniquement par le serveur).
	ATTRIBUTES = table.freeze({
		STAMINA = "Stamina",
		IS_SPRINTING = "IsSprinting",
		IS_EXHAUSTED = "IsExhausted",
		IS_CAPTURING = "IsCapturing", -- vrai pendant un mini-jeu de capture (le joueur est immobilisé)
		COINS = "Coins", -- number : solde de pièces
		TUTORIAL_DONE = "TutorialDone", -- boolean : tutoriel de capture déjà vu (sauvegardé)
		DATA_LOADED = "DataLoaded", -- boolean : données du joueur chargées
		EQUIPPED_GRAPPLE = "EquippedGrapple", -- string : identifiant du grappin équipé (GrappleConfig)
		GRAPPLE_LEVEL = "GrappleLevel", -- number : niveau d'amélioration du grappin équipé
		IN_LOBBY = "InLobby", -- boolean : le joueur est dans le camp (zone sûre, grappin rangé)
		EQUIPPED_STYLE = "EquippedStyle", -- string : style de corde cosmétique ("" = aucun), visible par tous
	}),

	-- Attributs des cibles attrapables (Model tagué Grabbable)
	TARGET_ATTRIBUTES = table.freeze({
		DISPLAY_NAME = "DisplayName", -- string : nom affiché
		RARITY = "Rarity", -- string : identifiant de RarityConfig (Common, Rare…)
		IS_HOOKED = "IsHooked", -- boolean (écrit par le serveur) : la cible doit s'immobiliser
		MONSTER_ID = "MonsterId", -- string : identifiant de MonsterConfig
		ZONE_ID = "ZoneId", -- string : zone du monstre (ZoneConfig)
		BLINK_FROM = "BlinkFrom", -- Vector3 : point de départ de la dernière téléportation (effet visuel)
	}),
}

return table.freeze(Constants)
