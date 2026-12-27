--!strict
-- SoundPlayer : joue les effets sonores de SoundConfig côté client.
-- Sans position : son d'interface (2D). Avec une BasePart : son placé dans le monde (3D), coupé si elle est détruite.
-- Avec un Vector3 : son 3D fixe, qui va jusqu'au bout même si l'ennemi disparaît.
-- Un son sans identifiant (id vide) est ignoré sans erreur.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AmbiencePlayer = require(script.Parent.AmbiencePlayer)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local LIFETIME = 10 -- s : plus long que le plus long des effets
local MAX_DISTANCE = 120 -- studs

local SoundPlayer = {}

type Track = {
	sound: Sound,
	volume: number,
	resting: boolean, -- silence entre deux passages
	paused: boolean, -- coupée en plein morceau par la sortie de la zone
}

-- Volumes réglés par le joueur (SettingsController), multipliés aux volumes de SoundConfig
local sfxVolume = 1
local musicVolume = 1
local zoneTheme: string? = nil -- zone du joueur (clé de SoundConfig.MUSIC.THEMES)
local battleTheme: string? = nil -- combat en cours (clé de SoundConfig.MUSIC.BATTLE), prioritaire sur la zone
local currentTheme: string? = nil -- musique active
local capturing = false -- musique baissée pendant une capture
local tracks: { [string]: Track } = {} -- créées à la première écoute
local lastPlayed: { [string]: number } = {}

function SoundPlayer.play(name: SoundConfig.SoundName, at: (BasePart | Vector3)?)
	local def = SoundConfig.SOUNDS[name]
	if def == nil or def.id == "" or sfxVolume <= 0 then
		return
	end
	if typeof(at) == "Vector3" then
		local camera = Workspace.CurrentCamera
		if camera == nil or (camera.CFrame.Position - at).Magnitude > MAX_DISTANCE then
			return -- inaudible
		end
	end
	local now = os.clock()
	if def.cooldown and now - (lastPlayed[name] or -math.huge) < def.cooldown then
		return
	end
	lastPlayed[name] = now
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.id
	sound.Volume = def.volume * sfxVolume
	if def.pitch then
		sound.PlaybackSpeed = 1 + (math.random() * 2 - 1) * def.pitch
	end
	if def.start or def.stop then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(def.start or 0, def.stop or 60000)
	end
	if at then
		sound.RollOffMaxDistance = MAX_DISTANCE
		if typeof(at) == "Vector3" then
			local attachment = Instance.new("Attachment")
			attachment.Name = "SoundPoint"
			attachment.Parent = Workspace.Terrain
			attachment.WorldPosition = at
			sound.Parent = attachment
			Debris:AddItem(attachment, LIFETIME)
		else
			sound.Parent = at
			Debris:AddItem(sound, LIFETIME)
		end
		sound:Play()
	else
		sound.Parent = SoundService -- son d'interface : créé par ce client, donc entendu par lui seul
		sound:Play()
		Debris:AddItem(sound, LIFETIME)
	end
end

-- Son d'interface tenu en boucle, que l'appelant pilote (hauteur) puis détruit ; nil si les effets sont coupés
function SoundPlayer.hold(name: SoundConfig.SoundName): Sound?
	local def = SoundConfig.SOUNDS[name]
	if def == nil or def.id == "" or sfxVolume <= 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.id
	sound.Volume = def.volume * sfxVolume
	sound.Looped = true
	sound.PlaybackRegionsEnabled = true
	sound.LoopRegion = NumberRange.new(def.start or 0, def.stop or 60000)
	sound.PlaybackRegion = sound.LoopRegion
	sound.Parent = SoundService
	sound:Play()
	return sound
end

local function fadeTrack(theme: string, track: Track, duration: number?)
	local level = musicVolume * (if capturing then SoundConfig.MUSIC.captureVolume else 1)
	local target = if theme == currentTheme then track.volume * level else 0
	-- Un nouveau fondu sur la même propriété remplace celui en cours
	local tween =
		TweenService:Create(track.sound, TweenInfo.new(duration or SoundConfig.MUSIC.fade), { Volume = target })
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and theme ~= currentTheme and track.sound.IsPlaying then
			track.paused = true -- reprend au même endroit au retour
			track.sound:Pause()
		end
	end)
	tween:Play()
end

-- Play() repart de la dernière position fixée par un script : toujours revenir au début
local function playFromStart(sound: Sound)
	sound.TimePosition = 0
	sound:Play()
end

local function createTrack(theme: string, def: SoundConfig.MusicDef): Track
	local sound = Instance.new("Sound")
	sound.Name = `Music_{theme}`
	sound.SoundId = def.id
	sound.Volume = 0 -- monte en fondu
	sound.Looped = SoundConfig.MUSIC.BATTLE[theme] ~= nil -- combat : pas de silence entre deux passages
	sound.Parent = SoundService
	local track: Track = { sound = sound, volume = def.volume, resting = false, paused = false }
	sound.Ended:Connect(function()
		-- Silence entre deux passages : le morceau lasse moins vite
		track.resting = true
		task.wait(SoundConfig.MUSIC.pause)
		track.resting = false
		if theme == currentTheme then
			playFromStart(sound)
		end
	end)
	return track
end

-- Passe à la musique voulue, en fondu enchaîné avec la précédente. Thème sans musique = silence.
local function refreshMusic()
	local theme = battleTheme or zoneTheme
	if theme == nil or theme == currentTheme then
		return
	end
	local previous = currentTheme
	currentTheme = theme
	if previous and tracks[previous] then
		fadeTrack(previous, tracks[previous])
	end
	local def = SoundConfig.MUSIC.BATTLE[theme] or SoundConfig.MUSIC.THEMES[theme]
	if def == nil or def.id == "" then
		return
	end
	local track = tracks[theme] or createTrack(theme, def)
	tracks[theme] = track
	if not track.sound.IsPlaying and not track.resting then
		if track.paused then
			track.sound:Resume()
		else
			playFromStart(track.sound)
		end
		track.paused = false
	end
	fadeTrack(theme, track)
end

-- Musique de la zone où se trouve le joueur
function SoundPlayer.setMusicTheme(theme: string)
	zoneTheme = theme
	refreshMusic()
end

-- Musique de combat (« Wave », « Boss »), nil = retour à celle de la zone
function SoundPlayer.setBattleTheme(theme: string?)
	battleTheme = theme
	refreshMusic()
end

-- Baisse la musique pendant une capture, pour bien entendre les touches ; remonte doucement ensuite
function SoundPlayer.setCapturing(active: boolean)
	if active == capturing then
		return
	end
	capturing = active
	AmbiencePlayer.setCapturing(active)
	local theme = currentTheme
	if theme and tracks[theme] then
		fadeTrack(theme, tracks[theme], if active then SoundConfig.MUSIC.captureFade else nil)
	end
end

-- Applique les volumes du joueur (0 à 1). La musique en cours suit en fondu.
function SoundPlayer.setVolumes(sfx: number, musicLevel: number)
	sfxVolume = math.clamp(sfx, 0, 1)
	AmbiencePlayer.setVolume(sfxVolume)
	musicVolume = math.clamp(musicLevel, 0, 1)
	local theme = currentTheme
	if theme and tracks[theme] then
		fadeTrack(theme, tracks[theme])
	end
end

return table.freeze(SoundPlayer)
