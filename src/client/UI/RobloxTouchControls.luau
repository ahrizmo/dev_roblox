--!strict
-- RobloxTouchControls : adapte le joystick et le bouton de saut de Roblox aux réglages du joueur (mode gaucher, taille).
-- Les scripts de Roblox ne sont pas modifiés : on déplace leurs éléments d'interface, sur cet écran seulement. La zone où le
-- doigt déclenche le joystick suit son cadre. Roblox remet ses propres valeurs quand l'écran change : elles sont alors
-- relevées puis adaptées de nouveau.

local Players = game:GetService("Players")

type Tracked = {
	object: GuiObject,
	resizable: boolean,
	position: UDim2, -- valeurs voulues par Roblox
	size: UDim2,
	writtenPosition: UDim2, -- dernières valeurs écrites ici
	writtenSize: UDim2,
}

local RobloxTouchControls = {}

local JUMP_BUTTON = "JumpButton"
-- Cadre du joystick, selon le type choisi par le joueur dans les réglages de Roblox
local STICK_FRAMES = { DynamicThumbstickFrame = true, ClassicThumbstickFrame = true, ThumbstickFrame = true }
local STICK_IMAGES = { ThumbstickStart = true, ThumbstickEnd = true }

local tracked: { Tracked } = {}
local leftHanded = false
local jumpScale = 1

local function scaled(value: UDim2, factor: number): UDim2
	return UDim2.new(value.X.Scale, value.X.Offset * factor, value.Y.Scale, value.Y.Offset * factor)
end

-- Position symétrique par rapport au milieu du parent (AnchorPoint en haut à gauche).
local function mirrored(position: UDim2, size: UDim2): UDim2
	return UDim2.new(
		1 - position.X.Scale - size.X.Scale,
		-position.X.Offset - size.X.Offset,
		position.Y.Scale,
		position.Y.Offset
	)
end

local function write(entry: Tracked)
	local position: UDim2 = entry.position
	local size: UDim2 = entry.size
	if entry.resizable then
		-- Position et taille multipliées ensemble : l'écart avec nos boutons, agrandis pareil, est gardé
		position = scaled(position, jumpScale)
		size = scaled(size, jumpScale)
	end
	if leftHanded then
		position = mirrored(position, size)
	end
	entry.writtenPosition, entry.writtenSize = position, size
	entry.object.Size = size
	entry.object.Position = position
end

-- Dessin du joystick au repos : ancré en bas du cadre (échelle Y = 1). Dès qu'un doigt le touche, Roblox le place en pixels
-- sous le doigt : on n'y touche plus.
local function placeStickImages(frame: Instance)
	for _, image in frame:GetChildren() do
		if STICK_IMAGES[image.Name] and image:IsA("GuiObject") and image.Position.Y.Scale == 1 then
			local x = math.abs(image.Position.X.Offset)
			image.Position =
				UDim2.new(if leftHanded then 1 else 0, if leftHanded then -x else x, 1, image.Position.Y.Offset)
		end
	end
end

local function track(object: GuiObject, resizable: boolean)
	local entry: Tracked = {
		object = object,
		resizable = resizable,
		position = object.Position,
		size = object.Size,
		writtenPosition = object.Position,
		writtenSize = object.Size,
	}
	table.insert(tracked, entry)
	local function onChanged()
		local changed = false
		if object.Size ~= entry.writtenSize then
			entry.size = object.Size
			changed = true
		end
		if object.Position ~= entry.writtenPosition then
			entry.position = object.Position
			changed = true
		end
		if changed then
			write(entry)
			if not resizable then
				task.defer(placeStickImages, object) -- Roblox vient aussi de replacer le dessin
			end
		end
	end
	object:GetPropertyChangedSignal("Size"):Connect(onChanged)
	object:GetPropertyChangedSignal("Position"):Connect(onChanged)
	object.Destroying:Connect(function()
		local index = table.find(tracked, entry)
		if index then
			table.remove(tracked, index)
		end
	end)
	write(entry)
end

local function onControl(object: Instance)
	if not object:IsA("GuiObject") then
		return
	end
	if object.Name == JUMP_BUTTON then
		track(object, true)
	elseif STICK_FRAMES[object.Name] then
		track(object, false)
		placeStickImages(object)
	end
end

local function onGui(gui: Instance)
	if gui.Name ~= "TouchGui" then
		return
	end
	local frame = gui:WaitForChild("TouchControlFrame", 10)
	if frame == nil then
		return
	end
	frame.ChildAdded:Connect(onControl)
	for _, object in frame:GetChildren() do
		onControl(object)
	end
end

function RobloxTouchControls.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.ChildAdded:Connect(onGui)
	for _, gui in playerGui:GetChildren() do
		task.spawn(onGui, gui)
	end
end

function RobloxTouchControls.configure(isLeftHanded: boolean, scale: number)
	leftHanded, jumpScale = isLeftHanded, scale
	for _, entry in tracked do
		write(entry)
		if not entry.resizable then
			placeStickImages(entry.object)
		end
	end
end

return RobloxTouchControls
