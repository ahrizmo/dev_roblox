--!strict
-- Règles du tutoriel guidé (pur, sans API Roblox : testé par Lune).
-- La progression est lue dans des données déjà tenues par le serveur : rien à compter à part, et un joueur qui a de
-- l'avance passe directement les objectifs déjà remplis.

local GuideConfig = require(script.Parent.Parent.Config.GuideConfig)

export type Facts = {
	captures: number,
	hasBase: boolean,
	placed: number,
	bestWave: number,
	baseLevel: number,
	monsterLevel: number,
	grapples: { [string]: any },
}

export type Result = {
	done: number, -- objectifs terminés (à sauvegarder)
	completed: { GuideConfig.StepDef }, -- ceux qui viennent de l'être
	reward: number, -- somme de leurs primes
}

local GuideLogic = {}

-- Objectif en cours, nil si le tutoriel est terminé.
function GuideLogic.current(done: number): GuideConfig.StepDef?
	return GuideConfig.STEPS[done + 1]
end

-- Progression d'un objectif, bornée à sa cible.
function GuideLogic.progress(step: GuideConfig.StepDef, facts: Facts): number
	local value = 0
	if step.kind == "Captures" then
		value = facts.captures
	elseif step.kind == "HasBase" then
		value = if facts.hasBase then 1 else 0
	elseif step.kind == "Placed" then
		value = facts.placed
	elseif step.kind == "Wave" then
		value = facts.bestWave
	elseif step.kind == "BaseLevel" then
		value = facts.baseLevel
	elseif step.kind == "MonsterLevel" then
		value = facts.monsterLevel
	elseif step.kind == "Grapple" then
		value = if step.grappleId and facts.grapples[step.grappleId] ~= nil then 1 else 0
	end
	return math.clamp(value, 0, step.target)
end

-- Avance d'autant d'objectifs que possible, toujours dans l'ordre.
function GuideLogic.advance(done: number, facts: Facts): Result
	local completed: { GuideConfig.StepDef } = {}
	local reward = 0
	local index = math.clamp(math.floor(done), 0, #GuideConfig.STEPS)
	while true do
		local step = GuideLogic.current(index)
		if step == nil or GuideLogic.progress(step, facts) < step.target then
			break
		end
		index += 1
		reward += step.reward
		table.insert(completed, step)
	end
	return { done = index, completed = completed, reward = reward }
end

return table.freeze(GuideLogic)
