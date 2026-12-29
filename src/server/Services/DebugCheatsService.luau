--!strict
-- DebugCheatsService : outils de test, DANS STUDIO UNIQUEMENT (pièces, Étoiles, captures, zones, œufs gratuits,
-- apparition d'un monstre au choix).
-- En jeu publié, RunService:IsStudio() est faux : toute demande est ignorée (et le menu n'est pas créé).
-- Attention : avec « Studio Access to API Services », Studio utilise le VRAI DataStore de l'expérience :
-- ces bonus sont alors sauvegardés dans ta vraie progression.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BaseService = require(script.Parent.BaseService)
local BattleService = require(script.Parent.BattleService)
local BestiaryService = require(script.Parent.BestiaryService)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local CampaignMode = require(script.Parent.Parent.Battle.CampaignMode)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DailyRewardService = require(script.Parent.DailyRewardService)
local DataService = require(script.Parent.DataService)
local FriendService = require(script.Parent.FriendService)
local GachaService = require(script.Parent.GachaService)
local GuideConfig = require(ReplicatedStorage.Shared.Config.GuideConfig)
local MissionService = require(script.Parent.MissionService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MonsterService = require(script.Parent.MonsterService)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local MutationService = require(script.Parent.MutationService)
local PaidMonsterConfig = require(ReplicatedStorage.Shared.Config.PaidMonsterConfig)
local PassService = require(script.Parent.PassService)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetService = require(script.Parent.PetService)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local ThanksService = require(script.Parent.ThanksService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local DebugCheatsService = {}

local AREAS_FOLDER = "_DebugSpawnAreas"

-- Affiche / masque les aires d'apparition des monstres (disques ou rectangles translucides au ras du sol),
-- visibles par tous les joueurs du test. Aucune collision, ignorées par les raycasts (grappin, ligne de vue).
local function toggleAreas()
	local existing = Workspace:FindFirstChild(AREAS_FOLDER)
	if existing then
		existing:Destroy()
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = AREAS_FOLDER
	local function newMark(name: string): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 80, 200)
		part.Transparency = 0.6
		part.Parent = folder
		return part
	end
	for _, area in MonsterService.getAreas() do
		local part = newMark(`{area.zoneId}_{area.id}`)
		if area.shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(0.2, area.radius * 2, area.radius * 2)
			-- l'axe d'un cylindre est son X local : on le couche pour en faire un disque horizontal
			part.CFrame = CFrame.new(area.center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		else
			part.Size = Vector3.new(area.size.X, 0.2, area.size.Y)
			part.CFrame = CFrame.new(area.center + Vector3.new(0, 0.15, 0))
		end
		for index, rect in area.extensions do
			local extra = newMark(`{area.zoneId}_{area.id}_Extension{index}`)
			extra.Size = Vector3.new(rect.halfWidth * 2, 0.2, rect.halfDepth * 2)
			-- 0,1 plus haut que le disque : ils se chevauchent, leurs faces ne doivent pas se confondre
			extra.CFrame = CFrame.fromMatrix(
				area.center + Vector3.new(rect.x, 0.25, rect.z),
				Vector3.new(rect.ux, 0, rect.uz),
				Vector3.yAxis
			)
		end
	end
	folder.Parent = Workspace
end

-- Cherche un point d'arrivée libre sur une aire : sol de l'île (pas le dessus d'une butte ou d'un toit) et place pour
-- un avatar R15 à l'échelle maximale (4 × 7 × 4). On essaie d'abord à mi-rayon côté hub, puis en tournant autour
-- du centre à plusieurs distances (le centre d'une île peut être occupé, ex. la butte de l'Arbre-mère).
local AVATAR_BOX = Vector3.new(4, 7, 4)
local RADIUS_STEPS = { 0.5, 0.35, 0.65, 0.2, 0.8 }
local ANGLE_STEPS = 12

local function findLandingSpot(area: { center: Vector3, radius: number, shape: string }, character: Model): Vector3?
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { character }
	overlap.RespectCanCollide = true

	local toHub = Vector3.new(-area.center.X, 0, -area.center.Z)
	local baseAngle = if toHub.Magnitude > 1 then math.atan2(toHub.Z, toHub.X) else 0
	local radii = if area.shape == "Disc" then RADIUS_STEPS else { 0 }
	for _, fraction in radii do
		for step = 0, ANGLE_STEPS - 1 do
			-- 0, +30°, -30°, +60°, -60°… : on reste le plus près possible du côté hub
			local k = math.ceil(step / 2) * (if step % 2 == 1 then 1 else -1)
			local angle = baseAngle + k * (2 * math.pi / ANGLE_STEPS)
			local spot = area.center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * area.radius * fraction
			-- départ à 30 studs au-dessus du sol : le feuillage d'un grand arbre ne cache pas le sol en dessous
			local hit = Workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), rayParams)
			if hit and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - area.center.Y) < 3 then
				local boxCenter = hit.Position + Vector3.new(0, AVATAR_BOX.Y / 2 + 0.2, 0)
				if #Workspace:GetPartBoundsInBox(CFrame.new(boxCenter), AVATAR_BOX, overlap) == 0 then
					return hit.Position
				end
			end
		end
	end
	return nil
end

-- Téléporte le joueur sur une aire (argument « ZoneId/AireId »), sur un point libre trouvé par findLandingSpot.
local function goToArea(player: Player, key: string): string
	for _, area in MonsterService.getAreas() do
		if `{area.zoneId}/{area.id}` == key then
			local character = player.Character
			if character == nil then
				return "personnage introuvable"
			end
			local ground = findLandingSpot(area, character)
			if ground == nil then
				return `aucun point libre trouvé sur « {area.label} »`
			end
			SecurityService.allowTeleport(player, ground)
			local look = Vector3.new(area.center.X, ground.Y, area.center.Z)
			if (look - ground).Magnitude < 1 then
				look = ground + Vector3.new(0, 0, -1)
			end
			character:PivotTo(CFrame.lookAt(ground + Vector3.new(0, 4, 0), look + Vector3.new(0, 4, 0)))
			return `téléporté sur « {area.label} »`
		end
	end
	return `aire « {key} » inconnue (pas encore mesurée ou absente de cette map)`
end

local ACTIONS: { [string]: (Player) -> () } = {
	Coins = function(player)
		CurrencyService.add(player, 1000, "Admin", "Test Studio")
	end,
	ManyCoins = function(player)
		CurrencyService.add(player, 100_000, "Admin", "Test Studio")
	end,
	Stars = function(player)
		local data = DataService.get(player)
		if data then
			data.stars += 1000
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
		end
	end,
	AllRopes = function(player)
		local data = DataService.get(player)
		if data then
			for _, id in PremiumConfig.STYLE_ORDER do
				data.styles[id] = true
			end
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
		end
	end,
	AllSkins = function(player)
		local data = DataService.get(player)
		if data then
			for _, id in SkinConfig.ORDER do
				data.grappleSkins[id] = true
			end
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
		end
	end,
	-- Donne tous les monstres payants, ou les retire s'ils sont tous là (pour retester l'achat)
	PaidMonster = function(player)
		local data = DataService.get(player)
		if data then
			local complete = true
			for _, def in PaidMonsterConfig.MONSTERS do
				complete = complete and data.paidMonsters[def.id] == true
			end
			for _, def in PaidMonsterConfig.MONSTERS do
				data.paidMonsters[def.id] = if complete then nil else true
			end
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
			BattleService.refresh(player)
		end
	end,
	Captures = function(player)
		local data = DataService.get(player)
		if data then
			data.totalCaptures += 10
			DataService.markDirty(player)
		end
	end,
	-- Record de Campagne +5 vagues : tester l'ouverture des îles et des zones
	Waves = function(player)
		local data = DataService.get(player)
		if data then
			data.bestWave = math.min(CampaignConfig.LAST_WAVE, data.bestWave + 5)
			DataService.markDirty(player)
			ZoneService.updateBestWave(player)
			BaseService.refresh(player)
			BattleService.refresh(player)
		end
	end,
	-- Vague de Campagne à jouer : la suivante (appliquée au prochain lancement ; après la dernière, retour à la 1)
	NextWave = function(player)
		local data = DataService.get(player)
		if data then
			data.campaign.wave = if data.campaign.wave >= CampaignConfig.LAST_WAVE then 1 else data.campaign.wave + 1
			DataService.markDirty(player)
			BattleService.refresh(player)
		end
	end,
	-- Écran de fin de Campagne avec le vrai bilan du joueur : rien n'est gagné ni sauvegardé
	CampaignEnding = function(player)
		CampaignMode.sendEnding(player, 0, true)
	end,
	UnlockZones = function(player)
		local data = DataService.get(player)
		if data then
			for id in ZoneConfig.ZONES do
				data.unlockedZones[id] = true
				data.parkoursDone[id] = data.parkoursDone[id] or os.time() -- portail ouvert sans faire le parcours
			end
			DataService.markDirty(player)
			ZoneService.refresh(player)
		end
	end,
	-- Toutes les espèces au bestiaire (pour tester le champ de bataille sans tout capturer)
	Bestiary = function(player)
		local data = DataService.get(player)
		if data then
			for _, def in MonsterConfig.MONSTERS do
				if data.bestiary[def.id] == nil then
					data.bestiary[def.id] = { count = 1, firstCapturedAt = os.time() }
				end
			end
			DataService.markDirty(player)
			BattleService.refresh(player)
			BestiaryService.refresh(player)
		end
	end,
	-- +10 captures de chaque espèce (découvertes au besoin)
	SpeciesCaptures = function(player)
		local data = DataService.get(player)
		if data then
			for _, def in MonsterConfig.MONSTERS do
				local entry = data.bestiary[def.id]
				if entry then
					entry.count += 10
				else
					data.bestiary[def.id] = { count = 10, firstCapturedAt = os.time() }
				end
			end
			DataService.markDirty(player)
			BattleService.refresh(player)
			BaseService.refresh(player)
			BestiaryService.refresh(player)
		end
	end,
	-- Un niveau de plus pour chaque espèce capturée
	MonsterXp = function(player)
		local data = DataService.get(player)
		if data then
			for monsterId in data.bestiary do
				local def = MonsterConfig.get(monsterId)
				local level = MonsterLevelLogic.clampLevel(data.monsterLevels[monsterId])
				if def and MonsterLevelLogic.nextXp(def.rarity, level) then
					data.monsterLevels[monsterId] = level + 1
					data.speciesXp[monsterId] = 0
					BaseService.MonsterUpgraded:Fire(player, monsterId, level + 1)
				end
			end
			DataService.markDirty(player)
			BaseService.refresh(player)
			BestiaryService.refresh(player)
		end
	end,
	-- Montre le familier suivant derrière le joueur : simple aperçu, rien n'est donné ni sauvegardé
	NextPet = function(player)
		local current = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_PET)
		local index = table.find(PetConfig.PET_ORDER, if typeof(current) == "string" then current else "") or 0
		player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_PET, PetConfig.PET_ORDER[index + 1] or "")
	end,
	-- Donne tous les familiers (vraie possession : menu Compagnons, bonus, flair)
	AllPets = function(player)
		for _, petId in PetConfig.PET_ORDER do
			if not PetService.owns(player, petId) then
				PetService.add(player, petId)
			end
		end
		PetService.refresh(player)
	end,
	-- +30 points de lien au familier actif
	PetBond = function(player)
		for _ = 1, 10 do
			PetService.rewardCapture(player, true)
		end
	end,
	-- Toutes les mutations des espèces déjà capturées
	Mutations = MutationService.debugGrantAll,
	-- Passe l'objectif guidé en cours, sans prime (GuideService envoie le suivant dans la seconde)
	GuideNext = function(player)
		local data = DataService.get(player)
		if data then
			data.guideStep = math.min(data.guideStep + 1, #GuideConfig.STEPS)
			DataService.markDirty(player)
		end
	end,
	-- Remplit les missions du jour et de la semaine (à réclamer dans Quêtes)
	Missions = MissionService.debugFill,
	-- Calendrier de connexion : la récompense suivante est prête
	DailyReward = DailyRewardService.debugNextDay,
	-- Cadeau de remerciement : le pop-up revient
	Thanks = ThanksService.debugReset,
	-- Carte de remerciement d'un achat en Robux : aperçu, rien n'est donné
	PurchaseThanks = function(player)
		Remotes.getEvent("ProgressEvent")
			:FireClient(player, "PurchaseThanks", `You received 550 {PremiumConfig.CURRENCY_ICON}`, true)
	end,
	-- Un ami simulé de plus (0 à 4) : bonus de capture
	Friends = FriendService.debugCycle,
	-- Game Passes simulés : activer / couper
	PassCoins = function(player)
		PassService.debugToggle(player, "Coins2x")
	end,
	PassXp = function(player)
		PassService.debugToggle(player, "Xp2x")
	end,
	-- Un œuf gratuit, et la jauge d'une capture Légendaire
	FreeEgg = function(player)
		local data = DataService.get(player)
		if data then
			data.freeEggs += 1
			GachaService.addCapture(player, "Legendary")
		end
	end,
}

