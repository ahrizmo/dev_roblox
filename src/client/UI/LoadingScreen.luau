--!strict
-- LoadingScreen : écran de chargement (ciels des mondes, logo, corde qui se tend, astuces) affiché au lancement, retiré (fondu) quand
-- tous les assets sont téléchargés (AssetPreloader) ET que le serveur a chargé la progression du joueur (attribut DataLoaded).
-- Sécurité : si plus rien n'avance pendant STALL_TIME secondes, il se ferme quand même, pour ne jamais bloquer le joueur.
-- Tant qu'il est affiché, le personnage ne bouge pas et aucun clic n'atteint le jeu derrière.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AssetPreloader = require(script.Parent.Parent.AssetPreloader)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Logo = require(script.Parent.Logo)
local PreloadLogic = require(ReplicatedStorage.Shared.Modules.PreloadLogic)
local Theme = require(script.Parent.Theme)

local STALL_TIME = 45 -- secondes sans aucun progrès avant d'ouvrir le jeu quand même (profil verrouillé : ~30 s d'essais)
local BLOCK_ACTION = "LoadingScreenBlock"
local SLIDE_TIME = 4 -- secondes par ciel et par astuce

-- Ciels publiés du jeu (assets/skies/image_ids.json, face « front »)
local SKIES = {
	"rbxassetid://120481743640794", -- Forêt enchantée
	"rbxassetid://73065940354391", -- Désert mystérieux
	"rbxassetid://117843888692553", -- Montagnes glacées
	"rbxassetid://120058025740759", -- Volcan
	"rbxassetid://91771064736443", -- Îles célestes
	"rbxassetid://122470452046514", -- Dimension mystérieuse
}

local TIPS = {
	"Tip: a capture with no mistakes earns more Coins and EXP.",
	"Tip: play with your friends, each one boosts your capture earnings.",
	"Tip: monster too tough? Upgrade your grapple.",
	"Tip: complete a world's Bestiary to earn its rope.",
	"Tip: monsters placed on your base gain EXP every time you capture something.",
}

local LoadingScreen = {}

