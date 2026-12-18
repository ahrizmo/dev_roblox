--!strict
-- GrappleVisual : affichage d'un tir de grappin (projectile, corde, effets), côté client uniquement.
-- Purement visuel : aucune décision de jeu n'est prise ici.
-- Cycle : Flying -> (Waiting) -> Hooked -> Retracting -> détruit, ou Flying -> Retracting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)

type GrappleStats = GrappleConfig.GrappleStats
type Phase = "Flying" | "Waiting" | "Hooked" | "Retracting" | "Destroyed"

export type GrappleVisual = {
	hook: (self: GrappleVisual, target: Model) -> (),
	retract: (self: GrappleVisual) -> (),
	destroy: (self: GrappleVisual) -> (),
}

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
		projectile:Destroy()
	end

	function visual.hook(_self: GrappleVisual, newTarget: Model)
		if phase == "Destroyed" or phase == "Retracting" then
			return
		end
		phase = "Hooked"
		hookedTarget = newTarget
		projectile.CFrame = CFrame.new(goalPosition())
		burst:Emit(30)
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
	end

	function visual.retract(_self: GrappleVisual)
		if phase == "Destroyed" or phase == "Retracting" then
			return
		end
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

	burst:Emit(8)
	return visual
end

return table.freeze(GrappleVisual)
