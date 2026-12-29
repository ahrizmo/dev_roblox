--!strict
-- DebugController : panneau « Réglages » pour équilibrer la capture en direct, DANS STUDIO UNIQUEMENT.
-- Choisir une rareté, modifier une valeur, valider (Entrée ou clic ailleurs) : le serveur
-- (DebugTuningService) l'applique dès la prochaine capture. Rien n'est sauvegardé : reporter
-- les bonnes valeurs dans src/shared/Config/CaptureConfig.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local GachaPanel = require(script.Parent.Parent.UI.GachaPanel)
local MenuController = require(script.Parent.MenuController)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationConfig = require(ReplicatedStorage.Shared.Config.MutationConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopPanel = require(script.Parent.Parent.UI.ShopPanel)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local DebugController = {}

-- Valeurs affichées par rareté (copie locale des réglages envoyés au serveur)
local values: { [string]: { [string]: number } } = {}
local rarityIndex = 1
-- Mutation des monstres du menu Test : 0 = tirée au sort, 1 = aucune, puis MutationConfig.MUTATIONS
local mutationIndex = 0

local function currentRarity(): string
	return RarityConfig.MONSTER_RARITIES[rarityIndex]
end

local function getValue(rarity: string, field: string): number
	local rarityValues = values[rarity]
	if rarityValues and rarityValues[field] then
		return rarityValues[field]
	end
	return (CaptureConfig.getBaseDifficulty(rarity) :: any)[field]
end

local function build(playerGui: PlayerGui, debugTune: RemoteEvent)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DebugPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15 -- sous les fenêtres (20)
	Theme.autoScale(gui)

	local toggle = Instance.new("TextButton")
	toggle.Name = "Toggle"
	-- À droite du bouton principal et des boutons Hub, Base et Test (UI/SideMenu)
	toggle.Position = UDim2.fromOffset(318, 26)
	toggle.Size = UDim2.fromOffset(110, 30)
	toggle.BackgroundColor3 = Color3.fromRGB(60, 40, 90)
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.Font = Enum.Font.GothamBold
	toggle.TextSize = 14
	toggle.Text = ":gear: Réglages"
	toggle.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Position = UDim2.fromOffset(190, 62)
	window.Size = UDim2.fromOffset(280, 44 + #CaptureConfig.DIFFICULTY_FIELDS * 30)
	window.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	window.BackgroundTransparency = 0.1
	window.Visible = false
	window.Parent = gui

	local rarityButton = Instance.new("TextButton")
	rarityButton.Position = UDim2.fromOffset(8, 8)
	rarityButton.Size = UDim2.new(1, -16, 0, 28)
	rarityButton.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
	rarityButton.Font = Enum.Font.GothamBold
	rarityButton.TextSize = 14
	rarityButton.Parent = window

	local boxes: { [string]: TextBox } = {}

	local function refresh()
		local rarity = currentRarity()
		local info = RarityConfig.get(rarity)
		rarityButton.Text = `< {info.displayName} >`
		rarityButton.TextColor3 = if rarity == "Secret" then Color3.new(1, 1, 1) else info.color
		for field, box in boxes do
			box.Text = tostring(getValue(rarity, field))
		end
	end

	for index, field in CaptureConfig.DIFFICULTY_FIELDS do
		local y = 40 + (index - 1) * 30
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Position = UDim2.fromOffset(8, y)
		nameLabel.Size = UDim2.new(0.6, -8, 0, 26)
		nameLabel.BackgroundTransparency = 1
		nameLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
		nameLabel.Font = Enum.Font.Code
		nameLabel.TextSize = 14
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.Text = field
		nameLabel.Parent = window

		local box = Instance.new("TextBox")
		box.Position = UDim2.new(0.6, 0, 0, y)
		box.Size = UDim2.new(0.4, -8, 0, 26)
		box.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
		box.TextColor3 = Color3.new(1, 1, 1)
		box.Font = Enum.Font.Code
		box.TextSize = 14
		box.ClearTextOnFocus = false
		box.Parent = window
		boxes[field] = box

		box.FocusLost:Connect(function()
			local rarity = currentRarity()
			local number = tonumber(box.Text)
			if number == nil or number < 0 then
				box.Text = tostring(getValue(rarity, field))
				return
			end
			values[rarity] = values[rarity] or {}
			values[rarity][field] = number
			debugTune:FireServer(rarity, field, number)
		end)
	end

	rarityButton.Activated:Connect(function()
		rarityIndex = rarityIndex % #RarityConfig.MONSTER_RARITIES + 1
		refresh()
	end)
	toggle.Activated:Connect(function()
		window.Visible = not window.Visible
	end)

	refresh()
	gui.Parent = playerGui
end

function DebugController.init() end

function DebugController.start()
	if not RunService:IsStudio() then
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	build(playerGui, Remotes.getEvent("DebugTune"))

	-- Menu « Test » : bonus pour tester rapidement l'économie, les zones et les boutiques (DebugCheatsService)
	local debugGrant = Remotes.getEvent("DebugGrant")
	local actions = {
		{ "Coins", "+1 000 pièces" },
		{ "ManyCoins", "+100 000 pièces" },
		{ "Stars", "+1 000 Étoiles" },
		{ "AllRopes", "Donner toutes les cordes" },
		{ "AllSkins", "Donner tous les skins de grappin" },
		{ "PaidMonster", "Monstres payants : donner / retirer" },
		{ "Captures", "+10 captures" },
		{ "Waves", "+5 vagues de Campagne (record)" },
		{ "NextWave", "Vague de Campagne suivante (1 à 120)" },
		{ "CampaignEnding", "Écran de fin de Campagne (aperçu)" },
		{ "UnlockZones", "Débloquer les zones" },
		{ "GuideNext", "Quête suivante (sans la prime)" },
		{ "Missions", "Accomplir les missions (jour et semaine)" },
		{ "DailyReward", "Récompense de connexion suivante" },
		{ "Thanks", "Cadeau de remerciement (pop-up)" },
		{ "PurchaseThanks", "Merci après un achat (aperçu)" },
		{ "Bestiary", "Bestiaire complet (champ de bataille)" },
		{ "SpeciesCaptures", "+10 captures de chaque espèce" },
		{ "MonsterXp", "+1 niveau à tous mes monstres" },
		{ "FreeEgg", "+1 œuf gratuit (et jauge +5)" },
		{ "Friends", "+1 ami simulé (0 à 4)" },
		{ "PassCoins", "Pass x2 pièces : activer / couper" },
		{ "PassXp", "Pass x2 EXP : activer / couper" },
		{ "AllPets", "Donner tous les familiers" },
		{ "PetBond", "+30 points de lien (familier actif)" },
		{ "NextPet", "Familier suivant (aperçu, non sauvegardé)" },
		{ "Mutations", "Toutes les mutations (espèces capturées)" },
		{ "ToggleAreas", "Afficher / masquer les aires des monstres" },
	}
	MenuController.addEntry({
		id = "debug",
		label = ":flask: Test",
		title = "Outils de test (Studio uniquement)",
		order = 99,
		standalone = true,
		render = function(container)
			Window.label(
				container,
				"Avec l'accès aux API activé, Studio utilise la VRAIE sauvegarde de l'expérience : ces bonus y sont enregistrés.",
				14,
				Color3.fromRGB(240, 200, 120)
			)
			local grid = Window.grid(container, 46)
			for _, action in actions do
				Window.button(grid, {
					text = action[2],
					enabled = true,
					color = Color3.fromRGB(200, 120, 60),
					onClick = function()
						debugGrant:FireServer(action[1])
					end,
				})
			end

			-- Séquence d'ouverture : aperçu local, aucun tirage et rien d'accordé
			Window.label(container, "Séquence d'ouverture (aperçu)", 16, nil, true)
			local openings = Window.grid(container, 40)
			local eggs: { ChestOpening.Card }, chests: { ChestOpening.Card } = {}, {}
			for _, id in PetConfig.PET_ORDER do
				local pet = PetConfig.PETS[id]
				table.insert(eggs, {
					rarity = pet.rarity,
					draw = function(card: Frame)
						GachaPanel.drawResult(card, { id = pet.id, isNew = true, bond = 0 })
					end,
				})
			end
			for _, id in PremiumConfig.STYLE_ORDER do
				local style = PremiumConfig.STYLES[id]
				if PremiumConfig.isEarned(style) then
					continue -- jamais dans le coffre
				end
				table.insert(chests, {
					rarity = style.rarity,
					draw = function(card: Frame)
						ShopPanel.drawResult(card, { id = style.id })
					end,
				})
			end
			local function preview(label: string, kind: "Egg" | "Chest", cards: { ChestOpening.Card }, fakeOut: boolean)
				Window.button(openings, {
					text = label,
					enabled = true,
					color = RarityConfig.get(cards[1].rarity).color,
					onClick = function()
						Window.close()
						ChestOpening.play({ kind = kind, cards = cards, fakeOut = fakeOut, onDone = function() end })
					end,
				})
			end
			for _, card in eggs do
				preview(`Œuf : {RarityConfig.get(card.rarity).displayName}`, "Egg", { card }, false)
			end
			for _, card in chests do
				preview(`Coffre : {RarityConfig.get(card.rarity).displayName}`, "Chest", { card }, false)
			end
			preview("Œuf ×6, fausse alerte", "Egg", eggs, true)
			preview("Coffre ×6, fausse alerte", "Chest", chests, true)

			-- Nouvelle map : aller directement sur une île d'un monde (nom lu dans la map, sinon l'id de l'île)
			local worlds = Workspace:FindFirstChild("Map")
			worlds = worlds and worlds:FindFirstChild("Worlds")
			if worlds then
				for _, zone in ZoneConfig.getOrdered() do
					local world = zone.world
					local island = if world then worlds:FindFirstChild(world.folder) else nil
					island = island and island:FindFirstChild("Island")
					if world == nil or island == nil or #world.areas == 0 then
						continue
					end
					Window.label(container, `Aller sur une île : {zone.displayName}`, 16, nil, true)
					local isleGrid = Window.grid(container, 40)
					for _, areaDef in world.areas do
						local isle = island:FindFirstChild("Isle_" .. areaDef.id)
						local label = isle and isle:GetAttribute("Label")
						Window.button(isleGrid, {
							text = if typeof(label) == "string" then label else areaDef.id,
							enabled = true,
							color = Color3.fromRGB(90, 160, 110),
							onClick = function()
								debugGrant:FireServer("GoToArea", `{zone.id}/{areaDef.id}`)
							end,
						})
					end
				end
			end

			-- Faire apparaître un monstre au choix, par zone (couleur = rareté)
			Window.label(
				container,
				"Faire apparaître un monstre : devant toi si tu es dans sa zone, sinon au bord de sa zone (zone à débloquer pour le capturer).",
				14
			)
			local forced = MutationConfig.MUTATIONS[mutationIndex - 1]
			Window.button(container, {
				text = `Mutation : {if forced
					then forced.displayName
					elseif mutationIndex == 1 then "aucune"
					else "au hasard"} >`,
				enabled = true,
				color = Color3.fromRGB(150, 90, 190),
				onClick = function()
					mutationIndex = (mutationIndex + 1) % (#MutationConfig.MUTATIONS + 2)
					MenuController.refresh("debug")
				end,
			})
			local suffix = if mutationIndex == 0 then "" else `/{if forced then forced.id else ""}`
			for _, zone in ZoneConfig.getOrdered() do
				Window.label(container, zone.displayName, 16, nil, true)
				local monsterGrid = Window.grid(container, 40)
				for _, def in MonsterConfig.getZoneMonsters(zone.id) do
					local rarity = RarityConfig.get(def.rarity)
					Window.button(monsterGrid, {
						text = `{def.displayName} ({rarity.displayName})`,
						enabled = true,
						color = rarity.color,
						onClick = function()
							debugGrant:FireServer("SpawnMonster", def.id .. suffix)
							Window.toast(`Apparition : {def.displayName}`, rarity.color)
						end,
					})
				end
			end
		end,
	})
end

return DebugController
