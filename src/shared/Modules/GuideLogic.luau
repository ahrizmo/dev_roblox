--!strict
-- Règles du tutoriel guidé et des quêtes de progression (pur, sans API Roblox : testé par Lune).
-- La progression est lue dans des données déjà tenues par le serveur : rien à compter à part, et un joueur qui a de
-- l'avance passe directement les objectifs déjà remplis.

local GrappleStoreConfig = require(script.Parent.Parent.Config.GrappleStoreConfig)
local GuideConfig = require(script.Parent.Parent.Config.GuideConfig)

export type Facts = {
	captures: number,
	hasBase: boolean,
	placed: number,
	bestWave: number,
	baseLevel: number,
	monsterLevel: number,
	grapples: { [string]: { level: number } },
	zones: { [string]: boolean },
	parkours: { [string]: number },
	species: { [string]: number }, -- zone -> espèces capturées
	rarities: { [string]: number }, -- rareté, ou « zone/rareté » -> espèces capturées
	secrets: number,
	collections: number,
	pets: number, -- familiers possédés
	freeEggs: number, -- œufs gratuits prêts à ouvrir
	usedPortal: boolean, -- a pris un portail du hub depuis son arrivée sur le serveur
}

export type Result = {
	done: number, -- objectifs terminés (à sauvegarder)
	completed: { GuideConfig.StepDef }, -- ceux qui viennent de l'être
	reward: number, -- somme de leurs primes
	chapter: GuideConfig.ChapterDef?, -- dernier chapitre terminé à l'instant
}

local GuideLogic = {}

-- Objectif en cours, nil si le tutoriel est terminé.
function GuideLogic.current(done: number): GuideConfig.StepDef?
	return GuideConfig.STEPS[done + 1]
end

-- Une quête annexe infaisable cacherait l'objectif en cours pendant longtemps
local function isReady(step: GuideConfig.StepDef, facts: Facts): boolean
	if step.kind == "Pets" then
		return facts.freeEggs > 0 or facts.pets > 0
	elseif step.kind == "Portal" then
		return facts.usedPortal or next(facts.parkours) ~= nil -- un parcours fini = un portail ouvert
	end
	return true
end

-- Première quête annexe à montrer (pas encore finie, faisable tout de suite) ; nil = aucune.
function GuideLogic.side(done: number, finished: { [string]: boolean }, facts: Facts): GuideConfig.StepDef?
	for _, side in GuideConfig.SIDE_QUESTS do
		if done >= side.after and not finished[side.step.id] and isReady(side.step, facts) then
			return side.step
		end
	end
	return nil
end

-- Possède-t-il le grappin d'un monde plus avancé ? Améliorer l'ancien n'a alors plus d'intérêt.
local function hasLaterGrapple(grappleId: string, facts: Facts): boolean
	local later = false
	for _, offer in GrappleStoreConfig.OFFERS do -- dans l'ordre des mondes
		if later and facts.grapples[offer.id] ~= nil then
			return true
		end
		later = later or offer.id == grappleId
	end
	return false
end

-- Chapitre d'un objectif (numéro, fiche) et rang de l'objectif dans ce chapitre ; nil si tout est terminé.
function GuideLogic.chapter(done: number): (number?, GuideConfig.ChapterDef?, number)
	for index, chapter in GuideConfig.CHAPTERS do
		local rank = done + 2 - chapter.first
		if rank >= 1 and rank <= chapter.count then
			return index, chapter, rank
		end
	end
	return nil, nil, 0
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
	elseif step.kind == "GrappleLevel" then
		for id, owned in facts.grapples do
			if step.grappleId == nil or step.grappleId == id then
				value = math.max(value, owned.level)
			end
		end
		if step.grappleId and hasLaterGrapple(step.grappleId, facts) then
			value = step.target
		end
	elseif step.kind == "Zone" then
		value = if step.zoneId and facts.zones[step.zoneId] == true then 1 else 0
	elseif step.kind == "ParkourDone" then
		value = if step.zoneId and facts.parkours[step.zoneId] ~= nil then 1 else 0
	elseif step.kind == "Species" and step.zoneId then
		value = facts.species[step.zoneId] or 0
	elseif step.kind == "Rarity" and step.rarity then
		value = facts.rarities[if step.zoneId then `{step.zoneId}/{step.rarity}` else step.rarity] or 0
	elseif step.kind == "Secrets" then
		value = facts.secrets
	elseif step.kind == "Collections" then
		value = facts.collections
	elseif step.kind == "Pets" then
		value = facts.pets
	elseif step.kind == "Portal" then
		value = if facts.usedPortal then 1 else 0
	end
	return math.clamp(value, 0, step.target)
end

-- Avance d'autant d'objectifs que possible, toujours dans l'ordre.
function GuideLogic.advance(done: number, facts: Facts): Result
	local completed: { GuideConfig.StepDef } = {}
	local reward = 0
	local finished: GuideConfig.ChapterDef? = nil
	local index = math.clamp(math.floor(done), 0, #GuideConfig.STEPS)
	while true do
		local step = GuideLogic.current(index)
		if step == nil or GuideLogic.progress(step, facts) < step.target then
			break
		end
		local _, chapter, rank = GuideLogic.chapter(index)
		if chapter and rank == chapter.count then
			finished = chapter
		end
		index += 1
		reward += step.reward
		table.insert(completed, step)
	end
	return { done = index, completed = completed, reward = reward, chapter = finished }
end

return table.freeze(GuideLogic)
