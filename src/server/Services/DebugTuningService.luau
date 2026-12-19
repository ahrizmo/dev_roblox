--!strict
-- DebugTuningService : réglage en direct de la difficulté de capture, DANS STUDIO UNIQUEMENT.
-- Le panneau client (UI/DebugPanel) envoie (rareté, champ, valeur) ; le serveur l'applique aux
-- prochaines captures. En jeu publié, RunService:IsStudio() est faux : toute demande est ignorée.
-- Les valeurs réglées ne sont pas sauvegardées : les reporter à la main dans CaptureConfig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Difficulty = CaptureConfig.Difficulty

local DebugTuningService = {}

local overrides: { [string]: { [string]: number } } = {}

local function isKnownField(field: string): boolean
	return table.find(CaptureConfig.DIFFICULTY_FIELDS, field :: any) ~= nil
end

-- Difficulté effective : valeurs de CaptureConfig, remplacées par les réglages Studio éventuels.
function DebugTuningService.getDifficulty(rarity: string): Difficulty
	local base = CaptureConfig.getBaseDifficulty(rarity)
	local rarityOverrides = overrides[rarity]
	if rarityOverrides == nil then
		return base
	end
	local merged = table.clone(base) :: any
	for field, value in rarityOverrides do
		merged[field] = value
	end
	return merged :: Difficulty
end

local function onDebugTune(player: Player, rarity: unknown, field: unknown, value: unknown)
	if not RunService:IsStudio() then
		return
	end
	if typeof(rarity) ~= "string" or CaptureConfig.DIFFICULTIES[rarity] == nil then
		return
	end
	if typeof(field) ~= "string" or not isKnownField(field) then
		return
	end
	if typeof(value) ~= "number" or value ~= value or value < 0 or value > 1000 then
		return
	end
	if table.find(CaptureConfig.INTEGER_FIELDS, field :: any) then
		value = math.floor(value)
	end
	overrides[rarity] = overrides[rarity] or {}
	overrides[rarity][field] = value
	print(`[DebugTuning] {player.Name} : {rarity}.{field} = {value}`)
end

function DebugTuningService.init() end

function DebugTuningService.start()
	Remotes.getEvent("DebugTune").OnServerEvent:Connect(onDebugTune)
end

return DebugTuningService
