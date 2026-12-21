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
	| "CaptureInput" -- client -> serveur : ("Click") ou ("Qte", promptId: number, keyIndex: number)
	| "CaptureEvent" -- serveur -> joueur : (kind: CaptureEventKind, ...)
	| "DebugTune" -- client -> serveur, STUDIO UNIQUEMENT : (rarity: string, field: string, value: number)
	| "CurrencyEvent" -- serveur -> joueur : ("Gained" | "Spent", amount: number, reason: string, total: number)
	| "ProgressUpdated" -- serveur -> joueur : (section: "Inventory" | "Bestiary" | "Zones", state: table) état complet
	| "ProgressEvent" -- serveur -> joueur : (kind: string, ...) notifications (Discovered, Upgraded, ZoneUnlocked…)
	| "RequestEquipGrapple" -- client -> serveur : (grappleId: string)
	| "RequestUpgradeGrapple" -- client -> serveur : (grappleId: string)
	| "RequestGachaPull" -- client -> serveur : (bannerId: string, count: 1 | 10, free: boolean)
	| "RequestFragmentExchange" -- client -> serveur : (grappleId: string)
	| "GachaResult" -- serveur -> joueur : (results: { { id: string, isNew: boolean, fragments: number } })
	| "RequestPremiumPull" -- client -> serveur : (bannerId: string, count: 1 | 10) payé en Étoiles
	| "RequestStyleBuy" -- client -> serveur : (styleId: string) achat direct, sans hasard
	| "RequestEquipStyle" -- client -> serveur : (styleId: string) "" = aucun style
	| "PremiumResult" -- serveur -> joueur : (results: { { id: string, isNew: boolean, refund: number } })
	| "RequestSaveSetting" -- client -> serveur : (key: string, value: number | string | boolean)
	| "DebugGrant" -- client -> serveur, STUDIO UNIQUEMENT : (action: string, argument: string?) outils de test
	| "RequestBattleAction" -- client -> serveur : ("Place", slot, monsterId) | ("Remove", slot) | ("Start") | ("Leave")
	| "BattleUpdated" -- serveur -> joueur : (state: BattleState) état complet de sa voie

-- UnreliableRemoteEvents (messages fréquents, perte acceptable : seul le dernier compte)
export type UnreliableEventName =
	"CaptureSnapshot" -- serveur -> joueur : (snapshot: CaptureSnapshot)
	| "BattleShot" -- serveur -> clients : (from: Vector3, to: Vector3, rarity: string) coup d'un monstre posé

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
	| "Ended" -- (result: "Captured" | "Escaped" | "Cancelled", displayName: string, rarity: string, streak: number)

export type CaptureStartInfo = {
	displayName: string,
	rarity: string,
	gauge: number,
	maxDuration: number,
	streak: number, -- captures réussies d'affilée avant celle-ci
}

export type QtePrompt = {
	id: number,
	keyIndex: number, -- index dans CaptureConfig.QTE_KEYS
	x: number, -- position de la bulle à l'écran (0..1)
	y: number,
	window: number, -- secondes pour répondre
	index: number, -- numéro de la touche dans ce QTE (1..count)
	count: number,
	final: boolean, -- true = QTE final (jauge pleine)
}

-- État de la voie d'un joueur au champ de bataille ("BattleUpdated"). lane = 0 : le joueur n'a pas de voie.
export type BattleState = {
	lane: number,
	wave: number, -- dernière vague lancée (0 = aucune)
	running: boolean, -- une vague est en cours
	baseHp: number,
	maxHp: number,
	enemiesLeft: number, -- ennemis de la vague en cours pas encore tués ni passés
	slots: { string }, -- espèce posée par emplacement ("" = libre)
	owned: { string }, -- espèces capturées, posables
	bestWave: number,
}

export type CaptureSnapshot = {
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
	"RequestGachaPull",
	"RequestFragmentExchange",
	"GachaResult",
	"RequestPremiumPull",
	"RequestStyleBuy",
	"RequestEquipStyle",
	"PremiumResult",
	"RequestSaveSetting",
	"DebugGrant",
	"RequestBattleAction",
	"BattleUpdated",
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
