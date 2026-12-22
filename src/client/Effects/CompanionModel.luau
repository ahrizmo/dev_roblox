--!strict
-- CompanionModel : modèles locaux des familiers et des montures (décor pur : ancrés, sans collision ni visée).
-- Modèle de ReplicatedStorage.<dossier>.<id> s'il existe (avec un PrimaryPart), sinon blocs provisoires.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CompanionModel = {}

export type Block = { size: Vector3, position: Vector3, color: Color3 }

-- Le premier bloc est le corps (PrimaryPart).
local function fromBlocks(blocks: { Block }): Model
	local model = Instance.new("Model")
	for _, block in blocks do
		local part = Instance.new("Part")
		part.Size = block.size
		part.CFrame = CFrame.new(block.position)
		part.Color = block.color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		model.PrimaryPart = model.PrimaryPart or part
	end
	return model
end

function CompanionModel.build(folderName: string, id: string, placeholder: { Block }): Model
	local models = ReplicatedStorage:FindFirstChild(folderName)
	local source = models and models:FindFirstChild(id)
	local model = if source
			and source:IsA("Model")
			and source.PrimaryPart
		then source:Clone()
		else fromBlocks(placeholder)
	model.Name = id
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			instance.Anchored = true
			instance.CanCollide = false
			instance.CanQuery = false -- ne gêne pas la visée du grappin
			instance.CanTouch = false
			instance.CastShadow = false
		end
	end
	return model
end

return CompanionModel
