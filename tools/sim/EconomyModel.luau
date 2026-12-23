--!nocheck
-- Modèle de l'économie (hors jeu) : une partie complète simulée avec les VRAIES configs — captures, Campagne en
-- arrière-plan, achats, primes uniques, missions. Utilisé par tools/sim/economy_sim et par les tests Lune.
-- Hypothèses sur le joueur : PLAYERS ci-dessous. Ce sont des estimations, à recaler avec de vraies parties.
--   local model = require("./EconomyModel")(loadModule, readFile)

return function(loadModule, readFile)
	local Config = "src/shared/Config/"
	local Modules = "src/shared/Modules/"
	local BaseConfig = loadModule(Config .. "BaseConfig.luau")
	local BattleRewards = loadModule(Modules .. "BattleRewards.luau")
	local BattleLogic = loadModule(Modules .. "BattleLogic.luau")
	local BattleSim = loadModule(Modules .. "BattleSim.luau")
	local BattleDifficulty = loadModule(Modules .. "BattleDifficulty.luau")
	local CaptureConfig = loadModule(Config .. "CaptureConfig.luau")
	local CaptureLogic = loadModule(Modules .. "CaptureLogic.luau")
	local CampaignConfig = loadModule(Config .. "CampaignConfig.luau")
	local EconomyConfig = loadModule(Config .. "EconomyConfig.luau")
	local GrappleConfig = loadModule(Config .. "GrappleConfig.luau")
	local GuideConfig = loadModule(Config .. "GuideConfig.luau")
	local MissionConfig = loadModule(Config .. "MissionConfig.luau")
	local MonsterLevelLogic = loadModule(Modules .. "MonsterLevelLogic.luau")
	local MutationConfig = loadModule(Config .. "MutationConfig.luau")
	local SpawnConfig = loadModule(Config .. "SpawnConfig.luau")
	local StoreConfig = loadModule(Config .. "GrappleStoreConfig.luau")
	local ZoneConfig = loadModule(Config .. "ZoneConfig.luau")

	local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

	-- choices : monstres comparés avant de viser ; search : trajet, visée et tirs ratés (s) ; busy : part du temps hors
	-- capture (base, magasins, pose) ; day : heures jouées par jour (missions)
	local PLAYERS = {
		casual = {
			clicks = 4.5,
			reaction = 0.75,
			spread = 0.2,
			errors = 0.1,
			choices = 1,
			search = 40,
			busy = 0.35,
			day = 1,
		},
		average = {
			clicks = 5.5,
			reaction = 0.65,
			spread = 0.2,
			errors = 0.07,
			choices = 2,
			search = 30,
			busy = 0.3,
			day = 1.5,
		},
		expert = {
			clicks = 7,
			reaction = 0.5,
			spread = 0.12,
			errors = 0.03,
			choices = 3,
			search = 20,
			busy = 0.2,
			day = 3,
		},
	}

	local function newRng(seed: number)
		local state = seed
		return function()
			state = (state * 48271) % 2147483647
			return (state - 1) / 2147483646
		end
	end

	-- Espèces de chaque zone, par rareté (MonsterConfig dépend de l'API Roblox : lu comme du texte)
	local species = {}
	for rarity, zone in readFile(Config .. "MonsterConfig.luau"):gmatch('rarity = "(%w+)",%s+zone = "(%w+)"') do
		species[zone] = species[zone] or {}
		species[zone][rarity] = (species[zone][rarity] or 0) + 1
	end

	local ZONES = ZoneConfig.getOrdered()
	local ARRIVAL = 240 -- s : découverte d'un monde et parcours d'obstacles

	-- Une vague ne dépend que de l'équipe et du numéro (graine fixe par vague) : résultats gardés
	local waveCache = {}
	local function fight(defenders, key, wave)
		local id = `{key}#{wave}`
		if waveCache[id] == nil then
			waveCache[id] = BattleSim.campaignWave(defenders, wave, newRng(wave * 977 + 5))
		end
		return waveCache[id]
	end

	-- ===== Mini-jeu de capture (mêmes règles que CaptureService) =====

	local function captureOnce(rarity, power, player, rng)
		local d = CaptureConfig.DIFFICULTIES[rarity]
		local gauge, elapsed, clock, misses = CaptureConfig.START_GAUGE, 0, 0, 0
		local window = d.qteWindow * power.fillSpeed + CaptureConfig.QTE_LATENCY_GRACE
		local function key()
			local delay = player.reaction + (rng() + rng() - 1) * player.spread * 2
			local ok = rng() >= player.errors and delay <= window
			clock += math.min(delay, window) + CaptureConfig.QTE_GAP
			if not ok then
				misses += 1
			end
			return ok
		end
		while true do
			-- Phase Reel
			local reel = 0
			while gauge < 1 and reel < d.reelDuration do
				reel += 0.05
				elapsed += 0.05
				clock += 0.05
				gauge += (math.min(player.clicks, CaptureConfig.MAX_COUNTED_CLICKS_PER_SECOND) * CaptureConfig.CLICK_GAIN * power.clickPower - d.decayPerSecond / power.pullPower) * 0.05
				if gauge <= 0 or elapsed >= d.maxDuration then
					return false, clock, false
				end
			end
			if gauge < 1 then
				local wrong = 0
				for _ = 1, d.qtePrompts do
					if key() then
						gauge += d.qteSuccessBonus
					else
						wrong += 1
						gauge -= d.qteMissPenalty / power.pullPower
					end
					if gauge >= 1 or gauge <= 0 then
						break
					end
				end
				if gauge <= 0 then
					return false, clock, false
				end
				if wrong == 0 then
					gauge += CaptureConfig.PERFECT_BONUS
				end
			end
			if gauge >= 1 then
				local wrong = 0
				for _ = 1, d.finalPrompts do
					if not key() then
						wrong += 1
						if wrong > d.finalAllowedMisses then
							break
						end
					end
				end
				if wrong <= d.finalAllowedMisses then
					return true, clock, misses == 0
				end
				gauge = CaptureConfig.FINAL_FAIL_GAUGE
			end
		end
	end

	local oddsCache = {}
	-- { chance, time, perfect } d'une capture : grappin donné, dans une zone, pour un profil de joueur
	local function captureOdds(rarity, grapple, level, zoneId, playerId)
		local id = `{rarity}/{grapple}/{level}/{zoneId}/{playerId}`
		if oddsCache[id] == nil then
			local power = CaptureLogic.effectivePower(
				GrappleConfig.getStats(grapple, level),
				GrappleConfig.GRAPPLES[StoreConfig.getZoneGrapple(zoneId)],
				GrappleConfig.GRAPPLES[StoreConfig.REFERENCE_GRAPPLE]
			)
			local rng, n = newRng(4242), 300
			local wins, time, perfect = 0, 0, 0
			for _ = 1, n do
				local ok, t, clean = captureOnce(rarity, power, PLAYERS[playerId], rng)
				wins += if ok then 1 else 0
				perfect += if clean then 1 else 0
				time += t
			end
			oddsCache[id] = { chance = wins / n, time = time / n, perfect = if wins > 0 then perfect / wins else 0 }
		end
		return oddsCache[id]
	end

	local mutationFactor = MutationConfig.NONE_WEIGHT
	do
		local total = MutationConfig.NONE_WEIGHT
		for _, mutation in MutationConfig.MUTATIONS do
			mutationFactor += mutation.weight * mutation.coinMultiplier
			total += mutation.weight
		end
		mutationFactor /= total
	end

	local function pickRarity(zoneId, tier, rng)
		local total = 0
		for _, rarity in RARITIES do
			if species[zoneId][rarity] then
				total += tier.rarityWeights[rarity]
			end
		end
		local roll = rng() * total
		for _, rarity in RARITIES do
			if species[zoneId][rarity] then
				roll -= tier.rarityWeights[rarity]
				if roll < 0 then
					return rarity
				end
			end
		end
		return "Common"
	end

	local function dps(rarity, level)
		local stats = BattleLogic.defenderStats(rarity, level)
		return stats.damage / stats.cooldown
	end

	-- ===== Partie complète =====

	-- options : player ("average"), hours, seed, missions (true), battle (true)
	-- Renvoie { zones = { { id, at, wave, ... } }, sources, sinks, log par heure }
	local function play(options)
		local playerId = options.player or "average"
		local player = PLAYERS[playerId]
		local rng = newRng(options.seed or 1)
		local limit = (options.hours or 20) * 3600

		local s = {
			time = ARRIVAL,
			coins = 0,
			xp = 0,
			fragments = 0,
			captures = 0,
			streak = 0,
			perfects = 0,
			grapple = "Starter",
			grappleLevel = 1,
			base = 1,
			best = 0,
			wave = 1,
			zone = 1,
			milestones = 0,
			guide = 0,
			monsters = {}, -- { rarity, zone, level }
			owned = {},
		}
		local sources, sinks, zoneSources = {}, {}, {}
		local entered = { { id = ZONES[1].id, at = 0, wave = 0, base = 1 } }
		local events = {}

		local function earn(amount, source)
			amount = math.floor(amount + 0.5)
			s.coins += amount
			sources[source] = (sources[source] or 0) + amount
			local bag = zoneSources[s.zone] or {}
			zoneSources[s.zone] = bag
			bag[source] = (bag[source] or 0) + amount
		end
		local function spend(cost, sink)
			s.coins -= cost
			sinks[sink] = (sinks[sink] or 0) + cost
		end

		local function lineup()
			table.sort(s.monsters, function(a, b)
				return dps(a.rarity, a.level) > dps(b.rarity, b.level)
			end)
			local list, key = {}, ""
			for i = 1, math.min(s.base, #s.monsters) do
				local m = s.monsters[i]
				key ..= `{m.rarity}{m.level},`
				local stats = BattleLogic.defenderStats(m.rarity, m.level)
				table.insert(list, { damage = stats.damage, range = stats.range, cooldown = stats.cooldown })
			end
			return list, key
		end
		local function nextWave()
			local list, key = lineup()
			return fight(list, key, s.wave)
		end

		local function guideStep()
			local step = GuideConfig.STEPS[s.guide + 1]
			while step do
				local value = 0
				if step.kind == "Captures" then
					value = s.captures
				elseif step.kind == "HasBase" or step.kind == "Placed" then
					value = if s.captures >= 5 then 1 else 0
				elseif step.kind == "Wave" then
					value = s.best
				elseif step.kind == "BaseLevel" then
					value = s.base
				elseif step.kind == "Grapple" then
					value = if s.grapple ~= "Starter" then 1 else 0
				elseif step.kind == "MonsterLevel" then
					for _, m in s.monsters do
						value = math.max(value, m.level)
					end
				end
				if value < step.target then
					return
				end
				s.guide += 1
				earn(step.reward, "guide")
				step = GuideConfig.STEPS[s.guide + 1]
			end
		end

		-- Achats, dans l'ordre d'un joueur raisonnable ; met de côté pour la zone suivante et son grappin
		local function shop(income)
			for _ = 1, 40 do
				local offer = StoreConfig.OFFERS[s.zone]
				if s.grapple ~= offer.id then
					if s.coins < offer.price then
						-- La Forêt s'achète après les deux premiers socles (ordre du tutoriel)
						if s.zone > 1 or s.base >= 2 then
							return
						end
					else
						spend(offer.price, "grapples")
						s.grapple, s.grappleLevel = offer.id, 1
						continue
					end
				end
				local nextZone = ZONES[s.zone + 1]
				if nextZone and s.best >= nextZone.unlock.requiredWave then
					if s.coins < nextZone.unlock.cost then
						return
					end
					spend(nextZone.unlock.cost, "zones")
					s.zone += 1
					s.time += ARRIVAL
					table.insert(
						entered,
						{ id = nextZone.id, at = s.time, wave = s.best, base = s.base, team = (lineup()) }
					)
					if nextZone.world.parkour then
						earn(nextZone.world.parkour.reward, "unique")
					end
					continue
				end
				-- Meilleur gain de force par pièce : socle ou niveau d'un monstre posé
				local bestValue, bestCost, action = 0, 0, nil
				local saving = false
				if s.base < BaseConfig.MAX_LEVEL and #s.monsters > s.base then
					lineup()
					local m = s.monsters[s.base + 1]
					local cost = BaseConfig.UPGRADE_COST[s.base + 1]
					bestValue, bestCost = dps(m.rarity, m.level) / cost, cost
					action = function()
						s.base += 1
						spend(cost, "base")
					end
				end
				lineup()
				for i = 1, math.min(s.base, #s.monsters) do
					local m = s.monsters[i]
					local cost = MonsterLevelLogic.nextCost(m.rarity, m.level)
					local xp = MonsterLevelLogic.nextXp(m.rarity, m.level)
					if cost and xp <= s.xp then
						local value = (dps(m.rarity, m.level + 1) - dps(m.rarity, m.level)) / cost
						if value > bestValue then
							bestValue, bestCost = value, cost
							action = function()
								m.level += 1
								s.xp -= xp
								spend(cost, "monsters")
							end
						end
					end
				end
				-- Grappin : un niveau dès qu'il coûte moins de 6 captures
				local upgrade = GrappleConfig.getUpgradeCost(s.grapple, s.grappleLevel)
				if upgrade and upgrade <= income * 6 then
					if s.coins < upgrade then
						saving = true
					else
						spend(upgrade, "grappleLevels")
						s.grappleLevel += 1
						continue
					end
				end
				if saving or action == nil or s.coins < bestCost then
					return
				end
				action()
			end
		end

		-- Île la plus avancée ouverte de la zone
		local function island()
			local areas = ZONES[s.zone].world.areas
			for i = #areas, 1, -1 do
				if areas[i].unlock == nil or s.best >= areas[i].unlock.requiredWave then
					return SpawnConfig.TIERS[areas[i].tier]
				end
			end
			return SpawnConfig.TIERS.Beginner
		end

		local dailyDone, secretsDone, collected = 0, 0, {}
		local waveEnds, waveWon = nil, false
		local income = 10
		while s.time < limit do
			local zone = ZONES[s.zone]
			local tier = island()
			-- Le joueur vise le monstre le plus rentable parmi ceux qu'il voit et peut capturer
			local target, targetValue, odds = nil, -1, nil
			for _ = 1, player.choices do
				local rarity = pickRarity(zone.id, tier, rng)
				local o = captureOdds(rarity, s.grapple, s.grappleLevel, zone.id, playerId)
				local value = EconomyConfig.CAPTURE_REWARDS[rarity] * o.chance / (o.time + player.search)
				if value > targetValue then
					target, targetValue, odds = rarity, value, o
				end
			end
			s.time += (odds.time + player.search) / (1 - player.busy)

			-- Campagne en arrière-plan : les vagues finies pendant cette capture
			while waveEnds and waveEnds <= s.time do
				if waveWon then
					local family = BattleDifficulty.campaignBoss(s.wave).family
					local reward = BattleRewards.campaignBoss(s.wave, family, s.milestones, rng)
					earn(reward.coins, "campaign")
					s.fragments += reward.fragments
					s.milestones = math.max(s.milestones, reward.milestone)
					s.best = math.max(s.best, s.wave)
					s.wave += 1
				else
					s.wave = BattleRewards.checkpointWave(s.wave)
				end
				-- Après une défaite, il faut revenir appuyer sur « Commencer »
				local delay = if waveWon then CampaignConfig.PAUSE_BETWEEN_WAVES else 90
				local result = nextWave()
				waveEnds, waveWon = waveEnds + delay + result.duration, result.won
			end
			if waveEnds == nil and s.captures >= 5 and options.battle ~= false then
				local result = nextWave()
				waveEnds, waveWon = s.time + 60 + result.duration, result.won
			end

			if rng() < odds.chance then
				s.captures += 1
				s.streak += 1
				s.perfects = if rng() < odds.perfect then s.perfects + 1 else 0
				local reward =
					EconomyConfig.getCaptureReward(target, s.streak, zone.coinMultiplier * mutationFactor, s.perfects)
				earn(reward, "captures")
				income += (reward - income) * 0.08
				s.xp += MonsterLevelLogic.captureXp(
					target,
					tier.xpMultiplier,
					EconomyConfig.getPerfectBonus(s.perfects)
				)
				local id = `{zone.id}/{target}/{math.floor(rng() * species[zone.id][target])}`
				if not s.owned[id] then
					s.owned[id] = true
					table.insert(s.monsters, { rarity = target, zone = zone.id, level = 1 })
					collected[zone.id] = (collected[zone.id] or 0) + 1
					local total = 0
					for _, count in species[zone.id] do
						total += count
					end
					if collected[zone.id] == total then
						earn(zone.collectionReward, "unique")
					end
				end
			else
				s.streak, s.perfects = 0, 0
			end
			-- Une zone secrète trouvée par monde, 40 min après l'arrivée
			if secretsDone < s.zone and s.time > entered[s.zone].at + 2400 then
				secretsDone = s.zone
				earn(zone.world.secrets[1].reward, "unique")
			end
			-- Missions : les trois du jour et le coffre, au milieu de la séance
			if options.missions ~= false and s.time > (dailyDone + 0.5) * player.day * 3600 then
				dailyDone += 1
				local average = 0
				for _, mission in MissionConfig.MISSIONS do
					average += mission.reward / #MissionConfig.MISSIONS
				end
				earn(
					(average * MissionConfig.DAILY_COUNT + MissionConfig.BONUS_COINS) * zone.coinMultiplier,
					"missions"
				)
				s.fragments += MissionConfig.BONUS_FRAGMENTS
			end
			guideStep()
			shop(income)
			local hour = math.floor(s.time / 3600)
			if events[hour] == nil then
				events[hour] = {
					zone = s.zone,
					best = s.best,
					base = s.base,
					coins = s.coins,
					income = income,
					captures = s.captures,
					grapple = s.grappleLevel,
					fragments = s.fragments,
					xp = s.xp,
				}
			end
		end
		s.lineup = lineup()
		return {
			zones = entered,
			sources = sources,
			sinks = sinks,
			zoneSources = zoneSources,
			hours = events,
			state = s,
		}
	end

	-- Pièces par heure du mode Infini pour une équipe (parties enchaînées)
	local function infiniteIncome(defenders)
		local coins = 0
		local never = function()
			return 1
		end
		local result = BattleSim.infinite(defenders, newRng(678), 3600, nil, function(spec, level, rank)
			local reward = if spec.boss
				then BattleRewards.infiniteBoss(rank, level, spec.family, false, never)
				else BattleRewards.infiniteKill(spec.kind, level, false, never)
			coins += reward.coins
		end)
		return coins / (result.time + 60) * 3600, result
	end

	return {
		RARITIES = RARITIES,
		PLAYERS = PLAYERS,
		ZONES = ZONES,
		species = species,
		mutationFactor = mutationFactor,
		captureOdds = captureOdds,
		play = play,
		infiniteIncome = infiniteIncome,
		newRng = newRng,
	}
end
