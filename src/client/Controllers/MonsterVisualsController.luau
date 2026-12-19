--!strict
-- MonsterVisualsController : animations procédurales des monstres, nom au-dessus, effet de téléportation.
-- Purement visuel et local : le serveur déplace le Root, le client anime les Motor6D (Transform) autour.
-- Au-delà de ANIMATION_DISTANCE, un monstre n'est plus animé (économie de calcul sur mobile).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Parent.UI.Theme)

type Joint = {
	motor: Motor6D,
	c0: CFrame,
	c0Inverse: CFrame,
	role: string,
	pivot: Vector3, -- point autour duquel tourne la part pour son rôle (par défaut : son centre)
	light: PointLight?,
}

type Animated = {
	model: Model,
	root: BasePart,
	def: MonsterConfig.MonsterDef,
	joints: { Joint },
	phase: number,
	lastPosition: Vector3,
	moving: number, -- 0 (immobile) .. 1 (en marche), lissé
	connections: { RBXScriptConnection },
}

local MonsterVisualsController = {}

local animated: { [Model]: Animated } = {}

local function emitBurst(position: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = position
	anchor.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(30)
	Debris:AddItem(anchor, 1.5)
end

local function createNameTag(root: BasePart, def: MonsterConfig.MonsterDef)
	local rarity = RarityConfig.get(def.rarity)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameTag"
	billboard.Adornee = root
	billboard.Size = UDim2.fromOffset(160, 36)
	billboard.StudsOffset = Vector3.new(0, def.hitbox.Y / 2 + 1.2, 0)
	billboard.MaxDistance = MonsterConfig.NAME_DISTANCE
	billboard.LightInfluence = 0
	billboard.Enabled = QualityManager.getShowNames()
	CollectionService:AddTag(billboard, QualityManager.NAME_TAG) -- tag local : réglage « noms des monstres »

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.RichText = true
	label.Text = `{def.displayName}\n<font color="#{rarity.color:ToHex()}">{rarity.displayName}</font>`
	label.TextColor3 = Color3.new(1, 1, 1)
	Theme.textOutline(label, 0.1)
	label.Font = Theme.FONT_BOLD
	label.TextScaled = true
	label.Parent = billboard
	billboard.Parent = root
end

local function untrack(model: Model)
	local entry = animated[model]
	if entry == nil then
		return
	end
	animated[model] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
end

local function track(instance: Instance)
	if not instance:IsA("Model") or animated[instance] then
		return
	end
	local model = instance
	local monsterId = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local def = if typeof(monsterId) == "string" then MonsterConfig.get(monsterId) else nil
	if def == nil then
		return
	end
	-- Les enfants peuvent arriver un peu après le Model (réplication).
	local root = model:WaitForChild("Root", 5)
	if root == nil or not root:IsA("BasePart") or model.Parent == nil then
		return
	end

	-- Les joints sont lus sur le Root (modèle Blender importé ou modèle en Parts) ; on attend qu'ils
	-- soient tous répliqués (JointCount, écrit par le serveur).
	local expected = root:GetAttribute("JointCount")
	local deadline = os.clock() + 5
	while
		typeof(expected) == "number"
		and #root:GetChildren() < expected
		and os.clock() < deadline
		and model.Parent ~= nil
	do
		task.wait(0.1)
	end

	local joints: { Joint } = {}
	for _, child in root:GetChildren() do
		local role = child:GetAttribute("Role")
		if child:IsA("Motor6D") and typeof(role) == "string" then
			local part = child.Part1
			local pivot = child:GetAttribute("Pivot")
			table.insert(joints, {
				motor = child,
				c0 = child.C0,
				c0Inverse = child.C0:Inverse(),
				role = role,
				pivot = if typeof(pivot) == "Vector3" then pivot else child.C0.Position,
				light = if part then part:FindFirstChildOfClass("PointLight") else nil,
			})
		end
	end

	createNameTag(root, def)
	local rarityColor = RarityConfig.get(def.rarity).color
	local entry: Animated = {
		model = model,
		root = root,
		def = def,
		joints = joints,
		phase = math.random() * 10,
		lastPosition = root.Position,
		moving = 0,
		connections = {},
	}
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.BLINK_FROM):Connect(function()
			local from = model:GetAttribute(Constants.TARGET_ATTRIBUTES.BLINK_FROM)
			if typeof(from) == "Vector3" then
				emitBurst(from, rarityColor)
			end
			task.defer(function() -- après réplication de la nouvelle position
				emitBurst(root.Position, rarityColor)
			end)
		end)
	)
	table.insert(
		entry.connections,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				untrack(model)
			end
		end)
	)
	animated[model] = entry
