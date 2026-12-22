--!strict
-- GuideController : relie l'état du tutoriel guidé (ProgressUpdated "Guide") à sa carte et à son repère.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GuidePanel = require(script.Parent.Parent.UI.GuidePanel)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local GuideController = {}

function GuideController.init()
	GuidePanel.mount(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
end

function GuideController.start()
	local player = Players.LocalPlayer
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if section ~= "Guide" or typeof(payload) ~= "table" then
			return
		end
		local state = payload :: any
		if typeof(state.done) == "number" and typeof(state.progress) == "number" then
			local place = if typeof(state.place) == "Vector3" then state.place else nil
			GuidePanel.show(state.done, state.progress, place)
		end
	end)
	local function sync()
		GuidePanel.setHidden(player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true)
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.IS_CAPTURING):Connect(sync)
	sync()
	-- Le repère suit la caméra : une mise à jour par image (un seul point projeté)
	RunService.RenderStepped:Connect(GuidePanel.updateMarker)
end

return GuideController
