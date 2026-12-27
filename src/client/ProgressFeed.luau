--!strict
-- ProgressFeed : SEUL écouteur de ProgressUpdated côté client. Roblox donne les messages arrivés avant le démarrage du
-- client au premier script connecté seulement : avec un écouteur par menu, les autres restaient sans état (« Loading
-- quests… » sans fin). Tout contrôleur passe par ProgressFeed.connect, qui lui redonne aussi les états déjà reçus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StateFeed = require(ReplicatedStorage.Shared.Modules.StateFeed)

local ProgressFeed = {}

local feed = StateFeed.new()

function ProgressFeed.start()
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(feed.publish)
end

function ProgressFeed.connect(listener: StateFeed.Listener)
	-- Différé : le start() du contrôleur se termine avant de recevoir les états déjà arrivés
	task.defer(feed.connect, function(section: unknown, payload: unknown)
		task.spawn(listener, section, payload) -- une erreur dans un menu ne prive pas les autres
	end)
end

return ProgressFeed
