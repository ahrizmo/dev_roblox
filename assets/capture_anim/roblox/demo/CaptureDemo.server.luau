--!strict
-- Démonstration (Studio uniquement, hors du jeu) : pose un Spore-Fox et donne le grappin de la Forêt au joueur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local World = ServerScriptService:WaitForChild("World")
local GrappleModelBuilder = require(World.GrappleModelBuilder)
local MonsterBuilder = require(World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterMeshBuilder = require(World.MonsterMeshBuilder)

local MONSTER = "SporeFox" -- ou un autre quadrupède : BrambleBunny, BrierBoar, SylvaStag, CactusPug...
local STANDARD_AVATAR = true -- false : garder l'avatar du joueur

MonsterMeshBuilder.preload()
MonsterMeshBuilder.waitUntilLoaded(30)
GrappleModelBuilder.preload()

local function findMonster(): MonsterConfig.MonsterDef?
	for _, list in MonsterConfig :: any do
		if typeof(list) == "table" then
			for _, def in list do
				if typeof(def) == "table" and def.id == MONSTER and def.rootHeight then
					return def
				end
			end
		end
	end
	return nil
end

local function setup(player: Player)
	if STANDARD_AVATAR then
		local description = Instance.new("HumanoidDescription")
		local skin, shirt, trousers = Color3.fromHex("e0ac7d"), Color3.fromHex("2f6fb5"), Color3.fromHex("27355c")
		description.HeadColor, description.LeftArmColor, description.RightArmColor = skin, skin, skin
		description.TorsoColor, description.LeftLegColor, description.RightLegColor = shirt, trousers, trousers
		player:LoadCharacterWithHumanoidDescriptionAsync(description)
	else
		player:LoadCharacterAsync()
	end
	local character = player.Character :: Model
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	task.wait(1)
	local def = findMonster() :: MonsterConfig.MonsterDef
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	root.CFrame = CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	root.Anchored = true
	local model = MonsterBuilder.build(def, CFrame.new(0.5, def.rootHeight, -11) * CFrame.Angles(0, math.pi, 0))
	model.Name = "DemoMonster"
	model:SetAttribute("RootHeight", def.rootHeight)
	model.Parent = workspace
	local tool = Instance.new("Tool")
	tool.Name = "Grappin"
	tool.CanBeDropped = false
	GrappleModelBuilder.build(tool, "Vine")
	tool.Parent = character
end

Players.CharacterAutoLoads = false
Players.PlayerAdded:Connect(setup)
for _, player in Players:GetPlayers() do
	task.spawn(setup, player)
end
