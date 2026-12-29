--!strict
-- IdlePoser : joue l'attente propre d'un monstre (IdleMotion) sur un modèle d'aperçu (ReplicatedStorage.MonsterPreviews),
-- sans articulations ni Root : stand de la Boutique au hub, aperçu de la fenêtre Boutique. Même mouvement qu'un monstre
-- posé (MonsterVisualsController), sans ses effets. L'appelant décide quand mettre à jour (visible, assez près).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local IdleMotion = require(ReplicatedStorage.Shared.Modules.IdleMotion)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local TailMotion = require(ReplicatedStorage.Shared.Modules.TailMotion)

type Piece = {
	part: BasePart,
	rest: CFrame,
	pivot: Vector3,
	group: string,
	axis: Vector3?, -- roue d'horloge : axe unitaire
	spin: number, -- et sa vitesse relative
	carrier: string?, -- groupe qui la porte (VoxelRig.follow)
	carrierPivot: Vector3,
	chain: number?, -- queue articulée : rang du segment (VoxelRig.chain)
}

local IdlePoser = {}
IdlePoser.__index = IdlePoser

local ORBIT_SPIN, HALO_SPIN = 1.2, 0.35 -- rad / s, comme un monstre posé
local ORBIT_SWAY = 0.3 -- rad : cubes qui se balancent au lieu de tourner
local WHEEL_SPIN, WHEEL_RUSH = 0.55, 0.7 -- rad / s : roues au repos, élan pendant un geste
local TAIL_REST: TailMotion.State = { moving = 0, hooked = 0, react = 0, reactProgress = 0 }
local FIRST_GESTURE = 1.5 -- s avant le premier geste

export type Poser = typeof(setmetatable(
	{} :: {
		idle: string,
		height: number,
		pieces: { Piece },
		haloCenter: Vector3,
		tail: { [number]: Vector3 }, -- articulation de chaque segment de queue
		tailLength: number,
		center: Vector3, -- centre du monstre, repère du modèle publié
		orbit: number,
		wheels: number,
		sway: boolean,
		clock: number,
		rest: number,
	},
	IdlePoser
))

-- `sway` : les cubes se balancent sur place, pour ne pas passer devant un panneau posé tout près.
-- `model` doit encore être à la place et à la taille où le serveur l'a publié. nil : ce monstre n'a pas d'attente propre.
function IdlePoser.new(model: Instance, monsterId: string, sway: boolean?): Poser?
	local def = MonsterConfig.get(monsterId)
	local idle = def and def.anim.idle
	if def == nil or idle == nil then
		return nil
	end
	local center = Vector3.new(0, def.rootHeight, 0)
	local rig = def.rig
	local axes: { [string]: Vector3 } = if rig then rig.axes or {} else {}
	local follow: { [string]: string } = if rig then rig.follow or {} else {}
	local chain: { [string]: number } = if rig then rig.chain or {} else {}
	local tail: { [number]: Vector3 } = {}
	local tailLength = 0
	local pivots: { [string]: Vector3 } = {}
	local pieces: { Piece } = {}
	local haloCenter = Vector3.zero
	for _, part in model:GetDescendants() do
		local pivot = part:GetAttribute(Constants.PREVIEW_PIVOT)
		if part:IsA("BasePart") and typeof(pivot) == "Vector3" then
			local group = string.match(part.Name, `^{monsterId}_(%w+)`) or ""
			local rest = part.CFrame - center
			if group == "Halo" and not string.find(part.Name, "Glow") then
				haloCenter = rest.Position
			end
			local axis = axes[group]
			local rank = if string.match(group, "%d$") then chain[group] else nil -- queue d'un bloc : IdleMotion
			if rank then
				tail[rank] = pivot - center
				tailLength = math.max(tailLength, rank + 1)
			end
			table.insert(pieces, {
				part = part,
				rest = rest,
				pivot = pivot - center,
				group = group,
				axis = if axis then axis.Unit else nil,
				spin = if axis then axis.Magnitude else 0,
				carrier = follow[group],
				carrierPivot = Vector3.zero,
				chain = rank,
			})
			pivots[group] = pivot - center
		end
	end
	if #pieces == 0 then
		return nil
	end
	for _, piece in pieces do
		local carrierPivot = piece.carrier and pivots[piece.carrier]
		if carrierPivot then
			piece.carrierPivot = carrierPivot
		else
			piece.carrier = nil
		end
	end
	return setmetatable({
		idle = idle,
		height = def.hitbox.Y,
		pieces = pieces,
		haloCenter = haloCenter,
		tail = tail,
		tailLength = tailLength,
		center = center,
		orbit = 0,
		wheels = 0,
		sway = sway == true,
		clock = 0,
		rest = IdleMotion.PAUSE - FIRST_GESTURE,
	}, IdlePoser)
end

local function around(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

-- `frame` : où placer l'origine du modèle publié ; `scale` : sa taille affichée.
function IdlePoser.update(self: Poser, dt: number, frame: CFrame, scale: number)
	self.clock += dt
	self.rest += dt
	local rush = IdleMotion.rush(self.idle, self.rest)
	self.orbit += dt * (ORBIT_SPIN + rush)
	self.wheels += dt * (WHEEL_SPIN + WHEEL_RUSH * rush)
	local orbit = if self.sway then ORBIT_SWAY * math.sin(self.orbit * 0.6) else self.orbit
	local height = self.height
	local function pose(offset: IdleMotion.Offset?): CFrame
		if offset == nil then
			return CFrame.identity
		end
		return CFrame.new(offset.x * height, offset.y * height, offset.z * height)
			* CFrame.Angles(offset.pitch, offset.yaw, offset.roll)
	end
	local groups: { [string]: CFrame } = {}
	local function groupPose(group: string): CFrame
		local known = groups[group]
		if known == nil then
			known = pose(IdleMotion.group(self.idle, group, self.clock, self.rest, 1))
			groups[group] = known
		end
		return known
	end
	local body = pose(IdleMotion.body(self.idle, self.clock, self.rest, 1))
	local root = frame * CFrame.new(self.center * scale)
	-- Chaque segment de queue suit les rotations de ceux qui le précèdent
	local tailFrames: { [number]: CFrame } = {}
	local bent = CFrame.identity
	for rank = 0, self.tailLength - 1 do
		local pivot = self.tail[rank]
		if pivot then
			local yaw, pitch =
				TailMotion.angles(rank, self.tailLength, self.clock * TailMotion.speed(0), self.clock, TAIL_REST)
			bent *= around(pivot, CFrame.Angles(pitch, yaw, 0))
		end
		tailFrames[rank] = bent
	end
	for _, piece in self.pieces do
		local group = piece.group
		local own: CFrame
		if group == "Halo" then -- tenu par la tête, il tourne en plus autour de son centre
			own = around(piece.pivot, groupPose("Head"))
				* around(self.haloCenter, groupPose("Halo") * CFrame.Angles(0, self.clock * HALO_SPIN, 0))
		elseif piece.chain then
			own = tailFrames[piece.chain]
		elseif group == "Orbit" then
			own = around(piece.pivot, CFrame.Angles(0, orbit, 0))
		elseif piece.axis then
			own = around(piece.pivot, CFrame.fromAxisAngle(piece.axis, self.wheels * piece.spin))
		else
			own = around(piece.pivot, groupPose(group))
		end
		if piece.carrier then
			own = around(piece.carrierPivot, groupPose(piece.carrier)) * own
		end
		local placed = body * own * piece.rest
		piece.part.CFrame = root * (placed.Rotation + placed.Position * scale)
	end
end

return IdlePoser
