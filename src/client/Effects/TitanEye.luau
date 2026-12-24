--!strict
-- TitanEye : regard de la tortue géante du hub (Port-Écaille), animé localement.
-- La pupille suit le personnage du joueur, la paupière cligne de temps en temps (les deux yeux ensemble) et se
-- plisse de contentement quand le joueur est tout près. Chaque joueur voit donc la tortue le regarder, lui.
-- Modèle (tag TitanEye, tools/studio/build_hub.luau) : LookVector du pivot = vers l'extérieur de la tête ;
-- enfants Pupil, Glint, Lid ; attributs PupilRange (studs) et LidHeight (paupière fermée, studs).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local QualityManager = require(script.Parent.QualityManager)

local TitanEye = {}

local VIEW_DISTANCE = 420 -- studs : l'œil fait 27 studs, il se voit de très loin
local FOLLOW_SPEED = 2.5 -- lenteur du regard (une très vieille tortue)
local BLINK_DURATION = 0.7 -- s
local BLINK_MIN, BLINK_MAX = 4, 9 -- s entre deux clignements
local CLOSE_DISTANCE = 45 -- studs : en deçà, l'œil se plisse
local CLOSE_LID = 0.35 -- part de l'œil couverte quand il se plisse

type Eye = {
	base: CFrame,
	pupil: BasePart,
	glint: BasePart,
	lid: BasePart,
	pupilRest: CFrame,
	glintRest: CFrame,
	lidRest: CFrame,
	lidSize: Vector3,
	range: number,
	lidHeight: number,
	look: Vector3, -- décalage courant de la pupille (repère de l'œil)
	squint: number,
}

local eyes: { [Instance]: Eye } = {}
local nextBlink = os.clock() + BLINK_MIN

local function number(value: unknown, default: number): number
	return if type(value) == "number" then value else default
end

function TitanEye.add(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	-- StreamingEnabled : les pièces peuvent arriver après le modèle
	task.spawn(function()
		local pupil = instance:WaitForChild("Pupil", 60)
		local glint = instance:WaitForChild("Glint", 60)
		local lid = instance:WaitForChild("Lid", 60)
		if not (pupil and glint and lid) or instance.Parent == nil or eyes[instance] then
			return
		end
		if not (pupil:IsA("BasePart") and glint:IsA("BasePart") and lid:IsA("BasePart")) then
			return
		end
		local base = instance:GetPivot()
		eyes[instance] = {
			base = base,
			pupil = pupil,
			glint = glint,
			lid = lid,
			pupilRest = base:ToObjectSpace(pupil.CFrame),
			glintRest = base:ToObjectSpace(glint.CFrame),
			lidRest = base:ToObjectSpace(lid.CFrame),
			lidSize = lid.Size,
			range = number(instance:GetAttribute("PupilRange"), 4),
			lidHeight = number(instance:GetAttribute("LidHeight"), 25),
			look = Vector3.zero,
			squint = 0,
		}
	end)
end

function TitanEye.remove(instance: Instance)
	eyes[instance] = nil
end

function TitanEye.update(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil or next(eyes) == nil then
		return
	end
	local now = os.clock()
	if now > nextBlink + BLINK_DURATION then
		nextBlink = now + BLINK_MIN + math.random() * (BLINK_MAX - BLINK_MIN)
	end
	local blink = if now > nextBlink then math.sin((now - nextBlink) / BLINK_DURATION * math.pi) else 0
	local maxDistance = if QualityManager.isLow() then QualityManager.getAnimationDistance() else VIEW_DISTANCE
	local character = Players.LocalPlayer.Character
	local target = if character then character:GetPivot().Position else camera.CFrame.Position
	local alpha = 1 - math.exp(-FOLLOW_SPEED * dt)
	for _, eye in eyes do
		if (eye.base.Position - camera.CFrame.Position).Magnitude > maxDistance then
			continue
		end
		local direction = eye.base:PointToObjectSpace(target)
		local flat = Vector3.new(direction.X, direction.Y, 0)
		-- Regard d'autant plus écarté que le joueur est sur le côté
		local wanted = if direction.Magnitude > 1 then flat / direction.Magnitude * eye.range else Vector3.zero
		eye.look = eye.look:Lerp(wanted, alpha)
		eye.pupil.CFrame = eye.base * CFrame.new(eye.look) * eye.pupilRest
		eye.glint.CFrame = eye.base * CFrame.new(eye.look) * eye.glintRest
		eye.squint += ((if direction.Magnitude < CLOSE_DISTANCE then CLOSE_LID else 0) - eye.squint) * alpha
		-- La paupière s'allonge vers le bas, son bord haut ne bouge pas
		local height = eye.lidSize.Y + (eye.lidHeight - eye.lidSize.Y) * math.max(blink, eye.squint)
		eye.lid.Size = Vector3.new(eye.lidSize.X, height, eye.lidSize.Z)
		eye.lid.CFrame = eye.base * eye.lidRest * CFrame.new(0, (eye.lidSize.Y - height) / 2, 0)
	end
end

return TitanEye
