-- apply_slim : silhouettes lointaines (SLIM) des six mondes. Outil Studio (Edit, via le MCP `execute_luau`), hors Rojo.
-- Au-delà de StreamingTargetRadius, Roblox affiche une version simplifiée des Models en LevelOfDetail = SLIM.
-- UN SEUL modèle par monde : `Worlds/<Id>/Island`. Un modèle par lieu (83 en tout) coûtait un tiers d'appels de dessin en plus.
-- SLIM n'accepte que du décor fixe : tout ce que le client anime (ANIMATED_TAGS) est déplacé dans `Worlds/<Id>/Live`, sans
-- changer de position, de nom ni de tag (le code retrouve ces décors par leur tag, jamais par leur chemin).
-- L'attribut `SlimFrom` d'un décor déplacé = son lieu d'origine (ex. Isle_Oasis). AVANT de régénérer un lieu : removeLive(monde, lieu),
-- sinon ses anciens décors animés resteraient en double.
-- À relancer après tout générateur de monde (build_forest, build_desert, build_volcano, build_upper_worlds) : rejouable.
-- Demande : place enregistrée sur Roblox, Team Create actif. Les versions simplifiées sont fabriquées par Roblox au premier
-- Play ou à la première publication (attendre 2 minutes, puis relancer).
-- Pas de ChangeHistoryService ici : `execute_luau` enregistre déjà ses modifications (annulables par Ctrl+Z).

local CollectionService = game:GetService("CollectionService")

local ANIMATED_TAGS = { "DecorSpin", "DecorSway", "DecorPiston", "EnergyLine", "DecorPulseLight" }

local ApplySlim = {}

function ApplySlim.apply(): string
	local moved, enabled = 0, 0
	for _, world in workspace.Map.Worlds:GetChildren() do
		local island = world:FindFirstChild("Island")
		if island == nil then
			continue
		end
		local live = world:FindFirstChild("Live")
		if live == nil then
			local model = Instance.new("Model")
			model.Name = "Live"
			model.Parent = world
			live = model
		end
		for _, tag in ANIMATED_TAGS do
			for _, instance in CollectionService:GetTagged(tag) do
				if instance:IsDescendantOf(island) then
					local place: Instance = instance
					while place.Parent and place.Parent ~= island do
						place = place.Parent
					end
					instance:SetAttribute("SlimFrom", place.Name)
					instance.Parent = live
					moved += 1
				end
			end
		end
		island.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		enabled += 1
	end
	return `{moved} décors animés mis à part, {enabled} mondes en SLIM`
end

-- Le décor animé reste dans Live.
function ApplySlim.clear()
	for _, world in workspace.Map.Worlds:GetChildren() do
		local island = world:FindFirstChild("Island")
		if island then
			island.LevelOfDetail = Enum.ModelLevelOfDetail.Automatic
		end
	end
end

function ApplySlim.removeLive(worldName: string, placeName: string): string
	local count = 0
	local live = workspace.Map.Worlds[worldName]:FindFirstChild("Live")
	for _, child in if live then live:GetChildren() else {} do
		if child:GetAttribute("SlimFrom") == placeName then
			child:Destroy()
			count += 1
		end
	end
	return `{count} décors retirés`
end

return ApplySlim
