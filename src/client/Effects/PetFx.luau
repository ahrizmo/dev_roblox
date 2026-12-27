--!strict
-- PetFx : bulle de flair, réactions aux captures et récompenses visuelles du lien d'un familier (local, décoratif).
-- Effets réduits : bulle, saut et orientation seulement ; ni aura, ni traînée, ni cœurs, ni éclats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MutationFx = require(script.Parent.MutationFx)
local QualityManager = require(script.Parent.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local AURA_LEVEL, TRAIL_LEVEL, AWAKE_LEVEL = 6, 8, 10
local SHARD_COUNT = 4 -- éclats en orbite d'un familier éveillé
local HEART_COUNT = 3
local HEART_TIME = 1.1

type Glow = { part: BasePart, color: Color3 }
type Fields = {
	root: BasePart,
	bubble: BillboardGui?,
	trail: Trail?,
	shards: { BasePart },
	glows: { Glow },
}

local PetFx = {}
PetFx.__index = PetFx

export type Fx = typeof(setmetatable({} :: Fields, PetFx))

-- À appeler après PetAnimator.new : les pièces ajoutées ici ne doivent pas être animées comme le corps.
function PetFx.new(model: Model, color: Color3, level: number): Fx?
	local root = model.PrimaryPart
	if root == nil then
		return nil
	end
	local fields: Fields = { root = root, bubble = nil, trail = nil, shards = {}, glows = {} }
	if level >= AURA_LEVEL then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		emitter.LightEmission = 0.8
		emitter.Shape = Enum.ParticleEmitterShape.Sphere
		emitter.Size = NumberSequence.new(0.22, 0)
		emitter.Transparency = NumberSequence.new(0.2, 1)
		emitter.Lifetime = NumberRange.new(0.8, 1.4)
		emitter.Speed = NumberRange.new(0.6, 1.4)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = 6
		emitter.Parent = root
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 7
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = root
	end
	if level >= TRAIL_LEVEL then
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position = Vector3.new(0, 0.35, 0)
		bottom.Position = Vector3.new(0, -0.35, 0)
		top.Parent, bottom.Parent = root, root
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, bottom
		trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		trail.LightEmission = 0.7
		trail.Transparency = NumberSequence.new(0.35, 1)
		trail.Lifetime = 0.5
		trail.FaceCamera = true
		trail.Parent = root
		fields.trail = trail
	end
	if level >= AWAKE_LEVEL then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
				table.insert(fields.glows, { part = part, color = part.Color })
			end
		end
		for _ = 1, SHARD_COUNT do
			local shard = Instance.new("Part")
			shard.Name = "Shard"
			shard.Size = Vector3.one * 0.18
			shard.Color = color
			shard.Material = Enum.Material.Neon
			shard.Anchored = true
			shard.CanCollide = false
			shard.CanQuery = false
			shard.CanTouch = false
			shard.CastShadow = false
			shard.Parent = model
			table.insert(fields.shards, shard)
		end
	end
	return setmetatable(fields, PetFx)
end

function PetFx.update(self: Fx, cframe: CFrame, t: number)
	local low = QualityManager.isLow()
	local trail = self.trail
	if trail then
		trail.Enabled = not low
	end
	for index, shard in self.shards do
		shard.Transparency = if low then 1 else 0
		if not low then
			local angle = t * 1.4 + index / SHARD_COUNT * 2 * math.pi
			local offset = Vector3.new(math.cos(angle) * 1.5, math.sin(t * 2 + index) * 0.35, math.sin(angle) * 1.5)
			shard.CFrame = CFrame.new(cframe.Position + offset) * CFrame.Angles(angle, angle, 0)
		end
	end
	local pulse = if low then 0 else (math.sin(t * 3) + 1) * 0.3
	for _, glow in self.glows do
		glow.part.Color = glow.color:Lerp(Color3.new(1, 1, 1), pulse)
	end
end

local function billboard(root: BasePart, size: number, height: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Adornee = root
	gui.Size = UDim2.fromOffset(size, size)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = root
	return gui
end

function PetFx.hideBubble(self: Fx)
	local bubble = self.bubble
	if bubble then
		bubble:Destroy()
		self.bubble = nil
	end
end

-- Bulle au-dessus du familier : icône de la cible, à la couleur de sa mutation ou de sa rareté.
function PetFx.showBubble(self: Fx, signal: Remotes.PetSignal, height: number)
	self:hideBubble()
	local color = if signal.mutation ~= ""
		then MutationFx.color(signal.mutation)
		elseif signal.rarity ~= "" then Theme.readable(RarityConfig.get(signal.rarity).color)
		else Theme.COLORS.ACCENT
	local gui = billboard(self.root, 46, height + 1)
	gui.Name = "SenseBubble"
	local disc = Instance.new("Frame")
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.2, 0.2)
	disc.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	disc.Parent = gui
	Theme.round(disc)
	Theme.outline(disc, color, 3)
	local icon = Theme.icon(disc, signal.icon, 26)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	TweenService:Create(
		disc,
		TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(0.84, 0.84) }
	):Play()
	self.bubble = gui
end

-- Petits cœurs qui s'envolent après une capture.
function PetFx.hearts(self: Fx, height: number)
	if QualityManager.isLow() then
		return
	end
	for index = 1, HEART_COUNT do
		local side = (index - (HEART_COUNT + 1) / 2) * 0.7
		local gui = billboard(self.root, 26, height + 0.4)
		gui.StudsOffset = Vector3.new(side, 0, 0)
		local heart = Theme.icon(gui, ":heart:", 22)
		heart.Size = UDim2.fromScale(1, 1)
		local info = TweenInfo.new(HEART_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, index * 0.1)
		TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, height + 2.2, 0) }):Play()
		TweenService:Create(heart, info, { ImageTransparency = 1 }):Play()
		task.delay(HEART_TIME + index * 0.1, function()
			gui:Destroy()
		end)
	end
end

return PetFx
