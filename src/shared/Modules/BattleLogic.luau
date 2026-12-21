--!strict
-- BattleLogic : règles PURES du champ de bataille (vagues, force des monstres, ciblage, pose sur un emplacement).
-- Aucune API Roblox : testé automatiquement (Lune, CI). Appliqué uniquement par BattleService (serveur) ;
-- l'interface s'en sert seulement pour afficher les mêmes valeurs.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)

export type EnemySpec = {
	hp: number,
	speed: number, -- studs/s
	damage: number, -- PV retirés à la base s'il passe la ligne
	size: number,
	boss: boolean,
}

-- Ennemi vu par le ciblage : position au sol et distance déjà parcourue sur la route
export type TargetCandidate = {
	x: number,
	z: number,
	progress: number,
	alive: boolean,
}

export type PlaceResult = "ok" | "badSlot" | "notOwned" | "alreadyPlaced"

local BattleLogic = {}

function BattleLogic.isBossWave(wave: number): boolean
	return wave >= 1 and wave % BattleConfig.BOSS_EVERY == 0
end

-- Nombre d'ennemis de la vague (1, 2, 3…)
function BattleLogic.waveCount(wave: number): number
	return math.min(BattleConfig.COUNT_MAX, BattleConfig.COUNT_BASE + BattleConfig.COUNT_PER_WAVE * (wave - 1))
end

function BattleLogic.enemyHp(wave: number, boss: boolean): number
	local hp = BattleConfig.ENEMY_HP * BattleConfig.HP_GROWTH ^ (wave - 1)
	if boss then
		hp *= BattleConfig.BOSS_HP_MULT
	end
	return math.floor(hp + 0.5)
end

function BattleLogic.enemySpeed(wave: number, boss: boolean): number
	local speed = math.min(BattleConfig.SPEED_MAX, BattleConfig.ENEMY_SPEED + BattleConfig.SPEED_GROWTH * (wave - 1))
	return if boss then speed * BattleConfig.BOSS_SPEED_MULT else speed
end

-- Liste des ennemis de la vague, dans l'ordre d'apparition (le gros ennemi en dernier).
function BattleLogic.buildWave(wave: number): { EnemySpec }
	local count = BattleLogic.waveCount(wave)
	local hasBoss = BattleLogic.isBossWave(wave)
	local enemies: { EnemySpec } = {}
	for i = 1, count do
		local boss = hasBoss and i == count
		table.insert(enemies, {
			hp = BattleLogic.enemyHp(wave, boss),
			speed = BattleLogic.enemySpeed(wave, boss),
			damage = if boss then BattleConfig.BOSS_DAMAGE else BattleConfig.ENEMY_DAMAGE,
			size = if boss then BattleConfig.BOSS_SIZE else BattleConfig.ENEMY_SIZE,
			boss = boss,
		})
	end
	return enemies
end

-- Pièces gagnées en réussissant la vague (entier, plafonné)
function BattleLogic.waveReward(wave: number): number
	return math.min(BattleConfig.REWARD_MAX, BattleConfig.REWARD_BASE + BattleConfig.REWARD_PER_WAVE * wave)
end

-- Force d'un monstre posé selon sa rareté (Commun si la rareté est inconnue)
function BattleLogic.defenderStats(rarity: string): BattleConfig.DefenderStats
	return BattleConfig.DEFENDERS[rarity] or BattleConfig.DEFENDERS.Common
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
