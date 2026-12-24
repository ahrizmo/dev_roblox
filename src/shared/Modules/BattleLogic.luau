--!strict
-- BattleLogic : règles PURES communes du champ de bataille (force des monstres posés, ciblage, dégâts, pose).
-- Aucune API Roblox : testé automatiquement (Lune, CI). Appliqué uniquement par le serveur (BattleService et
-- Battle/*) ; l'interface s'en sert seulement pour afficher les mêmes valeurs.
-- Vagues et niveaux : BattleDifficulty ; récompenses : BattleRewards.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local CampaignConfig = require(script.Parent.Parent.Config.CampaignConfig)
local MutationLogic = require(script.Parent.MutationLogic)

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

-- Multiplicateur de dégâts d'un rang de zone (ZonePower.rank) : 1 au rang 1 ou si la valeur est invalide
function BattleLogic.zoneMultiplier(rank: number?): number
	local value = if typeof(rank) == "number" and rank == rank then math.floor(rank) else 1
	return BattleConfig.ZONE_POWER ^ (math.clamp(value, 1, BattleConfig.ZONE_POWER_RANKS) - 1)
end

-- Force d'un monstre posé selon sa rareté (Commun si la rareté est inconnue)
-- Stats d'un monstre posé de rareté `rarity` au niveau `level` (1 par défaut, borné à 1..LEVEL_MAX), avec sa mutation
-- active (dégâts seulement ; les effets des coups sont dans MutationLogic) et le rang de sa zone (ZonePower.rank, 1 par
-- défaut : dégâts seulement)
function BattleLogic.defenderStats(
	rarity: string,
	level: number?,
	mutation: string?,
	rank: number?
): BattleConfig.DefenderStats
	local base = BattleConfig.DEFENDERS[rarity] or BattleConfig.DEFENDERS.Common
	local rules = BattleConfig.DEFENDER_LEVEL
	local steps = math.clamp(math.floor(level or 1), 1, rules.LEVEL_MAX) - 1
	local multiplier = MutationLogic.damageMultiplier(mutation) * BattleLogic.zoneMultiplier(rank)
	if steps == 0 and multiplier == 1 then
		return base
	end
	return {
		damage = base.damage
			* (1 + rules.DAMAGE_PER_LEVEL * steps + rules.DAMAGE_PER_LEVEL_SQ * steps * steps)
			* multiplier,
		range = base.range + rules.RANGE_PER_LEVEL * steps,
		cooldown = base.cooldown * (1 - rules.COOLDOWN_PER_LEVEL * steps),
	}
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

-- Musique d'une partie (clé de SoundConfig.MUSIC.BATTLE), nil = celle de la zone
-- En Campagne le boss sort dès les premières secondes de chaque vague : sa musique attend qu'il soit seul (`enemiesLeft`
-- le compte), sauf à la dernière vague d'une zone. Une fois lancée (`current`), elle reste jusqu'à sa mort.
function BattleLogic.musicFor(
	phase: string,
	bossAlive: boolean,
	wave: number,
	enemiesLeft: number,
	current: string?
): string?
	if phase == "Running" then
		return if bossAlive then "Boss" else "Wave"
	elseif phase == "Wave" then
		local focus = current == "Boss" or enemiesLeft <= 1 or wave % CampaignConfig.WAVES_PER_ZONE == 0
		return if bossAlive and focus then "Boss" else "Wave"
	end
	return if phase == "Pause" then "Wave" else nil -- pause entre deux vagues : pas d'aller-retour
end

return table.freeze(BattleLogic)
