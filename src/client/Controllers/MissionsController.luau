--!strict
-- MissionsController : fenêtre Quêtes (bouton « Quêtes » du HUD, ou Bureau des missions du hub) : connexion, jour, semaine
-- et succès. L'état vient du serveur (ProgressUpdated "Missions" / "Achievements") ; réclamer n'est qu'une demande
-- (MissionService / AchievementService vérifient tout).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuController = require(script.Parent.MenuController)
local MissionsPanel = require(script.Parent.Parent.UI.MissionsPanel)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SideMenu = require(script.Parent.Parent.UI.SideMenu)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

local MISSIONS_ID = "missions"
local CLOCK_REFRESH = 30 -- secondes : temps restant affiché à jour pendant que la fenêtre est ouverte

local MissionsController = {}

local quests: MissionsPanel.QuestState = {
	login = nil,
	periods = {},
	achievements = nil,
}
local tab: MissionsPanel.Tab = "Login"

local function number(value: unknown): number
	return if typeof(value) == "number" and value == value then value else 0
end

-- État reçu : pastille du bouton et fenêtre
local function refreshQuests()
	local count = 0
	for _, id in { "Login", "Daily", "Weekly", "Achievements" } :: { MissionsPanel.Tab } do
		count += MissionsPanel.countClaimable(quests, id)
	end
	SideMenu.setBadge(MISSIONS_ID, count)
	MenuController.refresh(MISSIONS_ID)
end

-- Prochaine ouverture sur l'onglet Connexion
function MissionsController.showLogin()
	tab = "Login"
end

function MissionsController.init() end

function MissionsController.start()
	local requestMission = Remotes.getEvent("RequestMissionClaim")
	local requestDaily = Remotes.getEvent("RequestDailyReward")
	local requestAll = Remotes.getEvent("RequestClaimAllQuests")
	local requestAchievement = Remotes.getEvent("RequestAchievementClaim")
	MenuController.addEntry({
		id = MISSIONS_ID,
		label = ":scroll: Quests",
		title = "Quests",
		options = function()
			return {
				icon = ":scroll:",
				ribbon = Color3.fromRGB(62, 160, 40),
				header = MissionsPanel.headerHeight(quests),
			}
		end,
		order = 98.5, -- entre « Base » et « Test »
		standalone = true,
		render = function(container)
			MissionsPanel.renderQuests(container, quests, tab, {
				selectTab = function(id)
					SoundPlayer.play("UiClick")
					tab = id
					MenuController.open(MISSIONS_ID) -- pas refresh : l'autre onglet s'ouvre en haut de page
				end,
				claimMission = function(period, index)
					SoundPlayer.play("UiClick")
					requestMission:FireServer(period, index)
				end,
				claimAchievement = function(id)
					SoundPlayer.play("UiClick")
					requestAchievement:FireServer(id)
				end,
				claimLogin = function()
					SoundPlayer.play("UiClick")
					requestDaily:FireServer()
				end,
				claimAll = function()
					SoundPlayer.play("UiClick")
					requestAll:FireServer()
				end,
			})
		end,
	})
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local data = payload :: any
		if section == "Missions" and typeof(data.period) == "string" then
			quests.periods[data.period] = {
				list = if typeof(data.list) == "table" then data.list else {},
				bonusClaimed = data.bonusClaimed == true,
				resetAt = number(data.resetAt),
				clockOffset = number(data.serverTime) - os.time(),
			}
			refreshQuests()
		elseif section == "DailyReward" then
			quests.login = {
				done = number(data.done),
				ready = data.ready == true,
				ownsMonster = data.ownsMonster == true,
				resetAt = number(data.resetAt),
				clockOffset = number(data.serverTime) - os.time(),
			}
			refreshQuests()
		elseif section == "Achievements" then
			quests.achievements = {
				stats = if typeof(data.stats) == "table" then data.stats else {},
				claimed = if typeof(data.claimed) == "table" then data.claimed else {},
			}
			refreshQuests()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(CLOCK_REFRESH)
			MenuController.refresh(MISSIONS_ID)
		end
	end)
end

return MissionsController
