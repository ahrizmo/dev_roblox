--!strict
-- MutationFx : particules et lumière locales des monstres mutés (la teinte et la taille du modèle sont faites par le
-- serveur, voir MonsterBuilder). Les objets sont posés sur le Root : ils disparaissent avec le monstre.
-- Effets réduits : QualityManager coupe ces émetteurs et ces lumières ; la teinte suffit alors à reconnaître la mutation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)

type Profile = {
	rate: number, -- particules par seconde (peu nombreuses : lisibles et légères sur mobile)
	lifetime: NumberRange,
	speed: NumberRange,
	size: number,
	rise: number, -- accélération verticale (studs/s²)
	light: number?, -- intensité de la lumière, nil = aucune
	rainbow: boolean?,
}

local ATTACHED_NAME = "MutationFx"
local LIGHT_RANGE = 10

local PROFILES: { [string]: Profile } = {
	Golden = {
		rate = 7,
		lifetime = NumberRange.new(0.6, 1.1),
		speed = NumberRange.new(0.3, 1),
		size = 0.35,
		rise = 0.5,
		light = 1,
	},
	Frozen = {
		rate = 6,
		lifetime = NumberRange.new(1.2, 2),
		speed = NumberRange.new(0.2, 0.8),
		size = 0.3,
		rise = -1.5,
	},
	Burning = {
		rate = 10,
		lifetime = NumberRange.new(0.5, 1),
		speed = NumberRange.new(0.5, 1.5),
		size = 0.6,
		rise = 5,
		light = 1.2,
	},
	Spectral = {
		rate = 5,
		lifetime = NumberRange.new(1.2, 2),
		speed = NumberRange.new(0.2, 0.6),
		size = 0.5,
		rise = 1.5,
	},
	Prismatic = {
		rate = 12,
		lifetime = NumberRange.new(0.8, 1.5),
		speed = NumberRange.new(0.5, 2),
		size = 0.45,
		rise = 1,
		light = 1.5,
		rainbow = true,
	},
	-- Géant : la taille suffit
}

local MutationFx = {}

local function rainbow(): ColorSequence
	local keys = {}
	for step = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(step / 6, Color3.fromHSV(step / 6 % 1, 0.7, 1)))
	end
	return ColorSequence.new(keys)
end

function MutationFx.color(mutation: string): Color3
	local def = MutationLogic.get(mutation)
	return if def then Color3.fromRGB(def.color[1], def.color[2], def.color[3]) else Color3.new(1, 1, 1)
end

function MutationFx.attach(root: BasePart, mutation: string)
	local profile = PROFILES[mutation]
	if profile == nil or root:FindFirstChild(ATTACHED_NAME) then
		return
	end
	local color = MutationFx.color(mutation)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = ATTACHED_NAME
	emitter.Color = if profile.rainbow then rainbow() else ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.8
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Size = NumberSequence.new(profile.size, 0)
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.Lifetime = profile.lifetime
	emitter.Speed = profile.speed
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, profile.rise, 0)
	emitter.Rate = profile.rate
	emitter.Parent = root

	local brightness = profile.light
	if brightness then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = LIGHT_RANGE
		light.Brightness = brightness
		light.Shadows = false
		light.Parent = root
	end
end

return table.freeze(MutationFx)
