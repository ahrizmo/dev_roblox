--!strict
-- AmbiencePlayer : ambiance sonore du monde où se trouve le joueur (SoundConfig.AMBIENCES), pour ce client seulement.
-- Un fond en boucle, en fondu d'un monde à l'autre, et des bruits isolés placés au hasard autour de la caméra.
-- Suit le volume des effets et baisse pendant une capture, comme la musique (SoundPlayer transmet les deux).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local CALL_LIFETIME = 12 -- s : plus long que le plus long des bruits isolés
local CALL_DISTANCE = NumberRange.new(25, 45) -- studs autour de la caméra
local CALL_HEIGHT = NumberRange.new(4, 14)
local CALL_PITCH = 0.08

local AmbiencePlayer = {}

local random = Random.new()
local loops: { [string]: Sound } = {} -- créés à la première visite
local currentWorld: string? = nil
local volume = 1
local capturing = false
local visit = 0 -- numéro de la visite en cours : arrête les bruits isolés du monde quitté

local function level(): number
	return volume * (if capturing then SoundConfig.MUSIC.captureVolume else 1)
end

local function fadeLoop(world: string, duration: number)
	local sound = loops[world]
	local def = SoundConfig.AMBIENCES[world]
	if sound == nil or def == nil or def.loop == nil then
		return
	end
	local target = if world == currentWorld then def.loop.volume * level() else 0
	-- Un nouveau fondu sur la même propriété remplace celui en cours
	local tween = TweenService:Create(sound, TweenInfo.new(duration), { Volume = target })
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and world ~= currentWorld then
			sound:Stop()
		end
	end)
	tween:Play()
end

local function playCall(call: SoundConfig.AmbienceCall)
	local camera = Workspace.CurrentCamera
	if camera == nil or level() <= 0 then
		return
	end
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = random:NextNumber(CALL_DISTANCE.Min, CALL_DISTANCE.Max)
	local offset = Vector3.new(
		math.cos(angle) * distance,
		random:NextNumber(CALL_HEIGHT.Min, CALL_HEIGHT.Max),
		math.sin(angle) * distance
	)
	AmbiencePlayer.playAt(call, camera.CFrame.Position + offset)
end

-- Bruit isolé à un endroit précis (aussi les boutiques du hub, voir ShopAmbience)
function AmbiencePlayer.playAt(call: SoundConfig.AmbienceCall, position: Vector3)
	if level() <= 0 then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "AmbiencePoint"
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position
	local sound = Instance.new("Sound")
	sound.Name = "AmbienceCall"
	sound.SoundId = call.id
	sound.Volume = call.volume * level()
	sound.PlaybackSpeed = 1 + random:NextNumber(-CALL_PITCH, CALL_PITCH)
	if call.start then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(call.start, 60000)
	end
	sound.Parent = attachment
	sound:Play()
	Debris:AddItem(attachment, CALL_LIFETIME)
end

-- Monde où se trouve le joueur (nil = hub, bases et parcours : pas d'ambiance)
function AmbiencePlayer.setWorld(world: string?)
	if world == currentWorld then
		return
	end
	local previous = currentWorld
	currentWorld = world
	visit += 1
	if previous then
		fadeLoop(previous, SoundConfig.MUSIC.fade)
	end
	local def = if world then SoundConfig.AMBIENCES[world] else nil
	if world == nil or def == nil then
		return
	end
	if def.loop then
		local sound = loops[world]
		if sound == nil then
			sound = Instance.new("Sound")
			sound.Name = `Ambience_{world}`
			sound.SoundId = def.loop.id
			sound.Looped = true
			sound.Volume = 0 -- monte en fondu
			sound.Parent = SoundService
			loops[world] = sound
		end
		if not sound.IsPlaying then
			sound:Play()
		end
		fadeLoop(world, SoundConfig.MUSIC.fade)
	end
	local calls, interval = def.calls, def.interval
	if calls and interval then
		local thisVisit = visit
		task.spawn(function()
			while true do
				task.wait(random:NextNumber(interval.min, interval.max))
				if visit ~= thisVisit then
					return
				end
				playCall(calls[random:NextInteger(1, #calls)])
			end
		end)
	end
end

function AmbiencePlayer.setVolume(newVolume: number)
	volume = newVolume
	if currentWorld then
		fadeLoop(currentWorld, SoundConfig.MUSIC.captureFade)
	end
end

function AmbiencePlayer.setCapturing(active: boolean)
	capturing = active
	if currentWorld then
		fadeLoop(currentWorld, if active then SoundConfig.MUSIC.captureFade else SoundConfig.MUSIC.fade)
	end
end

return table.freeze(AmbiencePlayer)
