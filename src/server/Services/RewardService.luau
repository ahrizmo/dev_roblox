--!strict
-- RewardService : récompense d'une capture réussie (pièces selon la rareté, la zone et la mutation + bonus de série et de capture parfaite), EXP de monstre (rareté et palier de l'île) et statistiques
-- du joueur (captures totales, meilleure série, tutoriel terminé).
-- Le bestiaire et les mutations sont enregistrés ici aussi (BestiaryService, MutationService), avant le calcul : une
-- première capture d'espèce ou de mutation rapporte un bonus. Le détail des gains est envoyé au joueur (carte à l'écran).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseService = require(script.Parent.BaseService)
local BestiaryService = require(script.Parent.BestiaryService)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local FriendService = require(script.Parent.FriendService)
local GachaService = require(script.Parent.GachaService)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local MutationService = require(script.Parent.MutationService)
local PassService = require(script.Parent.PassService)
local PetService = require(script.Parent.PetService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StarFarm = require(ReplicatedStorage.Shared.Modules.StarFarm)
local TelemetryService = require(script.Parent.TelemetryService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local RewardService = {}

local progressEvent: RemoteEvent

local function onCaptured(player: Player, target: Model, streak: number, perfectStreak: number)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	local name = target:GetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME)
	local zoneId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local rarityId = if typeof(rarity) == "string" then rarity else "Common"
	local multiplier = ZoneConfig.getCoinMultiplier(zoneId)
		* MutationLogic.coinMultiplier(target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION))
	-- Familier actif et amis présents : additionnés à la série et à la capture parfaite, jamais multipliés entre eux
	local friendBonus = FriendService.getBonus(player)
	local coinBonus = PetService.getBonus(player, "Coins") + friendBonus
	local xpBonus = PetService.getBonus(player, "MonsterXp") + friendBonus
	local reward = EconomyConfig.getCaptureReward(rarityId, streak, multiplier, perfectStreak, coinBonus)

	local xpMultiplier = target:GetAttribute(Constants.TARGET_ATTRIBUTES.XP_MULTIPLIER)
	local perfectBonus = EconomyConfig.getPerfectBonus(perfectStreak)
	local xp = MonsterLevelLogic.captureXp(rarityId, xpMultiplier, perfectBonus, xpBonus)

	-- Première capture de l'espèce ou de la mutation : part du gain de base en plus
	local newSpecies = BestiaryService.record(player, target)
	local newMutation = MutationService.record(player, target)
	local firstBonus = EconomyConfig.getFirstCaptureBonus(newSpecies, newMutation)
	local firstCoins = EconomyConfig.getCaptureReward(rarityId, 1, multiplier) * firstBonus
	local firstXp = MonsterLevelLogic.captureXp(rarityId, xpMultiplier) * firstBonus
	-- Game Passes : tout le gain de la capture est multiplié, en dernier
	local coinBoost = PassService.multiplier(player, "Coins")
	local xpBoost = PassService.multiplier(player, "MonsterXp")
	firstCoins *= coinBoost
	firstXp *= xpBoost
	reward = reward * coinBoost + firstCoins
	xp = xp * xpBoost + firstXp

	data.totalCaptures += 1
	if data.totalCaptures == 1 then
		TelemetryService.firstCapture(player)
		TelemetryService.minute(player, "FirstCapture")
	end
	data.bestStreak = math.max(data.bestStreak, streak)
	if not data.tutorialDone then
		data.tutorialDone = true
		player:SetAttribute(Constants.ATTRIBUTES.TUTORIAL_DONE, true)
	end
	DataService.markDirty(player)
	local monsterId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local grant = BaseService.grantXp(player, if typeof(monsterId) == "string" then monsterId else nil, xp)
	BestiaryService.refresh(player)

	local label = if typeof(name) == "string" then `Capture: {name}` else "Capture"
	if streak >= 2 then
		label ..= ` (streak x{streak})`
	end
	if perfectStreak >= 1 then
		label ..= " · parfaite"
	end
	label ..= ` · +{xp} EXP`
	CurrencyService.add(player, reward, `Capture_{rarityId}`, label, true)

	local eggGauge, eggsWon = GachaService.addCapture(player, rarityId)

	-- Étoiles : rythme lent et limité ; ni bonus ni Game Pass. La carte des gains les annonce.
	local starsWon, starFarmAt, nextStarIn = StarFarm.capture(data.starFarmAt, os.time())
	data.starFarmAt = starFarmAt
	PremiumGachaService.grantStars(player, starsWon, "Capture", "Capture", true)

	local mutation = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	local gains: Remotes.CaptureGains = {
		displayName = if typeof(name) == "string" then name else "Monster",
		rarity = rarityId,
		mutation = if typeof(mutation) == "string" then mutation else "",
		coins = reward,
		xp = xp,
		streak = streak,
		perfectStreak = perfectStreak,
		friendBonus = friendBonus,
		coinBoost = coinBoost,
		xpBoost = xpBoost,
		newSpecies = newSpecies,
		newMutation = newMutation,
		firstCoins = firstCoins,
		firstXp = firstXp,
		level = grant.level,
		xpBefore = grant.xpBefore,
		teamXp = grant.teamXp,
		levelUps = grant.levelUps,
		eggGauge = eggGauge,
		eggsWon = eggsWon,
		starsWon = starsWon,
		nextStarIn = nextStarIn,
	}
	progressEvent:FireClient(player, "CaptureGains", gains)
end

function RewardService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function RewardService.start()
	CaptureService.Captured:Connect(onCaptured)
end

return RewardService
