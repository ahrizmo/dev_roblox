--!strict
-- ZoneUnlockButton : borne avec un gros bouton, à l'entrée du parcours d'un monde (côté hub), pour débloquer ce monde.
-- Le modèle est le même pour tous les joueurs ; LobbyController adapte le texte et la couleur à chacun (ouvert / verrouillé).
-- L'invite est posée et traitée par LobbyService (le serveur décide).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)

local ZoneUnlockButton = {}

-- Quai de départ : 16 studs de large, arche de 13 studs. La borne est sous l'arche, à gauche ; le passage reste libre
-- (le panneau du parcours est à droite).
local SIDE = -4.7
local BACK = 1
local STONE = Color3.fromRGB(104, 112, 138)
local STONE_DARK = Color3.fromRGB(58, 64, 88)
local BOARD = Color3.fromRGB(22, 33, 66)

local function newPart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

-- `start` : sol du départ du parcours, tourné vers le monde. Renvoie le modèle et le bouton (support de l'invite).
function ZoneUnlockButton.build(start: CFrame, name: string): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = `UnlockButton_{name}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- le client en modifie les pièces

	-- Posée sur le sol réel
	local frame = start * CFrame.new(SIDE, 0, BACK)
	local hit = Workspace:Raycast(frame.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0))
	if hit then
		frame += Vector3.new(0, hit.Position.Y - frame.Position.Y, 0)
	end

	newPart(model, "Foot", Vector3.new(3.4, 0.6, 3.4), frame * CFrame.new(0, 0.3, 0), STONE_DARK)
	newPart(model, "Column", Vector3.new(2.4, 2.2, 2.4), frame * CFrame.new(0, 1.7, 0), STONE)
	newPart(model, "Rim", Vector3.new(2.9, 0.4, 2.9), frame * CFrame.new(0, 3, 0), STONE_DARK)
	local button = newPart(
		model,
		"Button",
		Vector3.new(1.9, 0.5, 1.9),
		frame * CFrame.new(0, 3.45, 0),
		Color3.fromRGB(230, 50, 50)
	)
	button.Material = Enum.Material.Neon

	-- Panneau derrière le bouton, tourné vers le joueur qui arrive du hub
	newPart(model, "Post", Vector3.new(0.6, 6.6, 0.6), frame * CFrame.new(0, 3.3, -1.95), STONE_DARK)
	local board = newPart(
		model,
		"Board",
		Vector3.new(5.2, 2.6, 0.4),
		frame * CFrame.new(0, 6.9, -1.4) * CFrame.Angles(0, math.pi, 0),
		BOARD
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PortalSign"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 1, -12)
	label.Position = UDim2.fromOffset(8, 6)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = gui
	return model, button
end

return table.freeze(ZoneUnlockButton)
