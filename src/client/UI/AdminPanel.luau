--!strict
-- AdminPanel : fenêtre du menu admin (en français : seuls les admins la voient). Affichage seul, le serveur vérifie tout.

local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Send = (kind: string, target: number?, value: (number | string)?) -> ()

local AdminPanel = {}

local CONFIRM_TIME = 4 -- s pour confirmer une action grave par un second clic

local selected = 0 -- UserId
local amountText = "1000"
local messageText = ""
local confirming: string? = nil -- action grave en attente du second clic
local confirmToken = 0

local function textBox(parent: Instance, text: string, placeholder: string, changed: (string) -> ()): TextBox
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 42)
	box.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	box.Font = Theme.FONT_BOLD
	box.TextSize = 18
	box.TextColor3 = Theme.COLORS.TEXT
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Theme.COLORS.MUTED
	box.ClearTextOnFocus = false
	box.TextWrapped = true
	box.Text = text
	box.Parent = parent
	Theme.corner(box)
	Theme.outline(box, Theme.COLORS.RIM, 2)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		changed(box.Text)
	end)
	return box
end

function AdminPanel.render(container: Instance, maxMessage: number, send: Send, refresh: () -> ())
	-- Bouton d'une action grave : le premier clic demande de confirmer
	local function risky(kind: string, text: string, value: number?): Window.Button
		local id = `{kind}{value or ""}{selected}`
		local asking = confirming == id
		return {
			text = if asking then "Sûr ? Reclique" else text,
			enabled = true,
			color = if asking then Theme.COLORS.ORANGE else Theme.COLORS.RED,
			onClick = function()
				confirmToken += 1
				if asking then
					confirming = nil
					send(kind, selected, value)
				else
					confirming = id
					local token = confirmToken
					task.delay(CONFIRM_TIME, function()
						if token == confirmToken then
							confirming = nil
							refresh()
						end
					end)
				end
				refresh()
			end,
		}
	end

	Window.section(container, "Joueur")
	local target: Player? = Players:GetPlayerByUserId(selected)
	if target == nil then
		target = Players.LocalPlayer
		selected = Players.LocalPlayer.UserId
	end
	local list = Window.grid(container, 42)
	for _, player in Players:GetPlayers() do
		Window.button(list, {
			text = player.Name,
			enabled = true,
			color = if player == target then Theme.COLORS.BLUE else Theme.COLORS.GREY,
			onClick = function()
				selected = player.UserId
				confirming = nil
				refresh()
			end,
		})
	end

	Window.section(container, "Donner")
	textBox(container, amountText, "Montant", function(text)
		amountText = text
	end)
	local function give(kind: string, label: string): Window.Button
		return {
			text = label,
			enabled = true,
			color = Theme.COLORS.GREEN,
			onClick = function()
				local amount = tonumber((amountText:gsub("[%s,]", "")))
				if amount then
					send(kind, selected, amount)
				else
					Window.toast(":cross: Écris un nombre entier.", Theme.COLORS.RED)
				end
			end,
		}
	end
	Window.buttonRow(container, { give("Coins", ":coin: Pièces"), give("Stars", ":star: Étoiles") })

	Window.section(container, "Sanctions et remise à zéro")
	Window.info(
		container,
		"La remise à zéro efface toute la progression du joueur, achats en Étoiles compris. Elle est irréversible."
	)
	Window.buttonRow(container, { risky("Reset", "Remettre à zéro"), risky("Kick", "Expulser") })
	Window.buttonRow(container, {
		risky("Ban", "Bannir 1 jour", 1),
		risky("Ban", "Bannir 7 jours", 7),
		risky("Ban", "Bannir à vie", -1),
	})

	Window.section(container, "Message à ce serveur (en anglais)")
	textBox(container, messageText, "Update in 5 minutes!", function(text)
		messageText = text
	end)
	Window.buttonRow(container, {
		{
			text = ":chat: Envoyer",
			enabled = true,
			color = Theme.COLORS.BLUE,
			onClick = function()
				if #messageText > maxMessage then
					Window.toast(`:cross: Trop long : {#messageText} / {maxMessage}.`, Theme.COLORS.RED)
				else
					send("Message", nil, messageText)
				end
			end,
		},
	})
end

return AdminPanel
