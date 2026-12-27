--!strict
-- PetLogic : règles des familiers (pur, testé par la CI). Le serveur applique, la fenêtre affiche les mêmes calculs.

local PetConfig = require(script.Parent.Parent.Config.PetConfig)

local PetLogic = {}

-- Familier actif valide (connu et possédé), sinon nil.
function PetLogic.active(owned: { [string]: boolean }, equipped: string): PetConfig.PetDef?
	return if owned[equipped] then PetConfig.PETS[equipped] else nil
end

-- Bonus du familier actif pour ce type de gain (0 = aucun).
function PetLogic.bonus(owned: { [string]: boolean }, equipped: string, kind: PetConfig.BonusKind): number
	local pet = PetLogic.active(owned, equipped)
	return if pet and pet.bonusKind == kind then pet.bonus else 0
end

-- Gain entier après bonus : au moins +1, sinon +3 % ne se verrait jamais sur un petit gain.
function PetLogic.apply(amount: number, bonus: number): number
	if bonus <= 0 or amount <= 0 then
		return amount
	end
	return amount + math.max(1, math.floor(amount * bonus + 0.5))
end

function PetLogic.describe(pet: PetConfig.PetDef): string
	local target = if pet.bonusKind == "Coins" then "Coins" else "monster EXP"
	return `+{math.floor(pet.bonus * 100 + 0.5)}% {target}`
end

-- Ce qui peut être signalé : un monstre présent, ou un lieu secret (secret = true).
export type SenseTarget = { rarity: string?, mutation: string?, monsterId: string?, secret: boolean? }
export type Candidate = { key: any, score: number, distance: number }

local RARITY_SCORE: { [string]: number } =
	{ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7 }
local MUTATION_SCORE: { [string]: number } = { Spectral = 5.5, Prismatic = 6.5 }
local OTHER_MUTATION_SCORE = 3.5
local SECRET_PLACE_SCORE = 5
local NEW_SPECIES_SCORE = 10

-- Intérêt de cette cible pour ce familier (plus grand = plus rare), nil = il ne la sent pas.
function PetLogic.senseScore(pet: PetConfig.PetDef, target: SenseTarget, captured: { [string]: any }): number?
	local sense = pet.sense
	if target.secret then
		return if sense.secrets then SECRET_PLACE_SCORE else nil
	end
	local best: number? = nil
	local function consider(score: number)
		best = math.max(best or 0, score)
	end
	local rarity, mutation, monsterId = target.rarity, target.mutation, target.monsterId
	if sense.newSpecies and monsterId and captured[monsterId] == nil then
		consider(NEW_SPECIES_SCORE)
	end
	if sense.rarities and rarity and table.find(sense.rarities, rarity) then
		consider(RARITY_SCORE[rarity] or 0)
	end
	if
		mutation
		and mutation ~= ""
		and (sense.anyMutation or (sense.mutations and table.find(sense.mutations, mutation) ~= nil))
	then
		consider(MUTATION_SCORE[mutation] or OTHER_MUTATION_SCORE)
	end
	return best
end

-- Cible à signaler : la cible en cours tant qu'elle reste à portée (+ marge), sinon la plus rare, puis la plus proche.
function PetLogic.pickTarget(candidates: { Candidate }, range: number, current: any): Candidate?
	local best: Candidate? = nil
	for _, candidate in candidates do
		if
			current ~= nil
			and candidate.key == current
			and candidate.distance <= range + PetConfig.SENSE_KEEP_MARGIN
		then
			return candidate
		end
		if
			candidate.distance <= range
			and (
				best == nil
				or candidate.score > best.score
				or (candidate.score == best.score and candidate.distance < best.distance)
			)
		then
			best = candidate
		end
	end
	return best
end

-- Niveau de lien (1 à 10) pour ce nombre de points ; valeur absente ou abîmée = niveau 1.
function PetLogic.bondLevel(points: number?): number
	local value = if typeof(points) == "number" and points == points then points else 0
	local level = 1
	for index, threshold in PetConfig.BOND_THRESHOLDS do
		if value >= threshold then
			level = index
		end
	end
	return level
end

-- Points gagnés dans le niveau en cours et points demandés (nil au niveau maximal).
function PetLogic.bondProgress(points: number?): (number, number?)
	local value = if typeof(points) == "number" and points == points then points else 0
	local level = PetLogic.bondLevel(value)
	local from, to = PetConfig.BOND_THRESHOLDS[level], PetConfig.BOND_THRESHOLDS[level + 1]
	return math.max(0, value - from), if to then to - from else nil
end

-- Points après un gain, plafonnés au dernier palier.
function PetLogic.addBond(points: number?, gain: number): number
	local value = if typeof(points) == "number" and points == points then points else 0
	local thresholds = PetConfig.BOND_THRESHOLDS
	return math.clamp(value + math.max(0, math.floor(gain)), 0, thresholds[#thresholds])
end

-- Points de lien que les familiers possédés peuvent encore recevoir
function PetLogic.bondRoom(owned: { [string]: boolean }, bonds: { [string]: number }): number
	local thresholds = PetConfig.BOND_THRESHOLDS
	local room = 0
	for id in PetConfig.PETS do
		if owned[id] then
			room += thresholds[#thresholds] - PetLogic.addBond(bonds[id], 0)
		end
	end
	return room
end

-- Familier qui reçoit le lien d'un doublon : lui-même, ou le moins avancé si son lien est déjà au maximum
function PetLogic.bondReceiver(owned: { [string]: boolean }, bonds: { [string]: number }, petId: string): string
	local thresholds = PetConfig.BOND_THRESHOLDS
	local max = thresholds[#thresholds]
	local best, least = petId, PetLogic.addBond(bonds[petId], 0)
	if least < max then
		return petId
	end
	for _, id in PetConfig.PET_ORDER do
		local points = PetLogic.addBond(bonds[id], 0)
		if owned[id] and points < least then
			best, least = id, points
		end
	end
	return best
end

function PetLogic.nextReward(level: number): { read level: number, read text: string }?
	for _, reward in PetConfig.BOND_REWARDS do
		if reward.level > level then
			return reward
		end
	end
	return nil
end

function PetLogic.senseRange(pet: PetConfig.PetDef, level: number): number
	return pet.sense.range + PetConfig.SENSE_RANGE_PER_LEVEL * (level - 1)
end

return table.freeze(PetLogic)
