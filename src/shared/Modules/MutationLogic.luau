--!strict
-- MutationLogic : règles PURES des mutations (tirage, chances exactes, collection, effets des coups).
-- Aucune API Roblox : testé par la CI. Le serveur tire et applique ; l'interface affiche avec les mêmes fonctions,
-- et le simulateur d'équilibrage (BattleSim) utilise les mêmes effets.
-- Une mutation absente est la chaîne vide "".

local MutationConfig = require(script.Parent.Parent.Config.MutationConfig)
local WeightedRandom = require(script.Parent.WeightedRandom)

type MutationDef = MutationConfig.MutationDef
type Entry = { id: string, weight: number }

-- Espèce -> mutation -> nombre de captures (champ `mutations` du profil)
export type Collection = { [string]: { [string]: number } }

-- Effets en cours sur un ennemi du champ de bataille
export type Status = {
	slowLeft: number, -- secondes
	burnLeft: number,
	burnDps: number,
}

local MutationLogic = {}

local byId: { [string]: MutationDef } = {}
local entries: { Entry } = { { id = "", weight = MutationConfig.NONE_WEIGHT } }
for _, def in MutationConfig.MUTATIONS do
	byId[def.id] = def
	table.insert(entries, { id = def.id, weight = def.weight })
end

local function weightOf(entry: Entry): number
	return entry.weight
end

-- Définition d'une mutation, ou nil (aucune mutation, identifiant inconnu ou valeur corrompue)
function MutationLogic.get(id: unknown): MutationDef?
	return if typeof(id) == "string" then byId[id] else nil
end

-- Tirage d'une mutation à l'apparition ("" = aucune). Serveur uniquement.
function MutationLogic.roll(rng: Random): string
	local entry = WeightedRandom.pick(entries, weightOf, rng)
	return if entry then entry.id else ""
end

-- Chances exactes (0..1) par mutation ; clé "" = aucune
function MutationLogic.odds(): { [string]: number }
	local result = {}
	for index, chance in WeightedRandom.odds(entries, weightOf) do
		result[entries[index].id] = chance
	end
	return result
end

function MutationLogic.coinMultiplier(id: unknown): number
	local def = MutationLogic.get(id)
	return if def then def.coinMultiplier else 1
end

function MutationLogic.damageMultiplier(id: unknown): number
	local def = MutationLogic.get(id)
	return if def then def.damageMultiplier else 1
end

function MutationLogic.ignoresArmor(id: unknown): boolean
	local def = MutationLogic.get(id)
	return def ~= nil and def.effect == "Pierce"
end

-- Échelle du modèle d'un monstre dont la hitbox mesure `height` studs de haut (jamais réduit)
function MutationLogic.scaleFor(id: unknown, height: number): number
	local def = MutationLogic.get(id)
	if def == nil or def.scale <= 1 then
		return 1
	end
	return math.clamp(MutationConfig.MAX_SCALED_HEIGHT / height, 1, def.scale)
end

function MutationLogic.owns(collection: Collection, monsterId: string, id: string): boolean
	local owned = collection[monsterId]
	return owned ~= nil and MutationLogic.get(id) ~= nil and (owned[id] or 0) > 0
end

-- Ajoute une capture mutée à la collection. Renvoie (nouvelle pour l'espèce, première mutation de l'espèce).
function MutationLogic.record(collection: Collection, monsterId: string, id: string): (boolean, boolean)
	if MutationLogic.get(id) == nil then
		return false, false
	end
	local owned = collection[monsterId]
	local first = owned == nil or next(owned) == nil
	if owned == nil then
		owned = {}
		collection[monsterId] = owned
	end
	local count = owned[id] or 0
	owned[id] = count + 1
	return count == 0, first
end

-- Mutation active d'une espèce : "" si rien n'est choisi, si elle est inconnue ou si elle n'est pas possédée
function MutationLogic.active(collection: Collection, chosen: { [string]: string }, monsterId: string): string
	local id = chosen[monsterId]
	return if typeof(id) == "string" and MutationLogic.owns(collection, monsterId, id) then id else ""
end

-- Nombre de mutations différentes possédées pour une espèce
function MutationLogic.countOwned(collection: Collection, monsterId: string): number
	local count = 0
	for _, def in MutationConfig.MUTATIONS do
		if MutationLogic.owns(collection, monsterId, def.id) then
			count += 1
		end
	end
	return count
end

function MutationLogic.newStatus(): Status
	return { slowLeft = 0, burnLeft = 0, burnDps = 0 }
end

-- Applique l'effet d'un coup qui a infligé `dealt` dégâts (résistance déjà déduite)
function MutationLogic.applyHit(status: Status, id: string, dealt: number)
	local def = MutationLogic.get(id)
	if def == nil then
		return
	end
	if def.effect == "Slow" then
		status.slowLeft = MutationConfig.SLOW_DURATION
	elseif def.effect == "Burn" then
		local dps = dealt * MutationConfig.BURN_SHARE / MutationConfig.BURN_DURATION
		status.burnDps = if status.burnLeft > 0 then math.max(status.burnDps, dps) else dps
		status.burnLeft = MutationConfig.BURN_DURATION
	end
end

function MutationLogic.speedFactor(status: Status, isBoss: boolean): number
	if status.slowLeft <= 0 then
		return 1
	end
	return 1 - (if isBoss then MutationConfig.SLOW_FACTOR_BOSS else MutationConfig.SLOW_FACTOR)
end

-- Fait avancer les effets de `dt` secondes. Renvoie les dégâts de brûlure à infliger.
function MutationLogic.stepStatus(status: Status, dt: number): number
	status.slowLeft = math.max(0, status.slowLeft - dt)
	if status.burnLeft <= 0 then
		return 0
	end
	local burned = status.burnDps * math.min(dt, status.burnLeft)
	status.burnLeft = math.max(0, status.burnLeft - dt)
	return burned
end

return table.freeze(MutationLogic)
