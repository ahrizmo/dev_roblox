--!strict
-- Règles de la séquence d'ouverture : déroulé, tension, éventail (pur, testé par la CI).

local OpeningConfig = require(script.Parent.Parent.Config.OpeningConfig)

export type Plan = {
	final: string, -- meilleure rareté du butin
	shown: string, -- rareté annoncée d'abord (différente de `final` seulement en fausse alerte)
	fakeOut: boolean,
	announceAt: number,
	fizzleAt: number, -- égal à surgeAt et openAt sans fausse alerte
	surgeAt: number,
	openAt: number,
}

export type Slot = { x: number, row: number, drop: number, rotation: number }

type Rng = { NextNumber: (self: any) -> number }

local OpeningLogic = {}

function OpeningLogic.level(rarity: string): OpeningConfig.Level
	return OpeningConfig.LEVELS[rarity] or OpeningConfig.LEVELS.Common
end

function OpeningLogic.best(rarities: { string }): string
	local best = rarities[1] or "Common"
	for _, rarity in rarities do
		if OpeningLogic.level(rarity).order > OpeningLogic.level(best).order then
			best = rarity
		end
	end
	return best
end

-- Raretés annonçables avant `final` dans une fausse alerte, toutes plus basses
local function lowerRarities(final: string): { string }
	local floor = OpeningLogic.level(OpeningConfig.FAKE_OUT_FLOOR).order
	local top = OpeningLogic.level(final).order
	local list: { string } = {}
	for id, level in OpeningConfig.LEVELS do
		if level.order >= floor and level.order < top then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		return OpeningLogic.level(a).order < OpeningLogic.level(b).order
	end)
	return list
end

-- forced : fausse alerte imposée (vrai / faux) par l'aperçu du menu Test ; nil = au hasard
function OpeningLogic.plan(final: string, rng: Rng, forced: boolean?): Plan
	local level = OpeningLogic.level(final)
	local lower = lowerRarities(final)
	local allowed = level.order >= OpeningConfig.FAKE_OUT_FROM and #lower > 0
	local roll = rng:NextNumber()
	local fakeOut = allowed and (if forced ~= nil then forced else roll < OpeningConfig.FAKE_OUT_CHANCE)
	local shown = final
	if fakeOut then
		shown = lower[math.clamp(math.floor(rng:NextNumber() * #lower) + 1, 1, #lower)]
	end
	local first = OpeningLogic.level(shown).anticipation
	local surgeAt = if fakeOut then first + OpeningConfig.FIZZLE_TIME else first
	return {
		final = final,
		shown = shown,
		fakeOut = fakeOut,
		announceAt = first * OpeningConfig.ANNOUNCE_AT,
		fizzleAt = first,
		surgeAt = surgeAt,
		openAt = if fakeOut then surgeAt + OpeningConfig.SURGE_TIME else first,
	}
end

-- Rareté annoncée à l'instant t (nil = pas encore)
function OpeningLogic.rarityAt(plan: Plan, t: number): string?
	if t < plan.announceAt then
		return nil
	end
	return if plan.fakeOut and t >= plan.surgeAt then plan.final else plan.shown
end

-- Tension de 0 à 1 : montée qui s'accélère ; en fausse alerte, retombe en grésillant puis bondit
function OpeningLogic.charge(plan: Plan, t: number): number
	if not plan.fakeOut then
		return math.clamp(t / plan.openAt, 0, 1) ^ 1.6
	elseif t < plan.fizzleAt then
		return 0.6 * math.clamp(t / plan.fizzleAt, 0, 1) ^ 1.6
	elseif t < plan.surgeAt then
		local k = (t - plan.fizzleAt) / (plan.surgeAt - plan.fizzleAt)
		return 0.6 - 0.5 * k
	end
	local k = math.clamp((t - plan.surgeAt) / (plan.openAt - plan.surgeAt), 0, 1)
	return 0.1 + 0.9 * math.sqrt(k)
end

-- Cycles par seconde du tremblement. L'appelant cumule la phase image par image (jamais temps × vitesse variable).
function OpeningLogic.wobbleRate(charge: number): number
	return 3 + 9 * charge
end

-- Compression / étirement à volume constant : largeur, hauteur, puis inclinaison en degrés
function OpeningLogic.pose(phase: number, charge: number): (number, number, number)
	local amount = 0.02 + 0.1 * charge
	local width = 1 + math.sin(phase * math.pi * 2) * amount
	return width, 1 / width, math.sin(phase * math.pi * 2 * 1.5) * 7 * charge
end

-- Place de chaque carte dans l'éventail ; la première est la mieux placée (milieu de la rangée du haut).
-- x : en largeurs de carte depuis le centre ; drop : en hauteurs de carte (les bords descendent).
function OpeningLogic.fan(count: number): { Slot }
	local columns = OpeningConfig.COLUMNS
	local slots: { Slot } = {}
	for index = 1, count do
		local row = math.floor((index - 1) / columns)
		local inRow = math.min(columns, count - row * columns)
		local x = (index - 1) % columns - (inRow - 1) / 2
		table.insert(slots, { x = x, row = row, drop = 0.025 * x * x, rotation = x * 3 })
	end
	table.sort(slots, function(a: Slot, b: Slot)
		if a.row ~= b.row then
			return a.row < b.row
		elseif math.abs(a.x) ~= math.abs(b.x) then
			return math.abs(a.x) < math.abs(b.x)
		end
		return a.x < b.x
	end)
	return slots
end

-- Vol d'une carte (k de 0 à 1) : avancée, et hauteur au-dessus de la ligne droite (arc, puis petit rebond à l'arrivée)
function OpeningLogic.flight(k: number): (number, number)
	k = math.clamp(k, 0, 1)
	if k < 0.75 then
		local u = k / 0.75
		return u, 4 * u * (1 - u)
	end
	local u = (k - 0.75) / 0.25
	return 1, 0.2 * 4 * u * (1 - u)
end

return table.freeze(OpeningLogic)
