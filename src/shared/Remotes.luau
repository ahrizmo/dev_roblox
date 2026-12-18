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
	| "CaptureInput" -- client -> serveur : (isDown: boolean) appui / relâchement pendant le mini-jeu
	| "CaptureEvent" -- serveur -> joueur : (kind: CaptureEventKind, ...)

-- UnreliableRemoteEvents (messages fréquents, perte acceptable : seul le dernier compte)
export type UnreliableEventName = "CaptureSnapshot" -- serveur -> joueur : (snapshot: CaptureSnapshot)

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
	| "Ended" -- (result: "Captured" | "Escaped" | "Cancelled", displayName: string, rarity: string)

export type CaptureStartInfo = {
	displayName: string,
	rarity: string,
	gauge: number,
	maxDuration: number,
	zoneWidth: number,
}

export type CaptureSnapshot = {
	gauge: number, -- 0..1
	phase: string, -- "Reel" | "Struggle"
	zone: number, -- centre de la zone (0..1)
	marker: number, -- position du curseur (0..1)
	timeLeft: number, -- secondes avant que le monstre ne s'échappe
}

local EVENT_NAMES: { EventName } = {
	"RequestSprint",
	"RequestGrappleFire",
	"GrappleEvent",
	"CaptureInput",
	"CaptureEvent",
}

local UNRELIABLE_EVENT_NAMES: { UnreliableEventName } = {
	"CaptureSnapshot",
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
