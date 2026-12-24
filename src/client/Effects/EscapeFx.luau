--!strict
-- EscapeFx : effets des méthodes de fuite des monstres (EscapeConfig) : départ, traînée, arrivée, butte de terre du
-- tunnel, leurres de la téléportation. Purement visuel et local ; les poses sont dans MonsterVisualsController.
-- Cubes et particules : outils de MonsterAttackFx (nombre réduit par QualityManager en effets réduits).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraShake = require(script.Parent.CameraShake)
local EscapeConfig = require(ReplicatedStorage.Shared.Config.EscapeConfig)
local MonsterAttackFx = require(script.Parent.MonsterAttackFx)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local SoundPlayer = require(script.Parent.SoundPlayer)

type EscapeDef = EscapeConfig.EscapeDef

export type Instance_ = {
	start: (self: Instance_, pose: string) -> (),
	update: (self: Instance_, now: number, hooked: number) -> (),
	stop: (self: Instance_) -> (),
	decoys: (self: Instance_, from: Vector3) -> (),
	destroy: (self: Instance_) -> (),
}

-- Traînée : une petite gerbe toutes les `interval` s. air : part du corps et non du sol.
type TrailDef = { interval: number, count: number, up: number, out: number, gravity: number, air: boolean }
local TRAILS: { [string]: TrailDef } = {
	Drift = { interval = 0.2, count = 2, up = 1, out = 2, gravity = 2, air = true },
	Roll = { interval = 0.15, count = 3, up = 6, out = 4, gravity = 30, air = false },
	Burrow = { interval = 0.1, count = 3, up = 8, out = 3, gravity = 35, air = false },
	Zigzag = { interval = 0.12, count = 3, up = 2, out = 2, gravity = -1, air = true },
	Shell = { interval = 0.12, count = 3, up = 4, out = 8, gravity = 25, air = false },
	Soar = { interval = 0.12, count = 2, up = 1, out = 2, gravity = 3, air = true },
	Charge = { interval = 0.1, count = 4, up = 8, out = 6, gravity = 35, air = false },
	Leap = { interval = 0.08, count = 3, up = 1, out = 2, gravity = 5, air = true },
	Takeoff = { interval = 0.12, count = 4, up = 1, out = 5, gravity = 8, air = true },
}
-- Méthodes dont le départ et l'arrivée soulèvent une onde au sol ; valeur = rayon, en largeurs de monstre.
local SHOCKS: { [string]: number } = { Burrow = 0.8, Soar = 1, Charge = 0.9, Leap = 1.2, Takeoff = 1.2 }
local MOUND_BLOCKS = 5
local DECOY_DURATION = 1.8 -- s
local DECOY_SPREAD = 7 -- studs entre deux leurres

-- Méthodes au ras du sol (terre remuée) ; les autres fendent l'air
local GROUND_POSES: { [string]: boolean } = { Burrow = true, Roll = true, Shell = true, Charge = true }

local EscapeFx = {}

local function mound(size: number, color: Color3): { Part }
	local parts: { Part } = {}
	for i = 1, MOUND_BLOCKS do
		local part = MonsterAttackFx.newCube(size * (if i == 1 then 0.75 else 0.4), color)
		part.Material = Enum.Material.Ground
		part.Parent = MonsterAttackFx.getFolder()
		parts[i] = part
	end
	return parts
end

-- Copie immobile du monstre (sans tags : ni animée, ni visable par le grappin).
local function cloneDecoy(model: Model): Model?
	local copy = model:Clone()
	local root = copy.PrimaryPart
	if root == nil then
		copy:Destroy()
		return nil
	end
	local all = copy:GetDescendants()
	table.insert(all, copy)
	for _, instance in all do
		for _, tag in CollectionService:GetTags(instance) do
			CollectionService:RemoveTag(instance, tag)
		end
		if instance:IsA("BasePart") then
			instance.CanCollide = false
			instance.CanQuery = false
			instance.CanTouch = false
		elseif instance:IsA("BillboardGui") then
			instance:Destroy() -- le nom trahirait le leurre deux fois
		end
	end
	root.Anchored = true
	return copy
end

