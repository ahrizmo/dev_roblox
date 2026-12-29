--!strict
-- AssetPreloader : télécharge tous les assets du jeu pendant l'écran de chargement (UI/LoadingScreen) : images, ciels, sons,
-- musiques, animations, puis modèles 3D publiés par le serveur (World/ModelPublisher) et contenu de la map autour du joueur.
-- La map lointaine n'est pas encore sur le client (streaming) : elle arrive en se déplaçant.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage.Shared.Config
local CaptureSceneConfig = require(Config.CaptureSceneConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local IconConfig = require(Config.IconConfig)
local PreloadLogic = require(ReplicatedStorage.Shared.Modules.PreloadLogic)
local SkyConfig = require(Config.SkyConfig)
local SoundConfig = require(Config.SoundConfig)
local SummonArtConfig = require(Config.SummonArtConfig)

local WORKERS = 32 -- téléchargements en parallèle
local ATTEMPTS = 2 -- essais par asset
-- PreloadAsync peut ne jamais répondre pour un asset : on ne l'attend plus passé ce délai (il continue en arrière-plan).
local ASSET_TIMEOUT = 20
local MAX_NAMED = 5 -- assets sans réponse cités dans la console

export type Progress = {
	done: number,
	total: number, -- 0 tant que la liste complète n'est pas connue
	failed: number, -- en échec ou sans réponse
	finished: boolean,
	lastStep: number, -- os.clock() du dernier progrès
}

local AssetPreloader = {}

-- Propriétés qui désignent un asset, par classe
local CONTENT: { { class: string, properties: { string } } } = {
	{ class = "MeshPart", properties = { "MeshId", "TextureID" } },
	{ class = "SpecialMesh", properties = { "MeshId", "TextureId" } },
	{ class = "Decal", properties = { "Texture" } }, -- Texture en hérite
	{ class = "ParticleEmitter", properties = { "Texture" } },
	{ class = "Beam", properties = { "Texture" } },
	{ class = "Trail", properties = { "Texture" } },
	{ class = "ImageLabel", properties = { "Image" } },
	{ class = "ImageButton", properties = { "Image" } },
	{ class = "Sound", properties = { "SoundId" } },
}

local function configAssets(seen: { [string]: boolean }): { Instance }
	local assets: { Instance } = {}
	for _, id in PreloadLogic.collectIds({ IconConfig.SHEETS, SummonArtConfig, SkyConfig }, seen) do
		local image = Instance.new("ImageLabel")
		image.Image = id
		table.insert(assets, image)
	end
	for _, id in PreloadLogic.collectIds(SoundConfig, seen) do
		local sound = Instance.new("Sound")
		sound.SoundId = id
		table.insert(assets, sound)
	end
	for _, id in PreloadLogic.collectIds(CaptureSceneConfig.ANIMATIONS, seen) do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		table.insert(assets, animation)
	end
	return assets
end

-- Une instance par asset différent : les copies d'un même maillage ne comptent qu'une fois
local function instanceAssets(root: Instance, seen: { [string]: boolean }): { Instance }
	local assets: { Instance } = {}
	for _, instance in root:GetDescendants() do
		for _, entry in CONTENT do
			if instance:IsA(entry.class) then
				local isNew = false
				for _, property in entry.properties do
					local id = (instance :: any)[property]
					if id ~= "" and not seen[id] then
						seen[id] = true
						isNew = true
					end
				end
				if isNew then
					table.insert(assets, instance)
				end
				break
			end
		end
	end
	return assets
end

-- Asset d'une instance, pour la console
local function describe(instance: Instance): string
	if instance:IsA("Animation") then
		return instance.AnimationId
	end
	for _, entry in CONTENT do
		if instance:IsA(entry.class) then
			return `{instance.Name} {(instance :: any)[entry.properties[1]]}`
		end
	end
	return instance.Name
end

-- Vrai si tout le contenu de l'instance est arrivé
local function load(instance: Instance): boolean
	for _ = 1, ATTEMPTS do
		local ok = true
		ContentProvider:PreloadAsync({ instance }, function(_, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				ok = false
			end
		end)
		if ok then
			return true
		end
	end
	return false
end

-- Comme `load`, mais rend toujours la main : faux en cas d'erreur ou après ASSET_TIMEOUT secondes
local function loadInTime(instance: Instance): boolean
	local result: boolean? = nil
	task.spawn(function()
		local ok, loaded = pcall(load, instance)
		result = ok and loaded
	end)
	local start = os.clock()
	while result == nil and os.clock() - start < ASSET_TIMEOUT do
		task.wait()
	end
	return result == true
end

-- Lance le téléchargement et rend la main tout de suite ; l'appelant lit la progression.
function AssetPreloader.start(): Progress
	local progress: Progress = { done = 0, total = 0, failed = 0, finished = false, lastStep = os.clock() }
	local seen: { [string]: boolean } = {}
	local queue = configAssets(seen)
	local complete = false -- plus rien ne sera ajouté à la file
	local nextIndex = 1
	local active: { [Instance]: boolean } = {} -- téléchargements en cours

	for _ = 1, WORKERS do
		task.spawn(function()
			while true do
				local instance = queue[nextIndex]
				if instance then
					nextIndex += 1
					active[instance] = true
					if not loadInTime(instance) then
						progress.failed += 1
					end
					active[instance] = nil
					progress.done += 1
					progress.lastStep = os.clock()
				elseif complete then
					break
				else
					task.wait(0.1)
				end
			end
		end)
	end

	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		while ReplicatedStorage:GetAttribute(Constants.MODELS_READY) ~= true do
			ReplicatedStorage:GetAttributeChangedSignal(Constants.MODELS_READY):Wait()
		end
		for _, root in { ReplicatedStorage, Workspace } :: { Instance } do
			for _, instance in instanceAssets(root, seen) do
				table.insert(queue, instance)
			end
		end
		progress.total = #queue
		progress.lastStep = os.clock()
		complete = true

		-- Fin : tout est arrivé, ou les derniers assets ne répondent plus (ils arriveront pendant la partie)
		while not PreloadLogic.isSettled(progress.done, progress.total, WORKERS, os.clock() - progress.lastStep) do
			task.wait(0.1)
		end
		if progress.done < progress.total then
			local names = {}
			for instance in active do
				if #names < MAX_NAMED then
					table.insert(names, describe(instance))
				end
			end
			warn(
				`[AssetPreloader] {progress.total - progress.done} asset(s) sans réponse, ouverture du jeu : {table.concat(
					names,
					", "
				)}`
			)
		end
		progress.lastStep = os.clock()
		progress.finished = true
	end)
	return progress
end

return table.freeze(AssetPreloader)
