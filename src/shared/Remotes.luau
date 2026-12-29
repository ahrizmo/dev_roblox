--!strict
-- Déclaration centralisée des remotes (ReplicatedStorage.Shared.Remotes).
-- Le serveur les crée au démarrage via Remotes.setup() ; le client les récupère via
-- Remotes.getEvent() / Remotes.getUnreliableEvent().
-- Ajouter un remote = ajouter son nom au type ET à la liste correspondante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

-- RemoteEvents fiables (messages importants : ils arrivent toujours, dans l'ordre)
export type EventName =
	"RequestSprint" -- client -> serveur : (wantsSprint: boolean)
	| "RequestGrappleFire" -- client -> serveur : (aimPoint: Vector3, target: Model?)
	| "GrappleEvent" -- serveur -> clients : (kind: GrappleEventKind, shooter: Player, ...)
	| "CaptureInput" -- client -> serveur : ("Click") ou ("Qte", promptId: number, keyIndex: number) ou ("QteShown", promptId: number)
	| "CaptureEvent" -- serveur -> joueur : (kind: CaptureEventKind, ...)
	| "DebugTune" -- client -> serveur, STUDIO UNIQUEMENT : (rarity: string, field: string, value: number)
	| "CurrencyEvent" -- serveur -> joueur : ("Gained" | "Spent", amount: number, reason: string, total: number)
	| "ProgressUpdated" -- serveur -> joueur : (section: "Inventory" | "Bestiary" | "Mutations" | "Zones"…, state) état complet
	| "ProgressEvent" -- serveur -> joueur : (kind: string, ...) notifications (Discovered, Upgraded, ZoneUnlocked, SecretSpawned, Notice : texte, bruitage facultatif, PurchaseThanks : texte, étoiles…)
	| "RequestEquipGrapple" -- client -> serveur : (grappleId: string)
	| "RequestUpgradeGrapple" -- client -> serveur : (grappleId: string)
	| "RequestGrappleBuy" -- client -> serveur : (grappleId: string) achat en pièces, sans hasard
	| "RequestGachaPull" -- client -> serveur : (bannerId: string, count: 1 | 10, payment: "Egg" | "Stars")
	| "RequestEquipPet" -- client -> serveur : (petId: string) "" = ranger le familier
	| "PetSense" -- serveur -> joueur : (signal: PetSignal?) cible signalée par le familier actif, nil = plus rien
	| "RequestEquipMount" -- client -> serveur : (mountId: string) "" = aucune monture
	| "RequestRide" -- client -> serveur : (wants: boolean) monter / descendre
	| "GachaResult" -- serveur -> joueur : (results: { { id: string, isNew: boolean, bond: number } })
	| "RequestPremiumPull" -- client -> serveur : (bannerId: string, prix affiché: number) coffre payé en Étoiles
	| "RequestStyleBuy" -- client -> serveur : (styleId: string, price: number affiché) achat direct, sans hasard
	| "RequestEquipStyle" -- client -> serveur : (styleId: string) "" = aucun style
	| "RequestSkinBuy" -- client -> serveur : (skinId: string, price: number affiché) achat direct, sans hasard
	| "RequestMonsterBuy" -- client -> serveur : (monsterId: string, price: number affiché) monstre payant, sans hasard
	| "RequestEquipSkin" -- client -> serveur : (skinId: string) "" = modèle du grappin
	| "PremiumResult" -- serveur -> joueur : (results: { { id: string } }) toujours nouveaux
	| "RequestSaveSetting" -- client -> serveur : (key: string, value: number | string | boolean)
	| "DebugGrant" -- client -> serveur, STUDIO UNIQUEMENT : (action: string, argument: string?) outils de test
	| "RequestBattleAction" -- client -> serveur : ("Place", slot, monsterId) | ("Remove", slot) | ("Start") | ("Next")
	-- | ("Restart") | ("Leave") | ("BestTeam") | ("Join", "Campaign" | "Infinite")
	| "BattleUpdated" -- serveur -> joueur : (state: BattleState) état complet de sa voie
	| "BattleEvent" -- serveur -> joueur(s) : (kind: string, ...) annonces (BossIncoming, BossSpawned, WaveCleared,
	-- BossDefeated, Defeat, RunOver, CampaignComplete) ; "BaseDestroyed" / "BaseRebuilt" (laneIndex) à tous les clients
	| "RequestMissionClaim" -- client -> serveur : (period: "Daily" | "Weekly", index: number) 1..5 = mission, 0 = coffre
	| "RequestDailyReward" -- client -> serveur : (aucun argument) récompense de connexion du jour
	| "RequestAchievementClaim" -- client -> serveur : (achievementId: string) prochain palier d'un succès
	| "RequestClaimAllQuests" -- client -> serveur : (aucun argument) toutes les récompenses de la fenêtre Quêtes
	| "RequestAdminAction" -- client -> serveur : (kind: string, targetUserId: number?, value: number | string?) admins seulement (AdminRules)
	| "RequestThanksGift" -- client -> serveur : (aucun argument) cadeau de remerciement, une seule fois
	| "RequestBaseUpgrade" -- client -> serveur : () niveau suivant de SA base (le serveur sait laquelle)
	| "RequestReturnToBase" -- client -> serveur : () téléportation devant SA base (le serveur sait laquelle)
	| "RequestReturnToHub" -- client -> serveur : () téléportation au spawn du hub
	| "RequestBaseRelease" -- client -> serveur : () libère SA base (le serveur sait laquelle)
	| "BaseUpdated" -- serveur -> joueur : (state: BaseState) sa base ; open = ouvrir la fenêtre du mécanicien
	| "RequestSetMutation" -- client -> serveur : (monsterId: string, mutationId: string) mutation active, "" = aucune

-- UnreliableRemoteEvents (messages fréquents, perte acceptable : seul le dernier compte)
export type UnreliableEventName =
	"CaptureSnapshot" -- serveur -> joueur : (snapshot: CaptureSnapshot)
	| "BattleShot" -- serveur -> clients : (from: Vector3, to: Vector3, rarity: string, model: Model?, target: Model?, delay: number, combo: number?, beat: number?)
-- coup d'un monstre posé ; delay = secondes avant l'impact, moment où le serveur inflige les dégâts

-- Types d'événements envoyés par "GrappleEvent"
export type GrappleEventKind =
	"Fired" -- (shooter, targetPoint: Vector3, target: Model?, travelTime: number)
	| "Hooked" -- (shooter, target: Model)
	| "Missed" -- (shooter)
	| "Released" -- (shooter) corde coupée ou monstre échappé
	| "Reeled" -- (shooter, target: Model) capture réussie : le monstre est attiré vers le grappin
	| "Rejected" -- (shooter) envoyé seulement au tireur : tir refusé par le serveur

-- Types d'événements envoyés par "CaptureEvent"
export type CaptureEventKind =
	"Started" -- (info: CaptureStartInfo)
	| "QtePrompt" -- (prompt: QtePrompt) nouvelle touche à presser
	| "QteResult" -- (promptId: number, success: boolean)
	| "QtePerfect" -- () QTE de résistance sans erreur : bonus combo
	| "FinalFailed" -- () QTE final raté : la jauge retombe
	| "Ended" -- (result: "Captured" | "Escaped" | "Cancelled", displayName: string, rarity: string, streak: number,
-- perfectStreak: number, weakGrapple: boolean) perfectStreak = captures parfaites d'affilée, 0 = pas parfaite ;
-- weakGrapple = le monstre s'est échappé à cause d'un grappin trop faible

export type CaptureStartInfo = {
	seq: number, -- ordre d'envoi (Modules/MessageOrder)
	displayName: string,
	rarity: string,
	gauge: number,
	maxDuration: number,
	streak: number, -- captures réussies d'affilée avant celle-ci
	level: string, -- difficulté affichée (identifiant de CaptureConfig.DIFFICULTY_LEVELS)
}

export type QtePrompt = {
	seq: number, -- ordre d'envoi (Modules/MessageOrder)
	id: number,
	keyIndex: number, -- index dans CaptureConfig.QTE_KEYS
	x: number, -- position de la bulle à l'écran (0..1)
	y: number,
	window: number, -- secondes pour répondre
	index: number, -- numéro de la touche dans ce QTE (1..count)
	count: number,
	final: boolean, -- true = QTE final (jauge pleine)
}

-- Détail des gains d'une capture ("ProgressEvent", "CaptureGains") : carte affichée par CaptureGainsHud
export type CaptureGains = {
	displayName: string,
	rarity: string,
	mutation: string, -- "" = aucune
	coins: number, -- total reçu, bonus compris
	xp: number,
	streak: number,
	perfectStreak: number,
	friendBonus: number, -- bonus des amis présents (0,1 = +10 %), 0 = aucun
	coinBoost: number, -- Game Pass x2 pièces : 2, sinon 1
	xpBoost: number, -- Game Pass x2 EXP : 2, sinon 1
	newSpecies: boolean, -- première capture de l'espèce
	newMutation: boolean, -- première fois avec cette mutation
	firstCoins: number, -- part de `coins` due à la première capture
	firstXp: number,
	level: number, -- niveau de l'espèce capturée AVANT ce gain
	xpBefore: number, -- son EXP dans ce niveau avant ce gain
	teamXp: number, -- EXP reçue par chaque monstre posé (0 = aucun)
	levelUps: { { name: string, level: number } }, -- monstres posés qui montent de niveau
	eggGauge: number, -- jauge d'œuf après ce gain
	eggsWon: number, -- œufs gratuits gagnés avec cette capture
	starsWon: number, -- Étoiles gagnées avec cette capture (StarFarm)
	nextStarIn: number, -- s avant qu'une capture en rapporte de nouveau
}

-- Boss en cours sur la voie d'un joueur
export type BattleBossState = {
	name: string,
	hp: number,
	maxHp: number,
	ability: string, -- description de sa capacité
	shielded: boolean, -- capacité active (armure, brume, charge)
}

-- Partie en mode Infini
export type InfiniteRunState = {
	elapsed: number, -- secondes de survie
	kills: number,
	bosses: number,
	coins: number, -- pièces gagnées pendant la partie
	level: number, -- niveau de difficulté (1 = vague 1 de la Campagne)
	nextBossIn: number, -- secondes avant le prochain boss
	idle: boolean, -- gains réduits (inactif trop longtemps)
}

-- État de la voie d'un joueur au champ de bataille ("BattleUpdated"). lane = 0 : le joueur n'a pas de voie.
-- phase : "Setup" (pose des monstres) | "Wave" | "Pause" (campagne) | "Running" (infini)
--       | "Destroyed" (base détruite, reconstruction) | "Over" (fin de partie en infini)
-- État de la base du joueur ("BaseUpdated")
export type BaseState = {
	lane: number, -- 0 = aucune base (toutes prises, ou ancienne map)
	level: number,
	maxLevel: number,
	nextCost: number?, -- nil au niveau maximal, ou si la Campagne offre le niveau suivant
	open: boolean?, -- ouvrir la fenêtre du mécanicien
	upgraded: boolean?, -- amélioration réussie (annonce)
	monsters: { MonsterLevelState }?, -- espèces capturées et leur niveau (fenêtre du mécanicien)
}

-- Niveau d'une espèce capturée (fenêtre du mécanicien)
export type MonsterLevelState = {
	id: string,
	level: number,
	xp: number, -- EXP gagnée dans ce niveau
	mutation: string, -- mutation active ("" = aucune), comptée dans les dégâts affichés
	rank: number, -- rang de zone (ZonePower)
	placed: boolean, -- posé sur la base : reçoit une part de chaque capture
}

export type BattleState = {
	lane: number,
	mode: string, -- "" | "Campaign" | "Infinite"
	phase: string,
	wave: number, -- campagne : vague en cours (ou à jouer)
	waveTotal: number, -- campagne : ennemis de la vague (boss compris)
	enemiesLeft: number, -- campagne : ennemis de la vague pas encore éliminés ni passés
	pauseLeft: number, -- campagne : secondes avant la vague suivante
	autoRetry: boolean, -- campagne : relance automatique après une défaite activée
	retrying: boolean, -- campagne : la pause en cours suit une défaite (relance automatique)
	lockedZone: string, -- campagne : monde à débloquer pour aller plus loin ("" = aucun)
	baseHp: number,
	maxHp: number,
	bosses: { BattleBossState }, -- boss en vie (deux au plus : duo du Chaos)
	run: InfiniteRunState?,
	slots: { string }, -- espèce posée par emplacement ("" = libre)
	unlockedSlots: number, -- socles utilisables (niveau de la base ; 0 = aucune base)
	owned: { string }, -- espèces capturées, posables
	levels: { [string]: number }, -- niveau de chaque espèce capturée (absent = 1)
	collections: { [string]: boolean }, -- collections complètes, par zone (rang des monstres : ZonePower)
	mutations: { [string]: string }, -- mutation active de chaque espèce (absent = aucune)
	bestWave: number,
	campaignBosses: number,
	infiniteBest: { time: number, kills: number, bosses: number, level: number, starMilestones: number },
}

-- Cible du familier : la map est chargée par morceaux, le client ne connaît pas toujours le monstre
export type PetSignal = {
	id: number, -- change à chaque nouvelle cible
	position: Vector3,
	icon: string,
	rarity: string, -- "" pour un lieu secret
	mutation: string, -- "" = aucune
}

export type CaptureSnapshot = {
	seq: number, -- ordre d'envoi : un état périmé est ignoré (Modules/MessageOrder)
	gauge: number, -- 0..1
	phase: string, -- "Reel" | "Qte" | "Final"
	timeLeft: number, -- secondes de phase Reel avant que le monstre ne s'échappe
}

local EVENT_NAMES: { EventName } = {
	"RequestSprint",
	"RequestGrappleFire",
	"GrappleEvent",
	"CaptureInput",
	"CaptureEvent",
	"DebugTune",
	"CurrencyEvent",
	"ProgressUpdated",
	"ProgressEvent",
	"RequestEquipGrapple",
	"RequestUpgradeGrapple",
	"RequestGrappleBuy",
	"RequestGachaPull",
	"RequestEquipPet",
	"PetSense",
	"RequestEquipMount",
	"RequestRide",
	"GachaResult",
	"RequestPremiumPull",
	"RequestStyleBuy",
	"RequestEquipStyle",
	"RequestSkinBuy",
	"RequestMonsterBuy",
	"RequestEquipSkin",
	"PremiumResult",
	"RequestSaveSetting",
	"DebugGrant",
	"RequestBattleAction",
	"BattleUpdated",
	"BattleEvent",
	"RequestMissionClaim",
	"RequestDailyReward",
	"RequestAchievementClaim",
	"RequestClaimAllQuests",
	"RequestThanksGift",
	"RequestAdminAction",
	"RequestBaseUpgrade",
	"RequestBaseRelease",
	"RequestReturnToBase",
	"RequestReturnToHub",
	"BaseUpdated",
	"RequestSetMutation",
}

local UNRELIABLE_EVENT_NAMES: { UnreliableEventName } = {
	"CaptureSnapshot",
	"BattleShot",
}

local Remotes = {}

-- Serveur uniquement : crée ReplicatedStorage.Remotes et tous les remotes déclarés.
function Remotes.setup()
	assert(RunService:IsServer(), "Remotes.setup() ne doit être appelé que par le serveur")
	assert(ReplicatedStorage:FindFirstChild(FOLDER_NAME) == nil, "Remotes.setup() appelé deux fois")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in EVENT_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in UNRELIABLE_EVENT_NAMES do
		local remote = Instance.new("UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

local function findRemote(name: string): Instance
	local folder = if RunService:IsServer()
		then ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		else ReplicatedStorage:WaitForChild(FOLDER_NAME)
	assert(folder, "Remotes.setup() n'a pas encore été appelé")

	local remote = if RunService:IsServer() then folder:FindFirstChild(name) else folder:WaitForChild(name)
	assert(remote, `Remote introuvable : {name}`)
	return remote
end

function Remotes.getEvent(name: EventName): RemoteEvent
	local remote = findRemote(name)
	assert(remote:IsA("RemoteEvent"), `{name} n'est pas un RemoteEvent`)
	return remote
end

function Remotes.getUnreliableEvent(name: UnreliableEventName): UnreliableRemoteEvent
	local remote = findRemote(name)
	assert(remote:IsA("UnreliableRemoteEvent"), `{name} n'est pas un UnreliableRemoteEvent`)
	return remote
end

return table.freeze(Remotes)
