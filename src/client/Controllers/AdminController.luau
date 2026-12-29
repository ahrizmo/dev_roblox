--!strict
-- AdminController : ajoute le bouton « Admin » quand le serveur annonce que ce joueur est admin (AdminService).
-- Forcer ce menu ne donne aucun droit : le serveur revérifie le compte à chaque demande.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminPanel = require(script.Parent.Parent.UI.AdminPanel)
local MenuController = require(script.Parent.MenuController)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local AdminController = {}

local ID = "admin"
local added = false

local function refresh()
	MenuController.refresh(ID)
end

local function addMenu(maxMessage: number)
	local request = Remotes.getEvent("RequestAdminAction")
	MenuController.addEntry({
		id = ID,
		label = ":shield: Admin",
		title = "Admin",
		order = 98,
		standalone = true,
		options = function()
			return { icon = ":shield:", ribbon = Theme.COLORS.RED, size = Vector2.new(720, 610) }
		end,
		render = function(container)
			AdminPanel.render(container, maxMessage, function(kind, target, value)
				request:FireServer(kind, target, value)
			end, refresh)
		end,
	})
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh) -- le joueur parti n'est plus dans la liste
	end)
end

function AdminController.init() end

function AdminController.start()
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if section ~= "Admin" or typeof(payload) ~= "table" or added then
			return
		end
		local maxMessage = (payload :: any).maxMessage
		if typeof(maxMessage) == "number" then
			added = true
			addMenu(maxMessage)
		end
	end)
end

return AdminController
