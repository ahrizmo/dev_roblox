--!strict
-- MissionsController : fenêtres du Bureau des missions et du Pavillon des événements (ouvertes par les comptoirs
-- de la map, sans bouton dans la barre). L'état vient du serveur (ProgressUpdated "Missions" / "Event") ;
-- réclamer une récompense n'est qu'une demande (MissionService / EventService vérifient tout).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuController = require(script.Parent.MenuController)
local MissionsPanel = require(script.Parent.Parent.UI.MissionsPanel)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

local MISSIONS_ID = "missions"
local EVENTS_ID = "events"
local CLOCK_REFRESH = 30 -- secondes : temps restant affiché à jour pendant que la fenêtre est ouverte

local MissionsController = {}

local missions: MissionsPanel.MissionsState =
	{ list = {}, bonusClaimed = false, resetAt = 0, clockOffset = 0, loaded = false }
local event: MissionsPanel.EventState =
	{ eventId = "", progress = 0, claimedTiers = 0, endsAt = 0, clockOffset = 0, loaded = false }

-- Mondes débloqués (ZoneService) : les récompenses affichées en dépendent
local unlockedZones: { [string]: boolean } = {}

local function number(value: unknown): number
	return if typeof(value) == "number" and value == value then value else 0
end

function MissionsController.init() end

function MissionsController.start()
	local requestMission = Remotes.getEvent("RequestMissionClaim")
	local requestEvent = Remotes.getEvent("RequestEventClaim")
	MenuController.addEntry({
		id = MISSIONS_ID,
		label = "Missions",
		title = "Bureau des missions",
		options = function()
			return { icon = "📜", ribbon = Color3.fromRGB(62, 160, 40) }
		end,
		order = 53,
		hidden = true,
		render = function(container)
			MissionsPanel.renderMissions(container, missions, unlockedZones, function(index)
				SoundPlayer.play("UiClick")
				requestMission:FireServer(index)
			end)
		end,
	})
	MenuController.addEntry({
		id = EVENTS_ID,
		label = "Événement",
		title = "Pavillon des événements",
		options = function()
			return { icon = "🎉", ribbon = Color3.fromRGB(206, 60, 150) }
		end,
		order = 54,
		hidden = true,
		render = function(container)
			MissionsPanel.renderEvent(container, event, unlockedZones, function()
				SoundPlayer.play("UiClick")
				requestEvent:FireServer()
			end)
		end,
	})

	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local data = payload :: any
		if section == "Missions" then
			missions = {
				list = if typeof(data.list) == "table" then data.list else {},
				bonusClaimed = data.bonusClaimed == true,
				resetAt = number(data.resetAt),
				clockOffset = number(data.serverTime) - os.time(),
				loaded = true,
			}
			MenuController.refresh(MISSIONS_ID)
		elseif section == "Event" then
			event = {
				eventId = if typeof(data.eventId) == "string" then data.eventId else "",
				progress = number(data.progress),
				claimedTiers = number(data.claimedTiers),
				endsAt = number(data.endsAt),
				clockOffset = number(data.serverTime) - os.time(),
				loaded = true,
			}
			MenuController.refresh(EVENTS_ID)
		elseif section == "Zones" then
			unlockedZones = if typeof(data.unlocked) == "table" then data.unlocked else {}
			MenuController.refresh(MISSIONS_ID)
			MenuController.refresh(EVENTS_ID)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(CLOCK_REFRESH)
			MenuController.refresh(MISSIONS_ID)
			MenuController.refresh(EVENTS_ID)
		end
	end)
end

return MissionsController
