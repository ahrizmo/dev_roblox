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

-- Données sauvegardées d'un joueur (DataStore). Ajouter un champ = l'ajouter aussi au modèle de DataService
-- (les profils existants le reçoivent automatiquement au chargement) ; changer un format = migration (version).
export type PlayerData = {
	version: number,
	coins: number,
	totalCaptures: number,
	bestStreak: number,
	tutorialDone: boolean,
	bestiary: { [string]: BestiaryEntry }, -- clé : identifiant de MonsterConfig
	-- Étape 6
	grapples: { [string]: OwnedGrapple }, -- clé : identifiant de GrappleConfig
	equippedGrapple: string,
	unlockedZones: { [string]: boolean },
	claimedCollections: { [string]: boolean }, -- récompenses de bestiaire complet déjà reçues (par zone)
	-- Étape 7
	fragments: number,
	gachaPity: { [string]: number }, -- tirages depuis le dernier objet de haute rareté, par bannière
	freeSpinAt: number, -- os.time() à partir duquel le tirage gratuit quotidien est de nouveau disponible
	-- Étape 8 (Premium, cosmétique uniquement)
	stars: number, -- Étoiles (monnaie achetée en Robux)
	styles: { [string]: boolean }, -- styles de corde possédés (PremiumConfig.STYLES)
	equippedStyle: string, -- "" = style du grappin
	premiumPity: { [string]: number }, -- par bannière Premium
	processedReceipts: { [string]: number }, -- PurchaseId -> os.time() : reçus déjà accordés (idempotence)
	-- Chantier « Map » : zones secrètes des mondes découvertes (ZoneConfig.world.secrets ; id -> os.time())
	secretsFound: { [string]: number },
	-- Champ de bataille : meilleure vague réussie (BattleService)
	bestWave: number,
	-- Étape 10 : réglages (SettingsConfig.Settings)
	settings: {
		musicVolume: number,
		sfxVolume: number,
		effects: string,
		showNames: boolean,
	},
}

return nil
