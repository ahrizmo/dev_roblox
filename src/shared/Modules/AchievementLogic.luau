--!strict
-- Règles des succès permanents (pur, sans API Roblox : testé par Lune). Même calcul au serveur et à l'écran.

local AchievementConfig = require(script.Parent.Parent.Config.AchievementConfig)

export type Stats = { [string]: number } -- AchievementConfig.StatId -> valeur du profil
export type Claimed = { [string]: number } -- id du succès -> paliers déjà réclamés

local AchievementLogic = {}

function AchievementLogic.claimedTiers(def: AchievementConfig.AchievementDef, claimed: Claimed): number
	local value = claimed[def.id]
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, #def.tiers)
end

-- Paliers atteints (réclamés ou non)
function AchievementLogic.reachedTiers(def: AchievementConfig.AchievementDef, stats: Stats): number
	local value = stats[def.stat] or 0
	local reached = 0
	for index, tier in def.tiers do
		if value >= tier.goal then
			reached = index
		end
	end
	return reached
end

-- Palier en cours (prochain à réclamer) ; nil = succès terminé
function AchievementLogic.current(def: AchievementConfig.AchievementDef, claimed: Claimed): AchievementConfig.Tier?
	return def.tiers[AchievementLogic.claimedTiers(def, claimed) + 1]
end

-- Palier que le joueur peut réclamer maintenant (dans l'ordre), sinon nil
function AchievementLogic.claimable(
	def: AchievementConfig.AchievementDef,
	stats: Stats,
	claimed: Claimed
): AchievementConfig.Tier?
	local tier = AchievementLogic.current(def, claimed)
	return if tier and (stats[def.stat] or 0) >= tier.goal then tier else nil
end

-- « Tout réclamer » : chaque palier atteint, dans l'ordre. Note tout comme reçu, renvoie les Étoiles à verser.
function AchievementLogic.claimAll(stats: Stats, claimed: Claimed): number
	local stars = 0
	for _, def in AchievementConfig.ACHIEVEMENTS do
		local tier = AchievementLogic.claimable(def, stats, claimed)
		while tier do
			claimed[def.id] = AchievementLogic.claimedTiers(def, claimed) + 1
			stars += tier.stars
			tier = AchievementLogic.claimable(def, stats, claimed)
		end
	end
	return stars
end

-- Nombre de paliers à réclamer, tous succès confondus (pastille du bouton Quêtes)
function AchievementLogic.countClaimable(stats: Stats, claimed: Claimed): number
	local count = 0
	for _, def in AchievementConfig.ACHIEVEMENTS do
		count += math.max(0, AchievementLogic.reachedTiers(def, stats) - AchievementLogic.claimedTiers(def, claimed))
	end
	return count
end

return table.freeze(AchievementLogic)
