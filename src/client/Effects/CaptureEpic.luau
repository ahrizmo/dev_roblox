--!strict
-- CaptureEpic : mise en scène réservée aux monstres Secret pendant la scène de capture (CaptureSceneController).
-- Bandes de cinéma, nom du monstre, ciel assombri, image d'impact en noir et blanc, secousses et sons des gros chocs.
-- Local et visuel seulement. Effets réduits : ni image d'impact, ni ciel assombri.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local CaptureFx = require(script.Parent.CaptureFx)
local CaptureSceneConfig = require(ReplicatedStorage.Shared.Config.CaptureSceneConfig)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)

local CaptureEpic = {}

export type CaptureEpic = {
	strike: (self: CaptureEpic, kind: string, power: number, from: BasePart) -> (), -- effet du clip : « flash », « roar », « quake »
	flash: (self: CaptureEpic) -> (),
	destroy: (self: CaptureEpic) -> (),
}

local BAR_HEIGHT = 0.065 -- part de la hauteur de l'écran
local FADE = 0.45
local TITLE_TIME = 1.9
local FLASH_TIME = 0.09
local FLASH_GAP = 1.5 -- jamais deux images d'impact rapprochées (confort visuel)
local DARK = { Brightness = -0.07, Contrast = 0.16, Saturation = 0.08 }

-- Couleurs et tailles d'un monstre Secret, nil pour les autres.
function CaptureEpic.look(monsterId: string): CaptureFx.Giant?
	local def = CaptureSceneConfig.SECRETS[monsterId]
	if def == nil then
		return nil
	end
	local debris: { Color3 } = {}
	for i, hex in def.debris do
		debris[i] = Color3.fromHex(hex)
	end
	return {
		glow = Color3.fromHex(def.glow),
		edge = Color3.fromHex(def.edge),
		debris = debris,
		radius = def.radius,
		attach = def.attach,
	}
end

function CaptureEpic.new(playerGui: Instance, name: string, glow: Color3): CaptureEpic
	local low = QualityManager.isLow()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureEpic"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1 -- sous toute l'interface : aucun bouton n'est couvert
	gui.Parent = playerGui

	local bars: { Frame } = {}
	for i, side in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0, side)
		bar.Position = UDim2.fromScale(0, side)
		bar.Size = UDim2.fromScale(1, 0)
		bar.BackgroundColor3 = Color3.new()
		bar.BorderSizePixel = 0
		bar.Parent = gui
		bars[i] = bar
		TweenService:Create(bar, TweenInfo.new(FADE), { Size = UDim2.fromScale(1, BAR_HEIGHT) }):Play()
	end

	-- Titre : deux lignes qui glissent en place, puis s'effacent
	local labels: { TextLabel } = {}
	local function line(text: string, y: number, height: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.58, y)
		label.Size = UDim2.fromScale(0.7, height)
		label.Font = Theme.FONT_TITLE
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		Theme.stroke(label, 3)
		label.Parent = gui
		table.insert(labels, label)
		TweenService:Create(label, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, y) })
			:Play()
	end
	line("MONSTRE SECRET", 0.11, 0.055, glow)
	line(string.upper(name), 0.17, 0.11, Color3.new(1, 1, 1))
	task.delay(TITLE_TIME, function()
		for _, label in labels do
			TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.35)
		for _, label in labels do
			label:Destroy()
		end
	end)

	local grade: ColorCorrectionEffect? = nil
	local tint = Color3.new(1, 1, 1):Lerp(glow, 0.14)
	if not low then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "CaptureEpicGrade"
		effect.Parent = Lighting
		grade = effect
		TweenService:Create(effect, TweenInfo.new(FADE), {
			Brightness = DARK.Brightness,
			Contrast = DARK.Contrast,
			Saturation = DARK.Saturation,
			TintColor = tint,
		}):Play()
	end

	local lastFlash = -math.huge
	local destroyed = false
	local self = {} :: CaptureEpic

	-- Image d'impact : l'écran passe en noir et blanc très contrasté, le temps de quelques images
	function self.flash(_self: CaptureEpic)
		local effect = grade
		if effect == nil or destroyed or os.clock() - lastFlash < FLASH_GAP then
			return
		end
		lastFlash = os.clock()
		TweenService:Create(effect, TweenInfo.new(0), { Saturation = -1, Contrast = 0.9, Brightness = 0.04 }):Play()
		task.delay(FLASH_TIME, function()
			if not destroyed then
				TweenService:Create(effect, TweenInfo.new(0.16), DARK):Play()
			end
		end)
	end

	function self.strike(_self: CaptureEpic, kind: string, power: number, from: BasePart)
		if kind == "flash" then
			self:flash()
			return
		end
		local character = Players.LocalPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			local isRoar = kind == "roar"
			local force = math.min(1, (if isRoar then 0.42 else 0.72) * power)
			CameraShake.impulse(root.Position, force, 40, if isRoar then 0.7 else 0.5)
		end
		SoundPlayer.play(if kind == "roar" then "MonsterRoar" else "MonsterSlam", from)
	end

	function self.destroy(_self: CaptureEpic)
		if destroyed then
			return
		end
		destroyed = true
		for _, label in labels do
			label:Destroy()
		end
		for _, bar in bars do
			TweenService:Create(bar, TweenInfo.new(FADE), { Size = UDim2.fromScale(1, 0) }):Play()
		end
		local effect = grade
		if effect then
			TweenService:Create(effect, TweenInfo.new(FADE), {
				Brightness = 0,
				Contrast = 0,
				Saturation = 0,
				TintColor = Color3.new(1, 1, 1),
			}):Play()
		end
		task.delay(FADE + 0.05, function()
			gui:Destroy()
			if effect then
				effect:Destroy()
			end
		end)
	end

	return self
end

return table.freeze(CaptureEpic)
