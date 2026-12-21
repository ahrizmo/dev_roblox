--!strict
-- BattleController : côté client du champ de bataille (défense de voie).
-- - Affiche l'état de sa voie envoyé par le serveur (BattleUpdated) dans BattleHud.
-- - Prompts des emplacements : visibles seulement sur sa propre voie (réglage local) ; ouvrir un emplacement
--   affiche le choix du monstre. Le client n'envoie que des intentions (RequestBattleAction).
-- - Coups des monstres posés : trait lumineux local (BattleShot), proche de la caméra seulement.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleHud = require(script.Parent.Parent.UI.BattleHud)
local Constants = require(ReplicatedStorage.Shared.Constants)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SHOT_DISTANCE = 300 -- au-delà, pas de trait (économie mobile)
local SHOT_DURATION = 0.15

local BattleController = {}

local player = Players.LocalPlayer
local state: Remotes.BattleState = {
	lane = 0,
	wave = 0,
	running = false,
	baseHp = 0,
	maxHp = 0,
	enemiesLeft = 0,
	slots = {},
	owned = {},
	bestWave = 0,
}
local slotPrompts: { [ProximityPrompt]: boolean } = {}
local requestEvent: RemoteEvent

local callbacks: BattleHud.Callbacks = {
	start = function()
		requestEvent:FireServer("Start")
	end,
	leave = function()
		requestEvent:FireServer("Leave")
	end,
	place = function(slot, monsterId)
		requestEvent:FireServer("Place", slot, monsterId)
	end,
	remove = function(slot)
		requestEvent:FireServer("Remove", slot)
	end,
}

local function updatePrompt(prompt: ProximityPrompt)
	prompt.Enabled = state.lane ~= 0 and prompt:GetAttribute("Lane") == state.lane
end

local function trackPrompt(instance: Instance)
	if instance:IsA("ProximityPrompt") and instance:GetAttribute(Constants.BATTLE_ACTION) == "Slot" then
		slotPrompts[instance] = true
		updatePrompt(instance)
		instance.Destroying:Connect(function()
			slotPrompts[instance] = nil
		end)
	end
end

local function onState(newState: unknown)
	if typeof(newState) ~= "table" then
		return
	end
	state = newState :: any
	BattleHud.update(state)
	for prompt in slotPrompts do
		updatePrompt(prompt)
	end
end

local function drawShot(from: unknown, to: unknown, rarity: unknown)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - to).Magnitude > SHOT_DISTANCE then
		return
	end
	local length = (to - from).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanTouch = false
	beam.CanQuery = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = RarityConfig.get(if typeof(rarity) == "string" then rarity else "Common").color
	beam.Size = Vector3.new(0.3, 0.3, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = Workspace
	Debris:AddItem(beam, SHOT_DURATION)
end

function BattleController.init() end

function BattleController.start()
	requestEvent = Remotes.getEvent("RequestBattleAction")
	BattleHud.mount(player:WaitForChild("PlayerGui") :: PlayerGui, callbacks)
	Remotes.getEvent("BattleUpdated").OnClientEvent:Connect(onState)
	Remotes.getUnreliableEvent("BattleShot").OnClientEvent:Connect(drawShot)

	-- Prompts posés par le serveur (et rechargés par le streaming quand on revient près du champ de bataille)
	Workspace.DescendantAdded:Connect(trackPrompt)
	for _, instance in Workspace:GetDescendants() do
		trackPrompt(instance)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= player or prompt:GetAttribute(Constants.BATTLE_ACTION) ~= "Slot" then
			return
		end
		local slot = prompt:GetAttribute("Slot")
		if prompt:GetAttribute("Lane") == state.lane and typeof(slot) == "number" then
			BattleHud.openSlotPicker(state, slot, callbacks)
		end
	end)
end

return BattleController
