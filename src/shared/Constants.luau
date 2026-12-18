--!strict
-- Constantes partagées entre serveur et client (ReplicatedStorage.Shared.Constants).
-- Ne jamais y mettre de secret : tout ce qui est dans ReplicatedStorage est lisible par le client.

local Constants = {
	GAME_NAME = "Monster Grab",

	-- Noms des attributs répliqués sur l'objet Player (écrits uniquement par le serveur).
	ATTRIBUTES = table.freeze({
		STAMINA = "Stamina",
		IS_SPRINTING = "IsSprinting",
		IS_EXHAUSTED = "IsExhausted",
	}),
}

return table.freeze(Constants)
