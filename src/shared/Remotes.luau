--!strict
-- Déclaration centralisée des remotes (ReplicatedStorage.Shared.Remotes).
-- Le serveur les crée au démarrage via Remotes.setup() ; le client les récupère via Remotes.getEvent().
-- Ajouter un remote = ajouter son nom au type EventName ET à la liste EVENT_NAMES.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

export type EventName =
	"RequestSprint" -- client -> serveur : (wantsSprint: boolean)
	| "RequestGrappleFire" -- client -> serveur : (aimPoint: Vector3, target: Model?)
	| "GrappleEvent" -- serveur -> clients : (kind: GrappleEventKind, shooter: Player, ...)

-- Types d'événements envoyés par "GrappleEvent"
export type GrappleEventKind =
	"Fired" -- (shooter, targetPoint: Vector3, target: Model?, travelTime: number)
	| "Hooked" -- (shooter, target: Model)
	| "Missed" -- (shooter)
	| "Released" -- (shooter)
	| "Rejected" -- (shooter) envoyé seulement au tireur : tir refusé par le serveur

local EVENT_NAMES: { EventName } = {
	"RequestSprint",
	"RequestGrappleFire",
	"GrappleEvent",
}

local Remotes = {}

-- Serveur uniquement : crée ReplicatedStorage.Remotes et tous les RemoteEvents déclarés.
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
	folder.Parent = ReplicatedStorage
end

function Remotes.getEvent(name: EventName): RemoteEvent
	local folder = if RunService:IsServer()
		then ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		else ReplicatedStorage:WaitForChild(FOLDER_NAME)
	assert(folder, "Remotes.setup() n'a pas encore été appelé")

	local remote = if RunService:IsServer() then folder:FindFirstChild(name) else folder:WaitForChild(name)
	assert(remote and remote:IsA("RemoteEvent"), `RemoteEvent introuvable : {name}`)
	return remote
end

return table.freeze(Remotes)
