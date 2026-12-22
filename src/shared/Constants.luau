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
		-- Comptoir d'une boutique de la map (attributs ShopId, Wing) : invite qui ouvre la fenêtre de la boutique
		SHOP_COUNTER = "ShopCounter",
		-- Décor de la map faite à la main (Workspace.Map), animé localement par HubDecorController
		DECOR_SPIN = "DecorSpin", -- Model qui tourne (SpinSpeed °/s) et flotte (BobHeight, BobSpeed) autour de son pivot
		SUMMON_CIRCLE = "SummonCircle", -- cercle d'invocation : lumière et particules quand on s'en approche (Radius)
		GRAPPLE_DISPLAY = "GrappleDisplay", -- grappin exposé (attributs DisplayGrapple, DisplayScale) : stats à l'approche
		EQUIPPED_GRAPPLE_SHOWCASE = "EquippedGrappleShowcase", -- vitrine où le client pose son grappin équipé (Scale)
		DECOR_PISTON = "DecorPiston", -- Model qui descend et remonte (Stroke, Period) ; FlashTarget s'éclaire au coup
		UPGRADE_SPARK_POINT = "UpgradeSparkPoint", -- pièce dont le ParticleEmitter crache après une amélioration
		MARQUEE_LIGHTS = "MarqueeLights", -- Model d'ampoules (attribut Order) qui s'allument en vague (Speed)
		STYLE_PREVIEW = "StylePreview", -- point de la cabine d'essayage : aperçu local des styles de corde
		PULSE_LIGHT = "DecorPulseLight", -- pièce dont la lumière pulse (MinBrightness, MaxBrightness, Period)
		CONFETTI_ZONE = "ConfettiZone", -- volume invisible : entrer dedans lance une gerbe de confettis (Burst)
		WAVING_NPC = "WavingNpc", -- PNJ en blocs (ArmR / HandR, visage = Decal de Head) qui salue à l'approche
		FIREWORK_LAUNCHER = "FireworkLauncher", -- pièce d'où partent des feux d'artifice locaux (Interval, Height)
		-- Dalle du quartier des portails (attribut WorldId) : s'allume quand on est devant l'arche de ce monde
		PORTAL_GLOW_TILE = "PortalGlowTile",
		PORTAL_PAD = "PortalPad", -- esplanade devant une arche du hub (enfant de l'arche, qui porte WorldId)
		-- Panneau de classement de la map (SurfaceGui avec Row1…Row5) ; attribut Stat = "coins", "captures" ou "streak"
		LEADERBOARD_PANEL = "LeaderboardPanel",
		-- Repères des mondes posés dans la map (attribut WorldId = ZoneConfig.world.folder) :
		PORTAL_MEMBRANE = "PortalMembrane", -- surface d'une arche du hub (prompt « Voyager »)
		WORLD_ENTRY = "WorldEntry", -- dalle d'arrivée d'un monde
		WORLD_RETURN_PORTAL = "WorldReturnPortal", -- portail de retour au hub, sur le monde
		SECRET_ZONE = "SecretZone", -- volume invisible d'une zone secrète (attribut SecretId, voir ZoneConfig)
		-- Champ de bataille (Workspace.Map.BattleArena.LaneN, attribut Lane sur le Model de la voie ; Slot sur LaneSlot)
		LANE_BASE = "LaneBase",
		LANE_DEFENSE_LINE = "LaneDefenseLine",
		LANE_SLOT = "LaneSlot",
		LANE_ENEMY_SPAWN = "LaneEnemySpawn",
		-- Entrée d'un mode du champ de bataille dans le hub (attribut Mode = "Campaign" | "Infinite") : le serveur y
		-- pose l'invite « Rejoindre » ; une BasePart (zone d'accès) ou un Model (sa PrimaryPart)
		BATTLE_ENTRANCE = "BattleModeEntrance",
	}),

	-- Attribut des ProximityPrompt du camp : ce que fait le prompt ("Portal", "Return", "Soon", "Gacha", "Bestiary")
	LOBBY_ACTION = "LobbyAction",
	-- Attribut des ProximityPrompt du champ de bataille : "Join" (entrée d'un mode dans le hub) ou "Slot" (emplacement) ;
	-- le prompt porte aussi Lane et Slot
	BATTLE_ACTION = "BattleAction",

	-- Noms des attributs répliqués sur l'objet Player (écrits uniquement par le serveur).
	ATTRIBUTES = table.freeze({
		STAMINA = "Stamina",
		IS_SPRINTING = "IsSprinting",
		IS_EXHAUSTED = "IsExhausted",
		IS_CAPTURING = "IsCapturing", -- vrai pendant un mini-jeu de capture (le joueur est immobilisé)
		COINS = "Coins", -- number : solde de pièces
		TOTAL_CAPTURES = "TotalCaptures", -- number : captures totales (îles à débloquer, voir REQUIRED_CAPTURES)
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
		REQUIRED_CAPTURES = "RequiredCaptures", -- number? : captures totales nécessaires pour accrocher ce monstre
		BLINK_FROM = "BlinkFrom", -- Vector3 : point de départ de la dernière téléportation (effet visuel)
	}),
}

return table.freeze(Constants)
