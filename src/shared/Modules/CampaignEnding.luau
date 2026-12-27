--!strict
-- CampaignEnding : bilan PUR affiché à la fin de la Campagne (UI/CampaignEndingScreen), calculé par le serveur d'après
-- le profil du joueur. Aucune API Roblox : testé automatiquement (Lune, CI).

local MonsterLevelLogic = require(script.Parent.MonsterLevelLogic)
local Types = require(script.Parent.Parent.Types)

export type Member = {
	id: string,
	level: number, -- 0 = pas de niveau (monstre payant)
	mutation: string, -- "" = aucune
}

export type Summary = {
	first: boolean, -- première victoire (faux : dernière vague rejouée)
	reward: number, -- pièces versées pour la dernière vague
	team: { Member }, -- monstres posés, dans l'ordre des socles
	bosses: number,
	coins: number, -- pièces gagnées en Campagne depuis le début
	captures: number,
	species: number, -- espèces capturées, sur speciesTotal
	speciesTotal: number,
}

local CampaignEnding = {}

-- species : identifiants des espèces du jeu (MonsterConfig.MONSTERS). Un profil peut en garder qui ont été retirées.
function CampaignEnding.summary(data: Types.PlayerData, species: { string }, reward: number, first: boolean): Summary
	local known: { [string]: boolean } = {}
	local captured = 0
	for _, id in species do
		known[id] = true
		if data.bestiary[id] then
			captured += 1
		end
	end
	local paid: { [string]: boolean } = data.paidMonsters
	local slots: { number } = {}
	for key in data.basePlacements do
		local slot = tonumber(key)
		if slot then
			table.insert(slots, slot)
		end
	end
	table.sort(slots)
	local team: { Member } = {}
	for _, slot in slots do
		local id = data.basePlacements[tostring(slot)]
		if id and (known[id] or paid[id]) then
			table.insert(team, {
				id = id,
				level = if paid[id] then 0 else MonsterLevelLogic.clampLevel(data.monsterLevels[id]),
				mutation = data.activeMutations[id] or "",
			})
		end
	end
	return {
		first = first,
		reward = reward,
		team = team,
		bosses = data.campaign.bossesDefeated,
		coins = data.campaign.coinsEarned,
		captures = data.totalCaptures,
		species = captured,
		speciesTotal = #species,
	}
end

return CampaignEnding
