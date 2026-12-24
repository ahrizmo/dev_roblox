--!strict
-- RewardService : récompense d'une capture réussie (pièces selon la rareté, la zone et la mutation + bonus de série et de capture parfaite), EXP de monstre (rareté et palier de l'île) et statistiques
-- du joueur (captures totales, meilleure série, tutoriel terminé). Le bestiaire est géré par BestiaryService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local PetService = require(script.Parent.PetService)

local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local RewardService = {}

local function onCaptured(player: Player, target: Model, streak: number, perfectStreak: number)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	local name = target:GetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME)
	local zoneId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local rarityId = if typeof(rarity) == "string" then rarity else "Common"
	local reward = EconomyConfig.getCaptureReward(
		rarityId,
		streak,
		ZoneConfig.getCoinMultiplier(zoneId)
			* MutationLogic.coinMultiplier(target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)),
		perfectStreak
	)

	local xp = MonsterLevelLogic.captureXp(
		rarityId,
		target:GetAttribute(Constants.TARGET_ATTRIBUTES.XP_MULTIPLIER),
		EconomyConfig.getPerfectBonus(perfectStreak)
	)

	-- Petit bonus du familier actif (pièces ou EXP), après tous les autres
	reward = PetService.applyBonus(player, "Coins", reward)
	xp = PetService.applyBonus(player, "MonsterXp", xp)

	data.totalCaptures += 1
	data.monsterXp += xp
	data.bestStreak = math.max(data.bestStreak, streak)
	if not data.tutorialDone then
		data.tutorialDone = true
		player:SetAttribute(Constants.ATTRIBUTES.TUTORIAL_DONE, true)
	end
	DataService.markDirty(player)

	local label = if typeof(name) == "string" then `Capture : {name}` else "Capture"
	if streak >= 2 then
		label ..= ` (série x{streak})`
	end
	if perfectStreak >= 1 then
		label ..= " · parfaite"
	end
	label ..= ` · +{xp} EXP`
	CurrencyService.add(player, reward, label)
end

function RewardService.init() end

function RewardService.start()
	CaptureService.Captured:Connect(onCaptured)
end

return RewardService
