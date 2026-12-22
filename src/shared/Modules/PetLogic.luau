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
	local target = if pet.bonusKind == "Coins" then "de pièces" else "d'EXP de monstre"
	return `+{math.floor(pet.bonus * 100 + 0.5)} % {target}`
end

return table.freeze(PetLogic)
