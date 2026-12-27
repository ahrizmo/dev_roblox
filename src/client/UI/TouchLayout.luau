--!strict
-- TouchLayout : place des boutons du pouce droit (gauche en mode gaucher) sur écran tactile, autour du bouton de saut de Roblox.
-- Seul endroit où ces positions sont écrites : deux boutons ne peuvent plus se chevaucher sans qu'on le voie ici.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type Spot = "Main" | "Side" | "Upper" | "Outer" | "Pull"
type Place = { x: number, y: number, size: number } -- centre depuis le coin bas droit, diamètre (pixels)

local TouchLayout = {}

-- Bouton de saut de Roblox : 70 px, centre (-60, -55) sur téléphone ; 120 px, centre (-110, -150) sur tablette
local SMALL_SCREEN = 500 -- petit côté de l'écran, même seuil que Roblox
local PHONE: { [Spot]: Place } = {
	Main = { x = -154, y = -56, size = 82 }, -- grappin : sortir, puis LANCER
	Side = { x = -226, y = -34, size = 46 }, -- ranger le grappin
	Upper = { x = -58, y = -128, size = 56 }, -- courir
	Outer = { x = -126, y = -134, size = 52 }, -- monture
	Pull = { x = -156, y = -68, size = 104 }, -- TIRER (pendant une capture, seul avec le saut)
}
local TABLET: { [Spot]: Place } = {
	Main = { x = -250, y = -116, size = 118 },
	Side = { x = -350, y = -84, size = 62 },
	Upper = { x = -108, y = -262, size = 76 },
	Outer = { x = -206, y = -238, size = 72 },
	Pull = { x = -256, y = -130, size = 146 },
}

function TouchLayout.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local listeners: { () -> () } = {}
local leftHanded = false
local sizeScale = 1

-- Réglages du joueur (Options). Tout est agrandi depuis le coin de l'écran, saut compris (RobloxTouchControls) : les écarts
-- entre les boutons sont gardés.
function TouchLayout.configure(isLeftHanded: boolean, scale: number)
	if isLeftHanded == leftHanded and scale == sizeScale then
		return
	end
	leftHanded, sizeScale = isLeftHanded, scale
	for _, callback in listeners do
		callback()
	end
end

function TouchLayout.isLeftHanded(): boolean
	return leftHanded
end

-- Téléphone (par opposition à la tablette)
function TouchLayout.isPhone(): boolean
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(800, 360)
	return TouchLayout.isTouch() and math.min(view.X, view.Y) <= SMALL_SCREEN
end

-- Pose un élément (AnchorPoint au centre). `guiScale` : échelle de son ScreenGui (Theme.autoScale), 1 sinon.
function TouchLayout.place(object: GuiObject, spot: Spot, guiScale: number?)
	local scale = (guiScale or 1) / sizeScale
	local place = (if TouchLayout.isPhone() then PHONE else TABLET)[spot]
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position =
		UDim2.new(if leftHanded then 0 else 1, (if leftHanded then -place.x else place.x) / scale, 1, place.y / scale)
	object.Size = UDim2.fromOffset(place.size / scale, place.size / scale)
end

-- Marge sous un élément centré en bas de l'écran, large de `widthRatio` × l'écran (au moins `minWidth` pixels), quand les
-- boutons `spots` sont affichés : 14, ou au-dessus des boutons si l'écran est
-- trop étroit pour qu'il tienne à côté d'eux (téléphone ou tablette tenu à la verticale).
function TouchLayout.bottomMargin(widthRatio: number, minWidth: number, spots: { Spot }): number
	local camera = Workspace.CurrentCamera
	local screenWidth = if camera then camera.ViewportSize.X else 800
	local places = if TouchLayout.isPhone() then PHONE else TABLET
	local left, top = 0, 0
	for _, spot in spots do
		local place = places[spot]
		left = math.max(left, (place.size / 2 - place.x) * sizeScale)
		top = math.max(top, (place.size / 2 - place.y) * sizeScale)
	end
	local width = math.max(screenWidth * widthRatio, minWidth)
	return if (screenWidth - width) / 2 < left then top + 24 else 14
end

-- Bande du haut (à droite des boutons de Roblox), en tactile : les pièces à droite, le bandeau de combat à côté.
-- Y a-t-il la place pour un élément large de `width` pixels ?
local MIN_BAND_HEIGHT = 40
local COINS_WIDTH = 190 -- pièces et marges, avant mise à l'échelle
local function band(width: number): Rect?
	local inset = GuiService.TopbarInset
	if not TouchLayout.isTouch() or inset.Height < MIN_BAND_HEIGHT or inset.Width < width then
		return nil
	end
	return inset
end

-- Hauteur (pixels) dont il faut remonter les pièces, 0 si elles restent sous la bande
function TouchLayout.coinsRise(guiScale: number): number
	local inset = band(COINS_WIDTH * guiScale)
	return if inset then inset.Height else 0
end

-- Centre (x) d'un bandeau large de `width` pixels, et hauteur dont il faut le remonter ; nil s'il ne tient pas
function TouchLayout.headerPlace(width: number, guiScale: number): (number?, number)
	local coins = COINS_WIDTH * guiScale
	local inset = band(width + coins + 8)
	if inset == nil then
		return nil, 0
	end
	local camera = Workspace.CurrentCamera
	local middle = if camera then camera.ViewportSize.X / 2 else inset.Min.X
	return math.clamp(middle, inset.Min.X + 8 + width / 2, inset.Max.X - coins - width / 2), inset.Height
end

-- Appelle `callback` maintenant, puis à chaque changement d'écran, de type de commande ou de réglage tactile.
function TouchLayout.onChanged(callback: () -> ())
	table.insert(listeners, callback)
	callback()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(callback)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(callback)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(callback) -- après la mise à jour de Theme.autoScale
		end)
	end
end

return TouchLayout
