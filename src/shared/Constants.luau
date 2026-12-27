--!strict
-- Constantes partagées entre serveur et client (ReplicatedStorage.Shared.Constants).
-- Ne jamais y mettre de secret : tout ce qui est dans ReplicatedStorage est lisible par le client.

local Constants = {
	GAME_NAME = "Hook Hunters",
	-- Dossier de ReplicatedStorage : un modèle immobile par grappin, pour les aperçus 3D des fenêtres
	GRAPPLE_PREVIEWS = "GrapplePreviews",
	-- Dossier de ReplicatedStorage : modèles immobiles des monstres en maillages (aperçus 3D des fenêtres)
	MONSTER_PREVIEWS = "MonsterPreviews",
	-- Attribut de ReplicatedStorage : vrai quand le serveur a publié tous ses modèles 3D (World/ModelPublisher)
	MODELS_READY = "ModelsReady",
	PREVIEW_PIVOT = "Pivot", -- articulation d'une pièce d'aperçu animée (Effects/IdlePoser)

	-- Tags CollectionService
	TAGS = table.freeze({
		ICON_TEXT = "IconText", -- TextLabel du monde dont les « :nom: » deviennent des icônes (UI/IconText)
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
		-- Point où le client pose un modèle publié (PreviewFolder, PreviewModel, PreviewHeight, PriceSign) : stand de la Boutique
		MODEL_SHOWCASE = "ModelShowcase",
		STYLE_PREVIEW = "StylePreview", -- point de la cabine d'essayage : aperçu local des styles de corde
		DECOR_SWAY = "DecorSway", -- balancement au vent autour du pivot (SwayAngle en °, SwaySpeed en tours/s)
		TITAN_EYE = "TitanEye", -- œil de la tortue géante du hub : suit le joueur du regard (PupilRange, LidHeight)
		ENERGY_LINE = "EnergyLine", -- câble lumineux : une impulsion le parcourt (enfants attribut Order ; Speed en morceaux/s)
		PULSE_LIGHT = "DecorPulseLight", -- pièce dont la lumière pulse (MinBrightness, MaxBrightness, Period)
		CONFETTI_ZONE = "ConfettiZone", -- volume invisible : entrer dedans lance une gerbe de confettis (Burst)
		WAVING_NPC = "WavingNpc", -- PNJ en blocs (ArmR / HandR, visage = Decal de Head) qui salue à l'approche
		FIREWORK_LAUNCHER = "FireworkLauncher", -- pièce d'où partent des feux d'artifice locaux (Interval, Height)
		-- Dalle du quartier des portails (attribut WorldId) : s'allume quand on est devant l'arche de ce monde
		PORTAL_GLOW_TILE = "PortalGlowTile",
		PORTAL_PAD = "PortalPad", -- esplanade devant une arche du hub (enfant de l'arche, qui porte WorldId)
		-- Panneau de classement de la map (SurfaceGui avec Row1…Row5) ; attribut Stat = "coins", "captures" ou "streak"
		LEADERBOARD_PANEL = "LeaderboardPanel",
		-- Place du podium (attribut Rank 1 à 3) ; le serveur y écrit PodiumUserId, le client y pose l'avatar
		PODIUM_SPOT = "PodiumSpot",
		-- Repères des mondes posés dans la map (attribut WorldId = ZoneConfig.world.folder) :
		PORTAL_MEMBRANE = "PortalMembrane", -- surface d'une arche du hub (prompt « Voyager »)
		WORLD_ENTRY = "WorldEntry", -- dalle d'arrivée d'un monde
		WORLD_RETURN_PORTAL = "WorldReturnPortal", -- portail de retour au hub, sur le monde
		SECRET_ZONE = "SecretZone", -- volume invisible d'une zone secrète (attribut SecretId, voir ZoneConfig)
		-- Parcours entre le hub et un monde (tools/studio/build_parkour.luau) :
		PARKOUR_CHECKPOINT = "ParkourCheckpoint", -- volume invisible (attributs WorldId, Index : 0 = départ, dernier = arrivée)
		ZONE_UNLOCK_BUTTON = "ZoneUnlockButton", -- borne de déblocage à l'entrée d'un parcours (attribut ZoneId)
		PARKOUR_BOUNCE = "ParkourBounce", -- champignon rebondissant (attribut Power), géré par ParkourController
		PARKOUR_CRUMBLE = "ParkourCrumble", -- dalle qui tombe (attributs Delay, Respawn), gérée par ParkourController
		PARKOUR_GEYSER = "ParkourGeyser", -- dalle qui lance le joueur par intermittence (attributs Power, Period, Active, Offset)
		PARKOUR_LAVA = "ParkourLava", -- lave brûlante : mare, ou rideau intermittent si Period (client Effects/ParkourHazards)
		PARKOUR_CLOUD = "ParkourCloud", -- nuage mobile (attributs Sway, Period, Offset), client Effects/ParkourPlatforms
		PARKOUR_WIND = "ParkourWind", -- volume de vent (attributs Speed, Period, Active, Offset)
		PARKOUR_ICE = "ParkourIce", -- plaque de glace : le joueur y garde son élan
		PARKOUR_PHASE = "ParkourPhase", -- dalle qui disparaît par intermittence (attributs Period, Active, Offset)
		-- Champ de bataille (Workspace.Map.BattleArena.LaneN, attribut Lane sur le Model de la voie ; Slot sur LaneSlot)
		LANE_BASE = "LaneBase",
		LANE_DEFENSE_LINE = "LaneDefenseLine",
		LANE_SLOT = "LaneSlot",
		LANE_ENEMY_SPAWN = "LaneEnemySpawn",
		BATTLE_ENEMY = "BattleEnemy", -- ennemi ou boss (attributs ENEMY_ATTRIBUTES) : fiche au survol, slimes animés
		BATTLE_DEFENDER = "BattleDefender", -- monstre posé (attributs du monstre + DEFENDER_LEVEL) : fiche au survol
	}),

	-- Attribut des ProximityPrompt du camp : ce que fait le prompt ("Portal", "Unlock", "Return", "Soon", "Gacha", "Bestiary")
	LOBBY_ACTION = "LobbyAction",
	-- Attribut des ProximityPrompt du champ de bataille : "Slot" (emplacement) ;
	-- le prompt porte aussi Lane et Slot
	BATTLE_ACTION = "BattleAction",

	-- Noms des attributs répliqués sur l'objet Player (écrits uniquement par le serveur).
	ATTRIBUTES = table.freeze({
		STAMINA = "Stamina",
		IS_SPRINTING = "IsSprinting",
		IS_EXHAUSTED = "IsExhausted",
		IS_CAPTURING = "IsCapturing", -- vrai pendant un mini-jeu de capture (le joueur est immobilisé)
		COINS = "Coins", -- number : solde de pièces
		STARS = "Stars", -- number : solde d'Étoiles (compteur du HUD)
		BEST_WAVE = "BestWave", -- number : meilleure vague de Campagne validée (îles à débloquer, voir REQUIRED_WAVE)
		FRIEND_COUNT = "FriendCount", -- number : amis Roblox présents sur ce serveur (bonus de capture)
		TUTORIAL_DONE = "TutorialDone", -- boolean : tutoriel de capture déjà vu (sauvegardé)
		DATA_LOADED = "DataLoaded", -- boolean : données du joueur chargées
		EQUIPPED_GRAPPLE = "EquippedGrapple", -- string : identifiant du grappin équipé (GrappleConfig)
		GRAPPLE_LEVEL = "GrappleLevel", -- number : niveau d'amélioration du grappin équipé
		IN_LOBBY = "InLobby", -- boolean : le joueur est dans le camp (zone sûre, grappin rangé)
		EQUIPPED_PET = "EquippedPet", -- string : familier actif (PetConfig), "" = aucun, visible par tous
		PET_BOND_LEVEL = "PetBondLevel", -- number : niveau de lien du familier actif (1 à 10), visible par tous
		EQUIPPED_MOUNT = "EquippedMount", -- string : monture choisie (MountConfig), "" = aucune
		RIDING_MOUNT = "RidingMount", -- string : monture sur laquelle le joueur se trouve en ce moment, "" = à pied
		EQUIPPED_SKIN = "EquippedSkin", -- string : skin de grappin (SkinConfig), "" = modèle du grappin, visible par tous
		EQUIPPED_STYLE = "EquippedStyle", -- string : style de corde cosmétique ("" = aucun), visible par tous
	}),

	-- Attribut d'un monstre posé (Model tagué BattleDefender) : niveau de l'espèce
	DEFENDER_LEVEL = "DefenderLevel",
	VANISHING = "Vanishing", -- monstre sauvage arrivé en fin de vie : éclat côté client, puis supprimé
	DEFENDER_RANK = "DefenderRank", -- rang de zone (ZonePower) : multiplie ses dégâts
	-- Monstre payant seulement : ses stats dépendent des autres monstres de son propriétaire, le serveur les écrit
	DEFENDER_STATS = table.freeze({
		DAMAGE = "DefenderDamage",
		RANGE = "DefenderRange",
		COOLDOWN = "DefenderCooldown",
	}),

	-- Attributs des ennemis du champ de bataille (Model tagué BattleEnemy), écrits par le serveur
	ENEMY_ATTRIBUTES = table.freeze({
		KIND = "EnemyKind", -- string : type (BattleConfig.ENEMY_KINDS) ou famille du boss (BossConfig)
		SIZE = "EnemySize", -- number : largeur en studs
		CHAMPION = "Champion", -- boolean : ennemi renforcé du mode Infini
		ABILITY_ACTIVE = "AbilityActive", -- boolean : capacité à durée en cours (ruée, armure, cour royale)
		PULSE = "Pulse", -- number : compteur de capacités instantanées (onde de vie, sbires, absorption)
		HP = "Hp", -- number : PV actuels (arrondis au-dessus)
		MAX_HP = "MaxHp",
		SPEED = "Speed", -- number : studs/s, hors capacité
		ARMOR = "Armor", -- number : part des dégâts ignorée (0..1), hors capacité
		DAMAGE = "Damage", -- number : PV retirés à la base s'il l'atteint
		POISONED = "Poisoned", -- boolean, sur la base (LaneBase) : poison en cours
	}),

	SHIELD_PART = "ShieldPart", -- boolean, pièce du bouclier d'un ennemi (capacité Block) : masquée quand il se brise

	-- Attributs des cibles attrapables (Model tagué Grabbable)
	TARGET_ATTRIBUTES = table.freeze({
		DISPLAY_NAME = "DisplayName", -- string : nom affiché
		RARITY = "Rarity", -- string : identifiant de RarityConfig (Common, Rare…)
		IS_HOOKED = "IsHooked", -- boolean (écrit par le serveur) : la cible doit s'immobiliser
		MONSTER_ID = "MonsterId", -- string : identifiant de MonsterConfig
		MUTATION = "Mutation", -- string : mutation du monstre (MutationConfig), absent = monstre normal
		ZONE_ID = "ZoneId", -- string : zone du monstre (ZoneConfig)
		REQUIRED_WAVE = "RequiredWave", -- number? : vague de Campagne à avoir validée pour accrocher ce monstre
		XP_MULTIPLIER = "XpMultiplier", -- number : multiplie l'EXP de monstre de la capture (palier de l'île)
		BLINK_FROM = "BlinkFrom", -- Vector3 : point de départ de la dernière téléportation (effet visuel)
		ESCAPE = "Escape", -- string? : méthode de fuite en cours (EscapeConfig.Pose), absent = aucune
	}),
}

return table.freeze(Constants)