end

-- Mouvement global (rebond, flottement) selon le style d'animation du monstre.
local function bodyOffset(entry: Animated, t: number): CFrame
	local anim = entry.def.anim
	local wave = math.sin(t * anim.speed)
	if anim.style == "Hop" then
		local hop = math.abs(math.sin(t * anim.speed)) * anim.amplitude * entry.moving
		local breathe = math.sin(t * 2) * anim.amplitude * 0.1 * (1 - entry.moving)
		return CFrame.new(0, hop + breathe, 0)
	elseif anim.style == "Bob" then
		local amount = 0.4 + 0.6 * entry.moving
		return CFrame.new(0, wave * anim.amplitude * amount, 0) * CFrame.Angles(0, 0, wave * 0.1 * entry.moving)
	else -- Float
		return CFrame.new(0, wave * anim.amplitude, 0) * CFrame.Angles(0, 0, math.sin(t * anim.speed * 0.5) * 0.08)
	end
end

-- Rotation propre à un rôle, exprimée dans le repère du Root (autour du centre de la part).
local function roleRotation(role: string, t: number, moving: number): CFrame
	if role == "head" then
		return CFrame.Angles(0, 0, math.sin(t * 2.2) * 0.12)
	elseif role == "wingL" then
		return CFrame.Angles(0, 0, math.sin(t * 25) * 0.5)
	elseif role == "wingR" then
		return CFrame.Angles(0, 0, -math.sin(t * 25) * 0.5)
	elseif role == "legA" then
		return CFrame.Angles(math.sin(t * 10) * 0.5 * moving, 0, 0)
	elseif role == "legB" then
		return CFrame.Angles(-math.sin(t * 10) * 0.5 * moving, 0, 0)
	elseif role == "blink" then
		-- Clignement : les yeux rentrent dans le corps (vers +Z, l'arrière) 0,15 s toutes les 4 s.
		return if t % 4 < 0.15 then CFrame.new(0, 0, 0.15) else CFrame.identity
	elseif role == "swing" then
		return CFrame.Angles(math.sin(t * 2.6) * (0.12 + 0.18 * moving), 0, 0)
	end
	return CFrame.identity
end

local function animate(entry: Animated, now: number, dt: number)
	local position = entry.root.Position
	local speed = if dt > 0 then (position - entry.lastPosition).Magnitude / dt else 0
	entry.lastPosition = position
	local target = if speed > 0.5 and speed < 60 then 1 else 0 -- > 60 : téléportation, pas de la marche
	entry.moving += (target - entry.moving) * math.min(1, dt * 8)

	local t = now + entry.phase
	local body = bodyOffset(entry, t)
	for _, joint in entry.joints do
		local desired: CFrame
		if joint.role == "orbit" then
			desired = body * CFrame.Angles(0, t * 1.6, 0) * joint.c0 * CFrame.Angles(0, t * 3, 0)
		else
			-- Rotation du rôle autour de l'articulation (pivot), puis la part à sa place (C0)
			desired = body
				* CFrame.new(joint.pivot)
				* roleRotation(joint.role, t, entry.moving)
				* CFrame.new(-joint.pivot)
				* joint.c0
		end
		-- Part1 = Part0 * C0 * Transform : on en déduit le Transform qui donne la position voulue.
		joint.motor.Transform = joint.c0Inverse * desired
		local light = joint.light
		if light and joint.role == "glow" then
			light.Brightness = 1.3 + 0.7 * math.sin(t * 3)
		end
	end
end

local function onRenderStep(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local now = os.clock()
	local animationDistance = QualityManager.getAnimationDistance()
	for _, entry in animated do
		if (entry.root.Position - cameraPosition).Magnitude <= animationDistance then
			animate(entry, now, dt)
		else
			entry.lastPosition = entry.root.Position
		end
	end
end

function MonsterVisualsController.init() end

function MonsterVisualsController.start()
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.MONSTER):Connect(function(instance)
		task.spawn(track, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(Constants.TAGS.MONSTER):Connect(function(instance)
		if instance:IsA("Model") then
			untrack(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Constants.TAGS.MONSTER) do
		task.spawn(track, instance)
	end
	RunService.RenderStepped:Connect(onRenderStep)
end

return MonsterVisualsController