function EscapeFx.new(model: Model, root: BasePart, def: MonsterConfig.MonsterDef): Instance_?
	local escape: EscapeDef? = EscapeConfig.get(def.id)
	if escape == nil then
		return nil
	end
	local escapeDef: EscapeDef = escape
	local colors: { Color3 } = {}
	for _, hex in escapeDef.colors do
		table.insert(colors, Color3.fromHex(hex))
	end
	local scale = root.Size.Y / def.hitbox.Y -- mutation « géant »
	local width = math.max(root.Size.X, root.Size.Z)
	local cubeSize = math.clamp(width * 0.09, 0.3, 1.4)
	local current: string? = nil
	local nextTrailAt = 0
	local moundParts: { Part }? = nil
	local decoys: { Model } = {}
	local destroyed = false

	local function ground(): Vector3
		return root.Position - Vector3.new(0, def.rootHeight * scale, 0)
	end

	local function clearMound()
		if moundParts then
			for _, part in moundParts do
				part:Destroy()
			end
			moundParts = nil
		end
	end

	local function spray(at: Vector3, count: number, up: number, out: number, gravity: number, duration: number)
		MonsterAttackFx.spray(at, root.CFrame.LookVector, {
			colors = colors,
			count = count,
			size = cubeSize,
			up = NumberRange.new(up * 0.5, up),
			out = NumberRange.new(out * 0.4, out),
			forward = -0.3,
			gravity = gravity,
			duration = duration,
		})
	end

	local function impact(pose: string)
		local at = ground()
		spray(at, 10, 12, 8, 32, 0.7)
		local shock = SHOCKS[pose]
		if shock then
			MonsterAttackFx.shockwave(at, {
				color = colors[1],
				radius = width * shock,
				cubes = 14,
				size = cubeSize,
			})
		end
		if pose == "Takeoff" or pose == "Charge" then
			local big = pose == "Takeoff"
			CameraShake.impulse(at, if big then 0.8 else 0.3, if big then 55 else 20)
		end
	end

	local fx = {} :: Instance_

	function fx.start(_self: Instance_, pose: string)
		clearMound()
		current = pose
		nextTrailAt = 0
		impact(pose)
		SoundPlayer.play(if GROUND_POSES[pose] then "MonsterBurrow" else "MonsterLeap", root)
		if pose == "Burrow" then
			moundParts = mound(width * 0.6, colors[1])
		end
	end

	function fx.update(_self: Instance_, now: number, hooked: number)
		local pose = current
		if pose == nil then
			return
		end
		local parts = moundParts
		if parts then
			-- Butte qui avance avec le monstre et s'efface s'il est accroché (il ressort alors de terre)
			local base = ground()
			for i, part in parts do
				local angle = i * 2.4 + now * 3
				local r = if i == 1 then 0 else width * 0.32
				local bump = math.abs(math.sin(now * 14 + i)) * 0.25
				part.CFrame = CFrame.new(base + Vector3.new(math.cos(angle) * r, bump, math.sin(angle) * r))
					* CFrame.Angles(i, angle, i * 0.7)
				part.Transparency = hooked
			end
		end
		local trail = TRAILS[pose]
		if trail and hooked < 0.05 and now >= nextTrailAt then
			nextTrailAt = now + trail.interval
			local at = if trail.air then root.Position else ground()
			spray(at, trail.count, trail.up, trail.out, trail.gravity, 0.6)
		end
	end

	function fx.stop(_self: Instance_)
		local pose = current
		current = nil
		clearMound()
		-- Une arrivée au sol se voit ; une course (Run) s'arrête simplement
		if pose and escapeDef.mode == "Arc" then
			impact(pose)
		end
	end

	-- Leurres laissés par une téléportation : ils tremblent sur place puis se défont en cubes.
	function fx.decoys(_self: Instance_, from: Vector3)
		for i = 1, escapeDef.decoys do
			local copy = cloneDecoy(model)
			local copyRoot = copy and copy.PrimaryPart
			if copy and copyRoot then
				table.insert(decoys, copy)
				local side = if i == 1 then 0 else DECOY_SPREAD * (if i % 2 == 0 then 1 else -1) * math.floor(i / 2)
				local home = root.CFrame.Rotation + from + root.CFrame.RightVector * side
				copyRoot.CFrame = home
				copy.Parent = MonsterAttackFx.getFolder()
				local start = os.clock()
				local connection: RBXScriptConnection? = nil
				connection = RunService.RenderStepped:Connect(function()
					local age = os.clock() - start
					if age < DECOY_DURATION and copy.Parent then
						local wobble = math.sin(age * 34) * 0.12 * (age / DECOY_DURATION)
						copyRoot.CFrame = home * CFrame.Angles(0, 0, wobble)
						return
					end
					if connection then
						connection:Disconnect()
					end
					if copy.Parent then
						spray(home.Position, 14, 9, 7, 28, 0.8)
						MonsterAttackFx.burstAt(home.Position, colors[2], 20, 9, 0.7)
					end
					copy:Destroy()
					local index = table.find(decoys, copy)
					if index then
						table.remove(decoys, index)
					end
				end)
			end
		end
	end

	function fx.destroy(_self: Instance_)
		if destroyed then
			return
		end
		destroyed = true
		current = nil
		clearMound()
		for _, copy in table.clone(decoys) do
			copy:Destroy()
		end
	end

	return fx
end

return EscapeFx
