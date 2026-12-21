--!strict
-- BattleLogic : règles PURES communes du champ de bataille (force des monstres posés, ciblage, dégâts, pose).
-- Aucune API Roblox : testé automatiquement (Lune, CI). Appliqué uniquement par le serveur (BattleService et
-- Battle/*) ; l'interface s'en sert seulement pour afficher les mêmes valeurs.
-- Vagues et niveaux : BattleDifficulty ; récompenses : BattleRewards.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)

-- Ennemi vu par le ciblage : position au sol et distance déjà parcourue sur la route
export type TargetCandidate = {
	x: number,
	z: number,
	progress: number,
	alive: boolean, -- false = mort, ou intouchable (capacité Phase d'un boss)
}

export type PlaceResult = "ok" | "badSlot" | "notOwned" | "alreadyPlaced"

local BattleLogic = {}

function BattleLogic.isMode(mode: unknown): boolean
	return mode == "Campaign" or mode == "Infinite"
end

-- Force d'un monstre posé selon sa rareté (Commun si la rareté est inconnue)
function BattleLogic.defenderStats(rarity: string): BattleConfig.DefenderStats
	return BattleConfig.DEFENDERS[rarity] or BattleConfig.DEFENDERS.Common
end

-- Dégâts réellement infligés à un ennemi de résistance `armor` (part ignorée, plafonnée à ARMOR_MAX)
function BattleLogic.applyArmor(damage: number, armor: number): number
	local clamped = math.clamp(armor, 0, BattleConfig.ARMOR_MAX)
	return damage * (1 - clamped)
end

-- Cible d'un monstre posé en (x, z) : l'ennemi vivant à portée le plus avancé sur la route (le plus proche de la
-- base). Renvoie son index, ou nil.
function BattleLogic.pickTarget(x: number, z: number, range: number, enemies: { TargetCandidate }): number?
	local best: number? = nil
	local bestProgress = -math.huge
	for index, enemy in enemies do
		if enemy.alive then
			local dx, dz = enemy.x - x, enemy.z - z
			if dx * dx + dz * dz <= range * range and enemy.progress > bestProgress then
				best = index
				bestProgress = enemy.progress
			end
		end
	end
	return best
end

-- Vérifie qu'on peut poser l'espèce `monsterId` sur l'emplacement `slot`.
-- slots : emplacement -> espèce posée ("" = libre) ; owned : espèces capturées par le joueur.
function BattleLogic.canPlace(
	slots: { [number]: string },
	owned: { [string]: boolean },
	slot: number,
	monsterId: string
): PlaceResult
	if slot % 1 ~= 0 or slot < 1 or slot > BattleConfig.SLOTS_PER_LANE then
		return "badSlot"
	end
	if owned[monsterId] ~= true then
		return "notOwned"
	end
	for other, placed in slots do
		if placed == monsterId and other ~= slot then
			return "alreadyPlaced" -- une même espèce une seule fois par voie
		end
	end
	return "ok"
end

return table.freeze(BattleLogic)