local function onGrant(player: Player, action: unknown, argument: unknown)
	if not RunService:IsStudio() or typeof(action) ~= "string" then
		return
	end
	if action == "SpawnMonster" then
		if typeof(argument) ~= "string" or #argument > 64 then
			return
		end
		-- « Espèce » (mutation tirée au sort) ou « Espèce/Mutation » (« Espèce/ » = monstre normal)
		local parts = string.split(argument, "/")
		local def = MonsterConfig.get(parts[1])
		local mutation = parts[2]
		if def and (mutation == nil or mutation == "" or MutationLogic.get(mutation) ~= nil) then
			print(`[DebugCheats] {player.Name} : {MonsterService.debugSpawn(player, def, mutation)}`)
		end
		return
	end
	if action == "ToggleAreas" then
		toggleAreas()
		print(`[DebugCheats] {player.Name} : affichage des aires d'apparition`)
		return
	end
	if action == "GoToArea" then
		if typeof(argument) == "string" and #argument <= 64 then
			print(`[DebugCheats] {player.Name} : {goToArea(player, argument)}`)
		end
		return
	end
	local handler = ACTIONS[action]
	if handler then
		handler(player)
		print(`[DebugCheats] {player.Name} : {action}`)
	end
end

function DebugCheatsService.init() end

function DebugCheatsService.start()
	if RunService:IsStudio() then
		Remotes.getEvent("DebugGrant").OnServerEvent:Connect(onGrant)
	end
end

return DebugCheatsService
