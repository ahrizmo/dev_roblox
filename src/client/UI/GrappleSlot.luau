--!strict
-- GrappleSlot : case du grappin en bas de l'écran (remplace la barre d'objets de Roblox).
-- Image 3D du grappin équipé, liseré à la couleur de sa rareté, cadre doré quand il est en main, cadenas en zone sûre.
-- Affichage seul : GrappleController décide quoi montrer et quoi faire au clic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)

local SIZE = 58
local BOTTOM = 8 -- la case reste sous la barre d'endurance (84) et le panneau de capture (70)
local PREVIEW_MARGIN = 4
local STEEL_TOP, STEEL_BOTTOM = Color3.fromRGB(214, 224, 244), Color3.fromRGB(92, 104, 142) -- comme Theme.metal

export type State = "Hidden" | "Stored" | "Held" | "Locked"

local GrappleSlot = {}

local button: TextButton? = nil
local holder: Frame? = nil
local rim: UIStroke? = nil
local lock: TextLabel? = nil
local shownState: State? = nil
local shownGrapple: string? = nil

function GrappleSlot.mount(playerGui: PlayerGui, onActivated: () -> ())
	if button then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GrappleSlot"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Theme.autoScale(gui)

	local slot = Instance.new("TextButton")
	slot.Name = "Slot"
	slot.AnchorPoint = Vector2.new(0.5, 1)
	slot.Position = UDim2.new(0.5, 0, 1, -BOTTOM)
	slot.Size = UDim2.fromOffset(SIZE, SIZE)
	slot.AutoButtonColor = false
	slot.Selectable = false -- la manette a son propre bouton
	slot.Text = ""
	slot.Visible = false
	slot.Parent = gui
	local inner, stroke = Theme.metal(slot, 14)
	Theme.pressEffect(slot)

	local preview = Instance.new("Frame")
	preview.Name = "Preview"
	preview.Size = UDim2.fromScale(1, 1)
	preview.BackgroundTransparency = 1
	preview.ZIndex = 2
	preview.Parent = inner

	local padlock = Theme.icon(inner, "🔒", 26)
	padlock.AnchorPoint = Vector2.new(0.5, 0.5)
	padlock.Position = UDim2.fromScale(0.5, 0.5)
	padlock.ZIndex = 4
	padlock.Visible = false

	-- Pastille de la touche : « 1 » au clavier, « L1 » à la manette, rien en tactile
	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.fromOffset(5, 5)
	key.Size = UDim2.fromOffset(22, 22)
	key.BackgroundColor3 = Theme.COLORS.BLUE
	key.Font = Theme.FONT_TITLE
	key.TextSize = 14
	key.TextColor3 = Theme.COLORS.TEXT
	key.ZIndex = 5
	key.Parent = slot
	Theme.round(key)
	Theme.outline(key, nil, 2)
	Theme.stroke(key, 1.5)
	local function syncKey()
		local input = UserInputService.PreferredInput
		key.Visible = input ~= Enum.PreferredInput.Touch
		key.Text = if input == Enum.PreferredInput.Gamepad then "L1" else "1"
	end
	syncKey()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(syncKey)

	slot.Activated:Connect(function()
		onActivated()
	end)
	gui.Parent = playerGui
	button = slot
	holder = preview
	rim = stroke
	lock = padlock
end

function GrappleSlot.setState(state: State)
	local slot, preview, padlock = button, holder, lock
	if slot == nil or preview == nil or padlock == nil or state == shownState then
		return
	end
	shownState = state
	slot.Visible = state ~= "Hidden"
	padlock.Visible = state == "Locked"
	local held = state == "Held"
	slot.Position = UDim2.new(0.5, 0, 1, if held then -BOTTOM - 4 else -BOTTOM)
	if held then
		Theme.gradient(slot, Theme.lighten(Theme.COLORS.GOLD, 0.45), Theme.COLORS.ORANGE)
	else
		Theme.gradient(slot, STEEL_TOP, STEEL_BOTTOM)
	end
	local view = preview:FindFirstChildWhichIsA("ViewportFrame")
	if view then
		view.ImageTransparency = if state == "Locked" then 0.6 else 0
	end
end

-- Modèle publié par le serveur quelques secondes après le démarrage ; icône en attendant.
local function drawPreview(preview: Frame, grappleId: string)
	preview:ClearAllChildren()
	ModelPreview.grappleThumb(preview, grappleId, SIZE - 6 - 2 * PREVIEW_MARGIN, PREVIEW_MARGIN)
	local view = preview:FindFirstChildWhichIsA("ViewportFrame")
	if view then
		view.ImageTransparency = if shownState == "Locked" then 0.6 else 0
	else
		local icon = Theme.icon(preview, "🪝", 36)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
	end
end

function GrappleSlot.setGrapple(grappleId: string)
	local preview, stroke = holder, rim
	local def = GrappleConfig.GRAPPLES[grappleId]
	if preview == nil or stroke == nil or def == nil or grappleId == shownGrapple then
		return
	end
	shownGrapple = grappleId
	stroke.Color = Theme.readable(RarityConfig.get(def.rarity).color)
	stroke.Thickness = 2
	if ReplicatedStorage:FindFirstChild(Constants.GRAPPLE_PREVIEWS) and game:IsLoaded() then
		drawPreview(preview, grappleId)
		return
	end
	drawPreview(preview, "") -- icône
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		if ReplicatedStorage:WaitForChild(Constants.GRAPPLE_PREVIEWS, 60) == nil then
			return
		end
		task.wait(1) -- laisse arriver toutes les pièces : un aperçu incomplet resterait en mémoire
		if shownGrapple == grappleId then
			drawPreview(preview, grappleId)
		end
	end)
end

return GrappleSlot
