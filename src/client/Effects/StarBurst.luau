--!strict
-- StarBurst : palier d'Étoiles du mode Infini, « Claim all » des quêtes. Des étoiles jaillissent au centre de l'écran, puis filent vers le compteur.
-- Affichage seul (les Étoiles sont déjà versées). Moins d'étoiles en effets réduits, aucune en mode Performance.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local QualityManager = require(script.Parent.QualityManager)
local Theme = require(script.Parent.Parent.UI.Theme)

local STARS = 18
local ORIGIN = Vector2.new(0.5, 0.36) -- sur l'annonce du palier
local OUT_TIME = 0.45
local HOLD = 0.35
local FLY_TIME = 0.55
local STAGGER = 0.035 -- secondes entre deux départs vers le compteur

local StarBurst = {}

-- target : centre du compteur d'Étoiles, en pixels (nil : les étoiles s'éteignent sur place)
function StarBurst.play(target: Vector2?)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "StarBurst"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 21 -- devant les fenêtres (20)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local size = gui.AbsoluteSize
	local center = ORIGIN * size
	local reach = math.min(size.X, size.Y) * 0.34
	local rng = Random.new()
	local count = QualityManager.burstCount(STARS)
	for index = 1, count do
		local star = Theme.icon(gui, ":star:", rng:NextInteger(26, 46))
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromOffset(center.X, center.Y)
		local scale = Instance.new("UIScale")
		scale.Scale = 0.2
		scale.Parent = star
		local angle = (index + rng:NextNumber(-0.3, 0.3)) / count * 2 * math.pi
		local spot = center + Vector2.new(math.cos(angle) * 1.5, math.sin(angle)) * reach * rng:NextNumber(0.6, 1)
		local out = TweenInfo.new(OUT_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService
			:Create(star, out, { Position = UDim2.fromOffset(spot.X, spot.Y), Rotation = rng:NextNumber(-60, 60) })
			:Play()
		TweenService:Create(scale, out, { Scale = 1 }):Play()
		task.delay(OUT_TIME + HOLD + index * STAGGER, function()
			local goal = if target then target - gui.AbsolutePosition else spot
			local fly = TweenInfo.new(FLY_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(star, fly, { Position = UDim2.fromOffset(goal.X, goal.Y) }):Play()
			TweenService:Create(scale, fly, { Scale = if target then 0.4 else 0 }):Play()
			Debris:AddItem(star, FLY_TIME)
		end)
	end
	Debris:AddItem(gui, OUT_TIME + HOLD + STARS * STAGGER + FLY_TIME + 0.2)
end

return StarBurst
