--!strict
-- BaseController : base individuelle du joueur. Fenêtre du mécanicien (ouverte quand le serveur répond à l'invite),
-- bouton « Libérer ma base » à confirmer par un second clic,
-- et masquage local des invites des mécaniciens des autres bases (confort seulement : BaseService refuse toute
-- action sur une base qui n'est pas celle du joueur).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUpgradePanel = require(script.Parent.Parent.UI.BaseUpgradePanel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MenuController = require(script.Parent.MenuController)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Window = require(script.Parent.Parent.UI.Window)

local WINDOW_ID = "base"

local BaseController = {}

local player = Players.LocalPlayer
local state: Remotes.BaseState = { lane = 0, level = 1, maxLevel = 8, nextCost = nil }
local mechanicPrompts: { [ProximityPrompt]: boolean } = {}
local confirmingRelease = false
local view: BaseUpgradePanel.View = "dialog"
local talkIndex = 1

local function coins(): number
	local value = player:GetAttribute(Constants.ATTRIBUTES.COINS)
	return if typeof(value) == "number" then value else 0
end

local function updatePrompt(prompt: ProximityPrompt)
	prompt.Enabled = state.lane ~= 0 and prompt:GetAttribute("Lane") == state.lane
end

local function trackPrompt(instance: Instance)
	if instance:IsA("ProximityPrompt") and instance:GetAttribute("BaseAction") == "Mechanic" then
		mechanicPrompts[instance] = true
		updatePrompt(instance)
		instance.Destroying:Connect(function()
			mechanicPrompts[instance] = nil
		end)
	end
end

local function onState(newState: unknown)
	if typeof(newState) ~= "table" then
		return
	end
	local data = newState :: any
	if typeof(data.lane) ~= "number" or typeof(data.level) ~= "number" then
		return
	end
	if data.lane ~= state.lane then
		confirmingRelease = false
	end
	state = data
	for prompt in mechanicPrompts do
		updatePrompt(prompt)
	end
	if data.upgraded == true then
		SoundPlayer.play("Upgrade")
		Window.toast(`🔧 Base améliorée : niveau {state.level} !`, Color3.fromRGB(120, 230, 140), 4)
	end
	if typeof(data.monsterUpgraded) == "string" then
		SoundPlayer.play("Upgrade")
		local level = 1
		for _, entry in (data.monsters or {}) :: { Remotes.MonsterLevelState } do
			if entry.id == data.monsterUpgraded then
				level = entry.level
			end
		end
		Window.toast(`💪 Monstre entraîné : niveau {level} !`, Color3.fromRGB(120, 230, 140), 4)
	end
	if data.open == true then
		view = "dialog" -- le joueur vient de parler au mécanicien
		confirmingRelease = false
		MenuController.open(WINDOW_ID)
	else
		MenuController.refresh(WINDOW_ID)
	end
end

function BaseController.init() end

function BaseController.start()
	local request = Remotes.getEvent("RequestBaseUpgrade")
	local releaseRequest = Remotes.getEvent("RequestBaseRelease")
	local monsterRequest = Remotes.getEvent("RequestMonsterUpgrade")
	MenuController.addEntry({
		id = WINDOW_ID,
		label = "Base",
		title = "Mécanicien de la base",
		order = 55,
		hidden = true,
		options = function()
			return BaseUpgradePanel.options(if state.lane == 0 then "dialog" else view)
		end,
		render = function(container)
			BaseUpgradePanel.render(container, view, state, coins(), {
				show = function(nextView)
					SoundPlayer.play("UiClick")
					view = nextView
					confirmingRelease = false
					MenuController.refresh(WINDOW_ID)
				end,
				talkIndex = talkIndex,
				talk = function()
					SoundPlayer.play("UiClick")
					talkIndex += 1
					MenuController.refresh(WINDOW_ID)
				end,
				confirmingRelease = confirmingRelease,
				upgrade = function()
					SoundPlayer.play("UiClick")
					request:FireServer()
				end,
				upgradeMonster = function(monsterId: string)
					SoundPlayer.play("UiClick")
					monsterRequest:FireServer(monsterId)
				end,
				release = function()
					SoundPlayer.play("UiClick")
					if not confirmingRelease then
						confirmingRelease = true -- second clic pour confirmer
						MenuController.refresh(WINDOW_ID)
						return
					end
					confirmingRelease = false
					releaseRequest:FireServer()
				end,
			})
		end,
	})
	Remotes.getEvent("BaseUpdated").OnClientEvent:Connect(onState)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.COINS):Connect(function()
		MenuController.refresh(WINDOW_ID)
	end)
	Workspace.DescendantAdded:Connect(trackPrompt)
	for _, instance in Workspace:GetDescendants() do
		trackPrompt(instance)
	end
end

return BaseController
