--!strict
-- Types partagés entre serveur et client (ReplicatedStorage.Shared.Types).

-- Entrée du bestiaire d'un monstre capturé au moins une fois
export type BestiaryEntry = {
	count: number, -- nombre de captures
	firstCapturedAt: number, -- os.time() de la première capture
}

-- Grappin possédé (étape 6)
export type OwnedGrapple = {
	level: number, -- niveau d'amélioration (1 = de base)
}

export type CampaignStats = {
	wave: number, -- vague à jouer (>= 1)
	bossesDefeated: number,
	coinsEarned: number,
	milestonesPaid: number, -- plus haut palier de vagues déjà récompensé (prime unique)
}

export type InfiniteStats = {
	bestTime: number, -- secondes
	bestKills: number,
	bestBosses: number,
	bestLevel: number,
	starMilestones: number, -- paliers de niveau déjà payés en Étoiles
	totalKills: number,
	totalBosses: number,
	coinsEarned: number,
	runs: number,
}

-- Données sauvegardées d'un joueur (DataStore). Ajouter un champ = l'ajouter aussi au modèle de DataService
-- (les profils existants le reçoivent automatiquement au chargement) ; changer un format = migration (version).
export type PlayerData = {
	version: number,
	coins: number,
	totalCaptures: number,
	bestStreak: number,
	tutorialDone: boolean,
	guideStep: number, -- objectifs du tutoriel guidé déjà terminés (GuideConfig.STEPS)
	sideQuests: { [string]: boolean }, -- quêtes annexes terminées (GuideConfig.SIDE_QUESTS)
	bestiary: { [string]: BestiaryEntry }, -- clé : identifiant de MonsterConfig
	-- Étape 6
	grapples: { [string]: OwnedGrapple }, -- clé : identifiant de GrappleConfig
	equippedGrapple: string,
	unlockedZones: { [string]: boolean },
	claimedCollections: { [string]: boolean }, -- récompenses de bestiaire complet déjà reçues (par zone)
	-- Étape 7
	gachaPity: { [string]: number }, -- tirages depuis le dernier objet de haute rareté, par bannière
	freeSpinAt: number, -- plus utilisé depuis le 26/12/2026 (ancien tirage gratuit quotidien)
	-- Familiers (PetConfig) : possédés, et familier actif ("" = aucun)
	pets: { [string]: boolean },
	equippedPet: string,
	eggGauge: number, -- points de la jauge d'œuf (EggGauge)
	starFarmAt: number, -- rythme des Étoiles de capture (StarFarm), en temps Unix
	freeEggs: number, -- œufs de familier gagnés par les captures, pas encore ouverts
	petBonds: { [string]: number }, -- points de lien d'affection, par familier (PetLogic.bondLevel)
	-- Montures (MountConfig) : possédées, et monture choisie ("" = aucune)
	mounts: { [string]: boolean },
	equippedMount: string,
	-- Étape 8 (Premium, cosmétique uniquement)
	stars: number, -- Étoiles (achetées en Robux, ou gagnées par les succès et le coffre de la semaine)
	styles: { [string]: boolean }, -- styles de corde possédés (PremiumConfig.STYLES)
	equippedStyle: string, -- "" = style du grappin
	grappleSkins: { [string]: boolean }, -- skins de grappin possédés (SkinConfig)
	equippedSkin: string, -- "" = modèle du grappin équipé
	paidMonsters: { [string]: boolean }, -- monstres exclusifs possédés (payant, calendrier de connexion), à part du Bestiaire
	premiumPity: { [string]: number }, -- plus utilisé depuis le coffre sans doublon (26/12/2026)
	processedReceipts: { [string]: number }, -- PurchaseId -> os.time() : reçus déjà accordés (idempotence)
	-- Chantier « Map » : zones secrètes des mondes découvertes (ZoneConfig.world.secrets ; id -> os.time())
	secretsFound: { [string]: number },
	-- Parcours terminés (ParkourService ; id de zone -> os.time()) : prime versée, portail du hub ouvert
	parkoursDone: { [string]: number },
	-- Champ de bataille : meilleure vague de campagne validée (BattleService)
	bestWave: number,
	-- Base individuelle : niveau (1 à BaseConfig.MAX_LEVEL) et monstres posés (numéro du socle en texte -> espèce)
	baseLevel: number,
	basePlacements: { [string]: string },
	monsterLevels: { [string]: number }, -- espèce -> niveau sur le champ de bataille (absent = 1)
	speciesXp: { [string]: number }, -- espèce -> EXP gagnée dans son niveau en cours (absent = 0)
	monsterXp: number, -- ancienne réserve commune d'EXP, versée aux monstres posés à la prochaine capture
	-- Mutations capturées (espèce -> mutation -> nombre) et mutation active choisie (espèce -> mutation)
	mutations: { [string]: { [string]: number } },
	activeMutations: { [string]: string },
	-- Champ de bataille, mode Campagne (vague en cours = reprise après une déconnexion ; repart à 1 après une défaite)
	campaign: CampaignStats,
	-- Champ de bataille, mode Infini (records et statistiques de farming)
	infinite: InfiniteStats,
	-- Missions du jour et de la semaine (MissionService ; day = numéro du jour ou de la semaine, liste tirée par le serveur)
	missions: { day: number, list: { { id: string, progress: number, claimed: boolean } }, bonusClaimed: boolean },
	weeklyMissions: { day: number, list: { { id: string, progress: number, claimed: boolean } }, bonusClaimed: boolean },
	dailyReward: { claimed: number, day: number }, -- calendrier de connexion : récompenses reçues, dernier jour UTC réclamé
	thanksGift: boolean, -- cadeau de remerciement déjà reçu (ThanksService)
	achievements: { [string]: number }, -- succès (AchievementConfig) -> paliers déjà réclamés
	-- Étape 10 : réglages (SettingsConfig.Settings)
	settings: {
		musicVolume: number,
		sfxVolume: number,
		effects: string,
		showNames: boolean,
		autoRetry: boolean, -- Campagne relancée toute seule après une défaite
		cameraShake: boolean,
		touchSize: string,
		leftHanded: boolean,
		petSignals: boolean,
		vibration: boolean,
	},
}

return nil
