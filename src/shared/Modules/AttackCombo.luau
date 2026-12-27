--!strict
-- AttackCombo : attaques longues d'un monstre posé (AttackConfig.COMBOS), jouées sur plusieurs coups d'affilée. Module PUR, testé.
-- Le serveur garde sa cadence et ses dégâts habituels : un coup = un temps de l'attaque. Il choisit seulement l'attaque et
-- le temps en cours, envoyés dans BattleShot : tous les joueurs voient donc la même.

local AttackConfig = require(script.Parent.Parent.Config.AttackConfig)

export type State = {
	index: number, -- rang de l'attaque dans la liste du monstre (0 = aucune encore)
	beat: number, -- temps en cours (1..beats)
	at: number, -- instant du dernier coup (s)
}

-- Un trou plus long que cette part de la cadence (plus d'ennemi à portée) : l'attaque est finie, la suivante repart du début
local GAP = 1.6

local AttackCombo = {}

function AttackCombo.new(): State
	return { index = 0, beat = 0, at = -math.huge }
end

function AttackCombo.current(monsterId: string, state: State): AttackConfig.ComboDef?
	local combos = AttackConfig.COMBOS[monsterId]
	return if combos then combos[state.index] else nil
end

-- Passe au coup suivant. `roll` (0..1) choisit l'attaque ; jamais deux fois la même d'affilée.
function AttackCombo.advance(monsterId: string, state: State, now: number, cooldown: number, roll: number)
	local combos = AttackConfig.COMBOS[monsterId]
	if combos == nil then
		return
	end
	local running = combos[state.index]
	local late = now - state.at > cooldown * GAP
	state.at = now
	if running and state.beat < running.beats and not late then
		state.beat += 1
		return
	end
	state.beat = 1
	if #combos == 1 then
		state.index = 1
		return
	end
	local choices = if state.index == 0 then #combos else #combos - 1
	local pick = math.min(choices, 1 + math.floor(roll * choices))
	if state.index > 0 and pick >= state.index then
		pick += 1
	end
	state.index = pick
end

-- Secondes entre le départ de ce temps et ses dégâts
function AttackCombo.impactDelay(combo: AttackConfig.ComboDef, beat: number, cooldown: number): number
	return combo.impact[beat] * cooldown
end

return table.freeze(AttackCombo)
