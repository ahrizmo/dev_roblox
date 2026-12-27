--!strict
-- NexusFxBuilder : prépare les pièces 3D des attaques longues (NexusFxData : Astral-Nexus ; KrakenFxData : Chrono-Kraken) et les
-- publie dans ReplicatedStorage, où leurs effets les clonent. Une pièce introuvable est absente : l'effet la remplace par un bloc.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KrakenFxData = require(ReplicatedStorage.Shared.Config.KrakenFxData)
local ModelPublisher = require(script.Parent.ModelPublisher)
local NexusFxData = require(ReplicatedStorage.Shared.Config.NexusFxData)

local NexusFxBuilder = {}

local function publish(folderName: string, texture: string, pieces: { [string]: NexusFxData.Piece })
	local folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = ReplicatedStorage
	for name, data in pieces do
		ModelPublisher.run(function()
			local ok, result = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(data.meshId), {
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
			end)
			if not ok or result == nil then
				warn("[NexusFxBuilder] Pièce introuvable :", name, result)
				return
			end
			local part = result :: MeshPart
			part.Name = name
			part.Size = data.size
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			if data.glow then
				part.Material = Enum.Material.Neon
			else
				part.Material = Enum.Material.SmoothPlastic
				part.TextureID = texture
				part.Color = Color3.new(1, 1, 1)
			end
			part.Parent = folder
		end)
	end
end

function NexusFxBuilder.preload()
	for _, data in { NexusFxData, KrakenFxData } do
		publish(data.FOLDER, data.TEXTURE, data.PIECES)
	end
end

return NexusFxBuilder
