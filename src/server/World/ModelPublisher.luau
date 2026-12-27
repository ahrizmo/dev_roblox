--!strict
-- ModelPublisher : suit la publication des modèles 3D dans ReplicatedStorage (monstres, grappins, skins, familiers, pièces
-- d'attaque). Quand tout est fini, l'attribut MODELS_READY de ReplicatedStorage passe à vrai : l'écran de chargement des
-- joueurs sait alors que la liste des modèles à télécharger est complète.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)

local ModelPublisher = {}

local pending = 0
local sealed = false -- tous les services ont lancé leurs publications

local function refresh()
	if sealed and pending == 0 then
		ReplicatedStorage:SetAttribute(Constants.MODELS_READY, true)
	end
end

-- Lance `publish` dans son propre fil et le compte jusqu'à sa fin. Une erreur est affichée sans bloquer les joueurs.
function ModelPublisher.run(publish: () -> ())
	pending += 1
	task.spawn(function()
		local ok, message = pcall(publish)
		if not ok then
			warn("[ModelPublisher] Publication interrompue :", message)
		end
		pending -= 1
		refresh()
	end)
end

-- À appeler une fois, quand tous les services sont démarrés.
function ModelPublisher.seal()
	sealed = true
	refresh()
end

return table.freeze(ModelPublisher)
