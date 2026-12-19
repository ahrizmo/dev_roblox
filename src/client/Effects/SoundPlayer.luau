--!strict
-- SoundPlayer : joue les effets sonores de SoundConfig côté client.
-- Sans position : son d'interface (2D). Avec une BasePart : son placé dans le monde (3D).
-- Un son sans identifiant (id vide) est ignoré sans erreur.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local SoundPlayer = {}

-- Volumes réglés par le joueur (SettingsController), multipliés aux volumes de SoundConfig
local sfxVolume = 1
local musicVolume = 1
local music: Sound? = nil

function SoundPlayer.play(name: SoundConfig.SoundName, at: BasePart?)
	local def = SoundConfig.SOUNDS[name]
	if def == nil or def.id == "" or sfxVolume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.id
	sound.Volume = def.volume * sfxVolume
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

-- Lance la musique d'ambiance en boucle (une seule fois ; rien si aucun id n'est configuré).
function SoundPlayer.startMusic()
	if music or SoundConfig.MUSIC.id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "AmbientMusic"
	sound.SoundId = SoundConfig.MUSIC.id
	sound.Volume = SoundConfig.MUSIC.volume * musicVolume
	sound.Looped = true
	sound.Parent = SoundService
	sound:Play()
	music = sound
end

-- Applique les volumes du joueur (0 à 1). La musique en cours change tout de suite.
function SoundPlayer.setVolumes(sfx: number, musicLevel: number)
	sfxVolume = math.clamp(sfx, 0, 1)
	musicVolume = math.clamp(musicLevel, 0, 1)
	local current = music
	if current then
		current.Volume = SoundConfig.MUSIC.volume * musicVolume
	end
end

return table.freeze(SoundPlayer)