function LoadingScreen.show()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100

	-- CanvasGroup : tout l'écran s'efface d'un seul fondu
	local background = Instance.new("CanvasGroup")
	background.Size = UDim2.fromScale(1, 1)
	background.BorderSizePixel = 0
	background.Active = true -- les clics ne traversent pas
	background.Parent = gui
	Theme.gradient(background, Color3.fromRGB(58, 74, 170), Color3.fromRGB(22, 18, 58))

	-- Ciels des mondes, l'un après l'autre (le dégradé reste visible tant qu'une image n'est pas arrivée)
	local skies: { ImageLabel } = {}
	for _, image in SKIES do
		local sky = Instance.new("ImageLabel")
		sky.Name = "Sky"
		sky.AnchorPoint = Vector2.new(0.5, 0.5)
		sky.Position = UDim2.fromScale(0.5, 0.5)
		sky.Size = UDim2.fromScale(1.05, 1.05)
		sky.BackgroundTransparency = 1
		sky.ImageTransparency = 1
		sky.ScaleType = Enum.ScaleType.Crop
		sky.Image = image
		sky.Parent = background
		table.insert(skies, sky)
	end

	-- Voile sombre en bas : la barre et l'astuce restent lisibles sur tous les ciels
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BorderSizePixel = 0
	shade.ZIndex = 2
	shade.Parent = background
	local shadeFill = Theme.gradient(shade, Theme.COLORS.OUTLINE, Theme.COLORS.OUTLINE)
	shadeFill.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.45, 0.75),
		NumberSequenceKeypoint.new(1, 0.1),
	})

	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local logo = Logo.create(background, math.clamp(math.min(viewport.X * 0.65, viewport.Y * 0.9), 240, 640))
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.37)
	logo.ZIndex = 3

	local function text(y: number, height: number, font: Enum.Font, color: Color3, content: string): TextLabel
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.fromScale(0.5, y)
		label.Size = UDim2.fromScale(0.86, height)
		label.BackgroundTransparency = 1
		label.Font = font
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = content
		label.ZIndex = 3
		label.Parent = background
		Theme.stroke(label, 2)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 26
		limit.Parent = label
		return label
	end
	local status = text(0.7, 0.045, Theme.FONT_BOLD, Theme.COLORS.TEXT, "Loading…")
	local firstTip = math.random(#TIPS)
	local tip = text(0.87, 0.07, Theme.FONT_BODY, Theme.COLORS.ACCENT, TIPS[firstTip])
	tip.TextWrapped = true

	-- Corde qui se tend, grappin au bout. Elle avance un peu en attendant la liste des assets, puis suit le vrai téléchargement.
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(0.5, 0.785)
	holder.Size = UDim2.fromOffset(math.clamp(viewport.X * 0.5, 220, 560), 18)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 3
	holder.Parent = background
	local bar = Theme.bar(holder, 18, Theme.COLORS.GOLD)
	Theme.setBar(bar, 0.02)
	local hook = Theme.icon(bar.frame, ":hook:", 44)
	hook.AnchorPoint = Vector2.new(0.5, 0.5)
	hook.Position = UDim2.fromScale(0.02, 0.5)
	hook.ZIndex = 4

	gui.Parent = player:WaitForChild("PlayerGui")

	ContextActionService:BindActionAtPriority(BLOCK_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(Enum.PlayerActions:GetEnumItems()))

	local assets = AssetPreloader.start()
	local closed = false
	local progress = 0.02
	local start = os.clock()
	local animation = RunService.RenderStepped:Connect(function(dt: number)
		local elapsed = os.clock() - start
		local goal = 0.1 * (1 - math.exp(-elapsed / 4)) -- liste des assets pas encore connue
		if closed then
			goal = 1
		elseif assets.total > 0 then
			goal = 0.1 + 0.9 * assets.done / assets.total
			status.Text = if assets.finished
				then "Loading your progress…"
				else `Loading the game… {PreloadLogic.percent(assets.done, assets.total)}%`
		end
		progress += (goal - progress) * math.min(1, dt * 10)
		Theme.setBar(bar, progress)
		hook.Position = UDim2.fromScale(progress, 0.5)
		logo.Position = UDim2.fromScale(0.5, 0.37 + 0.008 * math.sin(elapsed * 1.8))
	end)
	task.spawn(function()
		local step = math.random(#skies) - 1
		local shown = 0
		while not closed do
			local sky = skies[step % #skies + 1]
			local previous = skies[(step - 1) % #skies + 1]
			sky.Size = UDim2.fromScale(1.05, 1.05)
			TweenService:Create(sky, TweenInfo.new(SLIDE_TIME + 1, Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(1.15, 1.15),
			}):Play()
			TweenService:Create(sky, TweenInfo.new(0.8), { ImageTransparency = 0 }):Play()
			if shown > 0 then
				TweenService:Create(previous, TweenInfo.new(0.8), { ImageTransparency = 1 }):Play()
			end
			tip.Text = TIPS[(firstTip + shown - 1) % #TIPS + 1]
			step += 1
			shown += 1
			task.wait(SLIDE_TIME)
		end
	end)
	local function close()
		if closed then
			return
		end
		closed = true
		ContextActionService:UnbindAction(BLOCK_ACTION)
		local info = TweenInfo.new(0.5)
		local fade = TweenService:Create(background, info, { GroupTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		animation:Disconnect()
		gui:Destroy()
	end
	task.spawn(function()
		while true do
			local hasData = player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) == true
			if assets.finished and hasData then
				break
			elseif os.clock() - assets.lastStep > STALL_TIME then
				warn(
					`[LoadingScreen] Plus de progrès : {assets.done}/{assets.total} assets, profil chargé : {hasData}`
				)
				break
			end
			task.wait(0.1)
		end
		local duration = math.round((os.clock() - start) * 10) / 10
		print(`[LoadingScreen] {assets.done}/{assets.total} assets en {duration} s, {assets.failed} en échec`)
		close()
	end)
end

return LoadingScreen
