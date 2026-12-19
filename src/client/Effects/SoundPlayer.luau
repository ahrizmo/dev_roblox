--!strict
-- SoundPlayer : joue les effets sonores de SoundConfig côté client.
-- Sans position : son d'interface (2D). Avec une BasePart : son placé dans le monde (3D).
-- Un son sans identifiant (id vide) est ignoré sans erreur.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local SoundPlayer = {}

function SoundPlayer.play(name: SoundConfig.SoundName, at: BasePart?)
	local def = SoundConfig.SOUNDS[name]
	if def == nil or def.id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.id
	sound.Volume = def.volume
	if at then
		sound.RollOffMaxDistance = 120
		sound.Parent = at
		sound:Play()
		Debris:AddItem(sound, 5)
	else
		SoundService:PlayLocalSound(sound) -- son d'interface, entendu seulement par ce joueur
		Debris:AddItem(sound, 5)
	end
end

return table.freeze(SoundPlayer)
