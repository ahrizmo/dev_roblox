--!strict
-- PiecePool : réserve de pièces 3D réutilisées pour les effets d'attaque (Effects/KrakenAttackFx) : une seule boucle, nombre
-- plafonné selon la qualité. Une pièce est tirée d'un modèle publié par le serveur (NexusFxBuilder), sinon c'est un bloc.
-- Kinds sans modèle : Block, Rod (cylindre, axe X), Ball et Light (lumière seule).

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local NexusFxData = require(ReplicatedStorage.Shared.Config.NexusFxData)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)
local QualityManager = require(script.Parent.QualityManager)

export type Step = (BasePart, number, number) -> () -- pièce, avancée 0..1, secondes
export type Look = { color: Color3?, dark: boolean? }
type Active = { part: BasePart, kind: string, start: number, life: number, step: Step }

export type Data = { read FOLDER: string, read TEXTURE: string, read PIECES: { [string]: NexusFxData.Piece } }
export type Pool = {
	-- Joue `step` sur une pièce pendant `life` secondes, après `delay` (rien si le plafond est atteint)
	draw: (kind: string, look: Look, life: number, delay: number, step: Step) -> (),
	-- Place une pièce : taille d'origine × échelle
	put: (part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?) -> (),
	-- Nombre d'éléments réduit selon la qualité (au moins 1)
	amount: (count: number) -> number,
	-- Pièce posée à part, jamais recyclée (préchargement de la texture)
	loose: (kind: string) -> BasePart,
}

local HIDDEN = CFrame.new(0, -5000, 0)
local COUNT_FACTOR: { [QualityConfig.Level]: number } = { full = 1, low = 0.5, minimal = 0.3 }

local PiecePool = {}

function PiecePool.new(name: string, data: Data, budget: { [QualityConfig.Level]: number }): Pool
	local folder: Folder? = nil
	local free: { [string]: { BasePart } } = {}
	local active: { Active } = {}

	local function getFolder(): Folder
		local existing = folder
		if existing and existing.Parent then
			return existing
		end
		local created = Instance.new("Folder")
		created.Name = name
		created.Parent = Workspace
		folder = created
		return created
	end

	local function loose(kind: string): BasePart
		local templates = ReplicatedStorage:FindFirstChild(data.FOLDER)
		local template = if templates then templates:FindFirstChild(kind) else nil
		local part: BasePart
		if template and template:IsA("MeshPart") then
			part = template:Clone()
		else
			local block = Instance.new("Part")
			block.Shape = if kind == "Rod"
				then Enum.PartType.Cylinder
				elseif kind == "Ball" then Enum.PartType.Ball
				else Enum.PartType.Block
			if kind == "Light" then
				Instance.new("PointLight").Parent = block
			end
			part = block
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false -- ne gêne ni la visée du grappin ni la fiche au survol
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = getFolder()
		return part
	end

	local function release(piece: Active)
		piece.part.CFrame = HIDDEN
		piece.part.Transparency = 1
		local point = piece.part:FindFirstChildOfClass("PointLight")
		if point then
			point.Enabled = false
		end
		table.insert(free[piece.kind], piece.part)
	end

	local function draw(kind: string, look: Look, life: number, delay: number, step: Step)
		if #active >= budget[QualityManager.getLevel()] or life <= 0 then
			return
		end
		local stock = free[kind]
		if stock == nil then
			stock = {}
			free[kind] = stock
		end
		local part = table.remove(stock) or loose(kind)
		local piece = data.PIECES[kind]
		-- Les pièces texturées gardent leur matière ; le reste est une lueur, ou de la matière sombre
		if piece == nil or piece.glow then
			part.Material = if look.dark then Enum.Material.SmoothPlastic else Enum.Material.Neon
			part.Color = look.color or Color3.new(1, 1, 1)
		end
		part.Transparency = 1
		part.CFrame = HIDDEN
		table.insert(active, { part = part, kind = kind, start = os.clock() + delay, life = life, step = step })
	end

	local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
		local piece = data.PIECES[kind]
		local size = if piece then piece.size else Vector3.one
		local wanted = if typeof(scale) == "number" then size * scale else size * (scale :: Vector3)
		part.Size = Vector3.new(math.max(0.02, wanted.X), math.max(0.02, wanted.Y), math.max(0.02, wanted.Z))
		part.CFrame = frame
		part.Transparency = clear or 0
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local index = 1
		while index <= #active do
			local piece = active[index]
			local t = now - piece.start
			if t >= piece.life then
				release(piece)
				active[index] = active[#active]
				active[#active] = nil
			else
				if t >= 0 then
					piece.step(piece.part, t / piece.life, t)
				end
				index += 1
			end
		end
	end)

	-- Formes et texture téléchargées d'avance
	task.spawn(function()
		local templates = ReplicatedStorage:WaitForChild(data.FOLDER, 60)
		if templates then
			local texture = Instance.new("Decal")
			texture.Texture = data.TEXTURE
			ContentProvider:PreloadAsync({ templates, texture })
			texture:Destroy()
		end
	end)

	return {
		draw = draw,
		put = put,
		amount = function(count: number): number
			return math.max(1, math.round(count * COUNT_FACTOR[QualityManager.getLevel()]))
		end,
		loose = loose,
	}
end

return table.freeze(PiecePool)
