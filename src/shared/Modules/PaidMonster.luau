--!strict
-- PaidMonster : règles PURES des monstres payants (rotation des offres, prix, puissance), testées par la CI. Le serveur (prix
-- débité, dégâts) et l'interface (prix, stats affichées) appellent les mêmes fonctions.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleLogic = require(script.Parent.BattleLogic)
local PaidMonsterConfig = require(script.Parent.Parent.Config.PaidMonsterConfig)

export type Offer = {
	id: string, -- monstre à prix réduit
	endsAt: number, -- heure Unix de la vraie fin
	nextId: string, -- monstre de l'offre suivante
}

local PaidMonster = {}

local OFFER_SECONDS = PaidMonsterConfig.OFFER_DAYS * 86400

function PaidMonster.get(id: unknown): PaidMonsterConfig.PaidDef?
	for _, def in PaidMonsterConfig.MONSTERS do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Offre en cours à l'heure Unix `now` : la même pour tous les joueurs et tous les serveurs
function PaidMonster.offer(now: number): Offer
	local list = PaidMonsterConfig.MONSTERS
	local turn = math.floor((now - PaidMonsterConfig.OFFER_START) / OFFER_SECONDS)
	return {
		id = list[turn % #list + 1].id,
		endsAt = PaidMonsterConfig.OFFER_START + (turn + 1) * OFFER_SECONDS,
		nextId = list[(turn + 1) % #list + 1].id,
	}
end

-- Prix en Étoiles à l'heure Unix `now` ; nil = ce monstre n'est pas en vente
function PaidMonster.priceAt(id: string, now: number): number?
	local def = PaidMonster.get(id)
	if def == nil then
		return nil
	end
	return if PaidMonster.offer(now).id == id
		then math.floor(def.price * (100 - PaidMonsterConfig.OFFER_DISCOUNT) / 100)
		else def.price
end

-- Stats d'un monstre exclusif (payant, calendrier) : celles du meilleur monstre capturé, dégâts × `power` (payant par défaut).
-- nil = le joueur n'a encore aucun monstre.
function PaidMonster.statsFrom(best: BattleConfig.DefenderStats?, power: number?): BattleConfig.DefenderStats
	local base = best or BattleLogic.defenderStats(PaidMonsterConfig.FALLBACK_RARITY, 1)
	return { damage = base.damage * (power or PaidMonsterConfig.POWER), range = base.range, cooldown = base.cooldown }
end

return table.freeze(PaidMonster)
