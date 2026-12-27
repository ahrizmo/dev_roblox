--!strict
-- Haptics : vibrations du téléphone et de la manette (HapticEffect, sans effet sur un appareil qui ne vibre pas).
-- Désactivables dans les Options.

local Workspace = game:GetService("Workspace")

export type Name = "Hook" | "Miss"

local Haptics = {}

local enabled = true
local effects: { [Name]: HapticEffect } = {}

local function create(name: Name): HapticEffect
	local effect = Instance.new("HapticEffect")
	effect.Name = `Haptic{name}`
	if name == "Hook" then
		effect.Type = Enum.HapticEffectType.GameplayCollision -- choc net, vite retombé
	else
		-- Touche ratée : deux coups secs, pour ne pas la confondre avec l'accroche (temps en millisecondes)
		effect.Type = Enum.HapticEffectType.Custom
		local constant = Enum.KeyInterpolationMode.Constant
		effect:SetWaveformKeys({
			FloatCurveKey.new(0, 0.7, constant),
			FloatCurveKey.new(70, 0, constant),
			FloatCurveKey.new(120, 0.7, constant),
			FloatCurveKey.new(190, 0, constant),
		})
	end
	effect.Parent = Workspace
	return effect
end

function Haptics.setEnabled(value: boolean)
	enabled = value
end

function Haptics.play(name: Name)
	if not enabled then
		return
	end
	local effect = effects[name]
	if effect == nil then
		effect = create(name)
		effects[name] = effect
	end
	effect:Play()
end

return Haptics
