--!strict
-- AnalyticsConfig : ce que le jeu envoie aux tableaux de bord Roblox (AnalyticsService), par TelemetryService.
-- Module PUR, testé par la CI. Limites Roblox : 10 monnaies, 10 entonnoirs, 100 noms d'événements, 3 champs par événement.
-- Une fois publié, ne plus renommer ni renuméroter : les courbes repartiraient de zéro. On ajoute à la fin.
--
-- Identifiant (sku) de chaque gain ou dépense : « Famille » ou « Famille_Détail », fixe et en anglais, jamais le texte
-- montré au joueur. Roblox affiche les 100 premiers : pas d'identifiant par mission ni par monstre capturé.

local GuideConfig = require(script.Parent.GuideConfig)
local ZoneConfig = require(script.Parent.ZoneConfig)

export type Flow = "Source" | "Sink"

local AnalyticsConfig = {}

AnalyticsConfig.COINS = "Coins"
AnalyticsConfig.STARS = "Stars"

AnalyticsConfig.WORLD_FUNNEL = "WorldProgress"
AnalyticsConfig.MINUTES_FUNNEL = "FirstMinutes"

AnalyticsConfig.EVENTS = table.freeze({
	CAPTURE = "CaptureOutcome",
	CAMPAIGN_DEFEAT = "CampaignDefeat", -- valeur : vague perdue
	ENDLESS_RUN = "EndlessRun", -- valeur : niveau atteint
})

-- Mode Infini : versé toutes les 3 s, regroupé en un seul événement (débit limité par Roblox)
AnalyticsConfig.ENDLESS_SKU = "Endless"
AnalyticsConfig.BATCH_INTERVAL = 60 -- secondes

-- Type de transaction par famille d'identifiant ; sinon Gameplay pour un gain, Shop pour une dépense.
-- Les noms sont ceux de Enum.AnalyticsEconomyTransactionType, sauf « Admin » (dons du menu admin, à filtrer).
local TYPES: { [string]: string } = {
	StarPack = "IAP",
	Login = "TimedReward",
	Admin = "Admin",
}

function AnalyticsConfig.transactionType(flow: Flow, sku: string): string
	local family = string.match(sku, "^[^_]+") or sku
	return TYPES[family] or (if flow == "Source" then "Gameplay" else "Shop")
end

-- Entonnoir du tutoriel : arrivée, puis chaque objectif du premier chapitre du guide
local onboarding: { string } = { "Joined" }
for index = 1, GuideConfig.CHAPTERS[1].count do
	table.insert(onboarding, GuideConfig.STEPS[index].id)
end
AnalyticsConfig.ONBOARDING = table.freeze(onboarding)

-- Entonnoir des premières minutes : détaille ce qui se passe entre l'arrivée et la première capture.
-- « Moved » = premier pas : le joueur est immobile pendant le chargement, donc son jeu est ouvert.
export type Minute = "Joined" | "Moved" | "ParkourStarted" | "ParkourDone" | "FirstThrow" | "FirstHook" | "FirstCapture"
local MINUTES: { Minute } =
	{ "Joined", "Moved", "ParkourStarted", "ParkourDone", "FirstThrow", "FirstHook", "FirstCapture" }
AnalyticsConfig.MINUTES = table.freeze(MINUTES)
AnalyticsConfig.MINUTE_PARKOUR_DONE = 4

-- Numéro de l'étape à envoyer, ou nil. `done` = dernière étape atteinte (0 = aucune).
-- Roblox valide d'office les étapes sautées : un tir dans le vide pendant le parcours ferait croire qu'il est fini.
function AnalyticsConfig.nextMinute(done: number, minute: Minute): number?
	local step = table.find(MINUTES, minute)
	if step == nil or step <= done then
		return nil
	elseif minute == "FirstThrow" and done < AnalyticsConfig.MINUTE_PARKOUR_DONE then
		return nil
	end
	return step
end

-- Un événement par quête annexe du guide finie (SideQuest_UpgradeGrapple, SideQuest_UsePortal, SideQuest_FirstPet)
local sideEvents: { [string]: string } = {}
for _, side in GuideConfig.SIDE_QUESTS do
	sideEvents[side.step.id] = `SideQuest_{side.step.id}`
end
AnalyticsConfig.SIDE_EVENTS = table.freeze(sideEvents)

-- Entonnoir des mondes : première capture, chaque monde débloqué dans l'ordre, Campagne terminée
local worlds: { string } = { "FirstCapture" }
local worldSteps: { [string]: number } = {}
for _, zone in ZoneConfig.getOrdered() do
	if zone.unlock then
		table.insert(worlds, `Unlock_{zone.id}`)
		worldSteps[zone.id] = #worlds
	end
end
table.insert(worlds, "CampaignComplete")
AnalyticsConfig.WORLDS = table.freeze(worlds)
AnalyticsConfig.WORLD_FIRST_CAPTURE = 1
AnalyticsConfig.WORLD_CAMPAIGN_COMPLETE = #worlds

-- Étape de l'entonnoir pour un monde débloqué ; nil pour le monde de départ
function AnalyticsConfig.worldStep(zoneId: string): number?
	return worldSteps[zoneId]
end

-- Monde auquel appartient une vague de Campagne
function AnalyticsConfig.zoneOfWave(wave: number): string
	local found = ZoneConfig.DEFAULT_ZONE
	for _, zone in ZoneConfig.getOrdered() do
		if zone.unlock and wave > zone.unlock.requiredWave then
			found = zone.id
		end
	end
	return found
end

return table.freeze(AnalyticsConfig)
