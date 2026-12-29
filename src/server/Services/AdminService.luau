--!strict
-- AdminService : menu admin, actif aussi en jeu publié. Seuls les comptes d'AdminRules y ont droit : CHAQUE demande est
-- revérifiée ici, le menu du client n'est qu'un affichage. Dons, remise à zéro, expulsion, ban, message au serveur.
-- Chaque action est écrite dans l'Output du serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local AdminRules = require(script.Parent.Parent.AdminRules)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local PurchaseService = require(script.Parent.PurchaseService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AdminService = {}

local DAY = 86400

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(2, 4)
local lastMessage: { [number]: number } = {} -- UserId -> os.clock() : quitter et revenir ne remet pas le délai à zéro

-- Message à tout le serveur, filtré par Roblox. Renvoie la réponse affichée à l'admin.
local function sendMessage(admin: Player, text: string): string
	local last = lastMessage[admin.UserId]
	local wait = if last then AdminRules.MESSAGE_DELAY - (os.clock() - last) else 0
	if wait > 0 then
		return `:clock: Prochain message possible dans {math.ceil(wait)} s.`
	end
	lastMessage[admin.UserId] = os.clock()
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(text, admin.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		warn(`[AdminService] filtre de texte indisponible : {filtered}`)
		return ":cross: Filtre de texte indisponible : message non envoyé."
	end
	progressEvent:FireAllClients("Announcement", filtered)
	return ":check: Message envoyé à ce serveur."
end

local function resetPlayer(target: Player): string
	if PurchaseService.isPending(target) then
		return ":clock: Un achat est en cours pour ce joueur : réessaie dans un instant."
	end
	if not DataService.reset(target) then
		return ":cross: Profil pas encore chargé."
	end
	-- Expulsé : chaque système repart du profil vide à son retour. Son départ enregistre la remise à zéro.
	target:Kick("Your progress has been reset. Rejoin to start over!")
	return `:check: {target.Name} est remis à zéro.`
end

local function banPlayer(admin: Player, target: Player, days: number): string
	local name = target.Name
	local ok, message = pcall(function()
		Players:BanAsync({
			UserIds = { target.UserId },
			Duration = if days > 0 then days * DAY else -1,
			DisplayReason = "You broke the rules of this game.",
			PrivateReason = `Menu admin, par {admin.UserId}`,
		})
	end)
	if not ok then
		warn(`[AdminService] ban de {name} refusé : {message}`)
		return `:cross: Ban refusé par Roblox : {name} n'est pas banni.`
	end
	return `:check: {name} est banni ({if days > 0 then `{days} j` else "définitif"}).`
end

local function execute(admin: Player, request: AdminRules.Request): string
	if request.kind == "Message" then
		return sendMessage(admin, request.text)
	end
	local target = Players:GetPlayerByUserId(request.target)
	if target == nil then
		return ":cross: Ce joueur a quitté le serveur."
	end
	if request.kind == "Kick" then
		target:Kick("You were removed from this server by an admin.")
		return `:check: {target.Name} est expulsé.`
	elseif request.kind == "Ban" then
		return banPlayer(admin, target, request.amount)
	elseif request.kind == "Reset" then
		return resetPlayer(target)
	elseif request.kind == "Coins" then
		return if CurrencyService.add(target, request.amount, "Admin", "Gift from the developer")
			then `:check: +{request.amount} pièces pour {target.Name}.`
			else ":cross: Profil pas encore chargé."
	end
	if DataService.get(target) == nil then
		return ":cross: Profil pas encore chargé."
	end
	PremiumGachaService.grantStars(target, request.amount, "Admin", "Gift from the developer")
	return `:check: +{request.amount} Étoiles pour {target.Name}.`
end

local function onRequest(player: Player, kind: unknown, target: unknown, value: unknown)
	if not AdminRules.isAdmin(player.UserId) or not limiter:allow(player) then
		return
	end
	local request = AdminRules.parse(kind, target, value)
	local answer = if request then execute(player, request) else ":cross: Demande refusée (montant ou joueur)."
	if request then
		local id = if request.kind == "Message" then "" else ` {request.target}`
		print(`[AdminService] {player.Name} : {request.kind}{id} {tostring(value)} -> {answer}`)
	end
	progressEvent:FireClient(player, "Notice", answer)
end

function AdminService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function AdminService.start()
	Remotes.getEvent("RequestAdminAction").OnServerEvent:Connect(onRequest)
	DataService.onLoaded(function(player)
		if AdminRules.isAdmin(player.UserId) then
			progressUpdated:FireClient(player, "Admin", { maxMessage = AdminRules.MAX_MESSAGE })
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return AdminService
