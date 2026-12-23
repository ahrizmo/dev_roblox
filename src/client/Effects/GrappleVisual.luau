--!strict
-- GrappleVisual : affichage d'un tir de grappin (projectile, corde, effets), côté client uniquement.
-- Purement visuel : aucune décision de jeu n'est prise ici.
-- Cycle : Flying -> (Waiting) -> Hooked -> Reeling (capture réussie) ou Retracting -> détruit.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local QualityManager = require(script.Parent.QualityManager)

type GrappleStats = GrappleConfig.GrappleStats
type Phase = "Flying" | "Waiting" | "Hooked" | "Reeling" | "Retracting" | "Destroyed"

export type GrappleVisual = {
	hook: (self: GrappleVisual, target: Model) -> (),
	reel: (self: GrappleVisual, target: Model) -> (),
	retract: (self: GrappleVisual) -> (),
	setHidden: (self: GrappleVisual, hidden: boolean) -> (),
	destroy: (self: GrappleVisual) -> (),
}

-- Masque localement la vraie cible pendant que sa copie est attirée ; la réaffiche plus tard
-- (le serveur l'aura retirée du monde entre-temps, ou elle redevient visible si elle reste).
local function hideLocally(target: Model)
	local parts: { BasePart } = {}
	local guis: { BillboardGui } = {}
	for _, descendant in target:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = 1
			table.insert(parts, descendant)
		elseif descendant:IsA("BillboardGui") and descendant.Enabled then
			descendant.Enabled = false
			table.insert(guis, descendant)
		end
	end
	task.delay(CaptureConfig.REEL_IN_DURATION + 1, function()
		for _, part in parts do
			part.LocalTransparencyModifier = 0
		end
		for _, gui in guis do
			gui.Enabled = true
		end
	end)
end

-- Copie purement visuelle de la cible (sans tag, sans collisions, sans interface).
local function makeGhost(target: Model): Model?
	local wasArchivable = target.Archivable
	target.Archivable = true
	local ghost = target:Clone()
	target.Archivable = wasArchivable
	if ghost == nil then
		return nil
	end
	CollectionService:RemoveTag(ghost, Constants.TAGS.GRABBABLE)
	CollectionService:RemoveTag(ghost, Constants.TAGS.MONSTER) -- la copie ne doit pas être animée comme un monstre
	for _, descendant in ghost:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		elseif descendant:IsA("BillboardGui") or descendant:IsA("Script") or descendant:IsA("LocalScript") then
			descendant:Destroy()
		end
	end
	return ghost
end

local GrappleVisual = {}

local effectsFolder: Folder? = nil

local function getEffectsFolder(): Folder
	local folder = effectsFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "GrappleEffects"
		newFolder.Parent = Workspace
		effectsFolder = newFolder
		return newFolder
	end
	return folder
end

local function createBurst(parent: Attachment, color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(0.25, 0.45)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

-- startAttachment : point de départ de la corde (RopeAttachment de l'outil du tireur).
function GrappleVisual.new(
	startAttachment: Attachment,
	stats: GrappleStats,
	targetPoint: Vector3,
	target: Model?,
	travelTime: number
): GrappleVisual
	local phase: Phase = "Flying"
	local launchPosition = startAttachment.WorldPosition
	local elapsed = 0
	local hookedTarget: Model? = target
	local highlight: Highlight? = nil
	local hidden = false
	-- Attraction après capture
	local ghost: Model? = nil
	local reelStart = Vector3.zero
	local reelElapsed = 0

	local projectile = Instance.new("Part")
	projectile.Name = "GrappleProjectile"
	projectile.Shape = Enum.PartType.Ball
	projectile.Size = Vector3.one * GrappleConfig.PROJECTILE_SIZE
	projectile.Color = stats.projectileColor
	projectile.Material = Enum.Material.Neon
	projectile.Anchored = true
	projectile.CanCollide = false
	projectile.CanQuery = false
	projectile.CanTouch = false
	projectile.CastShadow = false
	projectile.CFrame = CFrame.new(launchPosition)

	local endAttachment = Instance.new("Attachment")
	endAttachment.Parent = projectile

	local beam = Instance.new("Beam")
	beam.Attachment0 = startAttachment
	beam.Attachment1 = endAttachment
	beam.Width0 = GrappleConfig.ROPE_WIDTH
	beam.Width1 = GrappleConfig.ROPE_WIDTH
	beam.Color = ColorSequence.new(stats.ropeColor)
	beam.LightEmission = 0.6
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = projectile

	local light = Instance.new("PointLight")
	light.Color = stats.projectileColor
	light.Range = 6
	light.Brightness = 1.5
	light.Parent = projectile

	if stats.trail then
		-- Style de corde rare : traînée lumineuse (dégradé corde -> projectile), purement visuel
		local top = Instance.new("Attachment")
		top.Position = Vector3.new(0, GrappleConfig.PROJECTILE_SIZE * 0.6, 0)
		top.Parent = projectile
		local bottom = Instance.new("Attachment")
		bottom.Position = Vector3.new(0, -GrappleConfig.PROJECTILE_SIZE * 0.6, 0)
		bottom.Parent = projectile
		local trail = Instance.new("Trail")
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.Color = ColorSequence.new(stats.ropeColor, stats.projectileColor)
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.Lifetime = 0.35
		trail.LightEmission = 1
		trail.FaceCamera = true
		trail.Parent = projectile
	end

	local burst = createBurst(endAttachment, stats.projectileColor)
	projectile.Parent = getEffectsFolder()

	local visual = {} :: GrappleVisual
	local connection: RBXScriptConnection? = nil

	local function goalPosition(): Vector3
		local part = hookedTarget and hookedTarget.PrimaryPart
		return if part then part.Position else targetPoint
	end

	local function clearHighlight()
		if highlight then
			highlight:Destroy()
			highlight = nil
		end
	end

	function visual.destroy(_self: GrappleVisual)
		if phase == "Destroyed" then
			return
		end
		phase = "Destroyed"
		if connection then
			connection:Disconnect()
		end
		clearHighlight()
		if ghost then
			ghost:Destroy()
			ghost = nil
		end
		projectile:Destroy()
	end

	function visual.hook(_self: GrappleVisual, newTarget: Model)
		if phase == "Destroyed" or phase == "Retracting" or phase == "Reeling" then
			return
		end
		phase = "Hooked"
		hookedTarget = newTarget
		projectile.CFrame = CFrame.new(goalPosition())
		burst:Emit(QualityManager.burstCount(30))
		light.Brightness = 4
		light.Range = 10

		clearHighlight()
		local newHighlight = Instance.new("Highlight")
		newHighlight.FillTransparency = 0.7
		newHighlight.FillColor = stats.projectileColor
		newHighlight.OutlineColor = Color3.new(1, 1, 1)
		newHighlight.Adornee = newTarget
		newHighlight.Parent = projectile
		highlight = newHighlight
		newHighlight.Enabled = not hidden
	end

	-- Masque corde, projectile et surbrillance pendant la scène de capture, qui dessine son propre câble.
	function visual.setHidden(_self: GrappleVisual, value: boolean)
		if phase == "Destroyed" then
			return
		end
		hidden = value
		projectile.LocalTransparencyModifier = if value then 1 else 0
		beam.Enabled = not value
		if highlight then
			highlight.Enabled = not value
		end
	end

	-- Capture réussie : une copie de la cible rétrécit et file le long de la corde jusqu'au grappin.
	function visual.reel(self: GrappleVisual, reelTarget: Model)
		if phase == "Destroyed" or phase == "Retracting" or phase == "Reeling" then
			return
		end
		local copy = makeGhost(reelTarget)
		if copy == nil then
			self:retract()
			return
		end
		self:setHidden(false)
		phase = "Reeling"
		hookedTarget = nil
		clearHighlight()
		hideLocally(reelTarget)
		reelStart = copy:GetPivot().Position
		reelElapsed = 0
		copy.Parent = getEffectsFolder()
		ghost = copy
		burst:Emit(QualityManager.burstCount(20))
	end

	function visual.retract(self: GrappleVisual)
		if phase == "Destroyed" or phase == "Retracting" or phase == "Reeling" then
			return
		end
		self:setHidden(false)
		phase = "Retracting"
		hookedTarget = nil
		light.Brightness = 1.5
		light.Range = 6
		clearHighlight()
	end

	connection = RunService.RenderStepped:Connect(function(dt: number)
		if startAttachment.Parent == nil then
			-- L'outil a disparu (rangé, joueur mort) : plus de point d'ancrage pour la corde.
			visual:destroy()
			return
		end

		if phase == "Flying" then
			elapsed += dt
			local alpha = if travelTime > 0 then math.min(elapsed / travelTime, 1) else 1
			projectile.CFrame = CFrame.new(launchPosition:Lerp(goalPosition(), alpha))
			if alpha >= 1 then
				phase = "Waiting" -- en attente de la réponse du serveur (accroché ou raté)
			end
		elseif phase == "Waiting" or phase == "Hooked" then
			projectile.CFrame = CFrame.new(goalPosition())
		elseif phase == "Reeling" then
			local copy = ghost
			reelElapsed += dt
			local alpha = math.min(reelElapsed / CaptureConfig.REEL_IN_DURATION, 1)
			local eased = alpha * alpha -- accélère en approchant du grappin
			local position = reelStart:Lerp(startAttachment.WorldPosition, eased)
			projectile.CFrame = CFrame.new(position)
			if copy then
				copy:ScaleTo(math.max(0.05, 1 - 0.95 * eased))
				copy:PivotTo(CFrame.new(position) * CFrame.Angles(0, eased * math.pi * 4, 0))
			end
			if alpha >= 1 then
				-- Éclat final au grappin : on cache tout, puis on détruit après la fin des particules.
				if copy then
					copy:Destroy()
					ghost = nil
				end
				phase = "Destroyed"
				if connection then
					connection:Disconnect()
				end
				projectile.Transparency = 1
				beam.Enabled = false
				light.Enabled = false
				burst:Emit(QualityManager.burstCount(25))
				task.delay(0.5, function()
					projectile:Destroy()
				end)
			end
		elseif phase == "Retracting" then
			local home = startAttachment.WorldPosition
			local offset = home - projectile.Position
			local step = GrappleConfig.RETRACT_SPEED * dt
			if offset.Magnitude <= step then
				visual:destroy()
			else
				projectile.CFrame = CFrame.new(projectile.Position + offset.Unit * step)
			end
		end
	end)

	burst:Emit(QualityManager.burstCount(8))
	return visual
end

return table.freeze(GrappleVisual)
