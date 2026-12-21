--!nocheck
-- Tests automatiques de la logique pure (gacha, tirage pondéré), lancés par Lune en local et dans la CI :
--   lune run tests/run
-- Les modules du jeu utilisent `require(script.Parent.X)` (Roblox) : ce chargeur reproduit ce `script`
-- en lisant les fichiers de src/shared, sans modifier le code du jeu.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local cache = {}

local function loadModule(path: string)
	if cache[path] then
		return cache[path]
	end
	local folder = path:match("^(.*)/[^/]+$")
	-- Instance simulée : chemin du fichier (`__path`), `.Parent` et enfants à n'importe quelle profondeur
	-- (ex. script.Parent.Parent.Config.BattleConfig)
	local function child(dir: string)
		return setmetatable({ __path = `{dir}.luau` }, {
			__index = function(_, name)
				if name == "Parent" then
					return child(dir:match("^(.*)/[^/]+$"))
				end
				return child(`{dir}/{name}`)
			end,
		})
	end
	local env = setmetatable({
		script = { Parent = child(folder) }, -- `script` = le module ; script.Parent = son dossier
		require = function(target)
			return loadModule(target.__path)
		end,
	}, { __index = _G })
	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = env })
	local result = chunk()
	cache[path] = result
	return result
end

local GachaConfig = loadModule("src/shared/Config/GachaConfig.luau")
local GachaLogic = loadModule("src/shared/Modules/GachaLogic.luau")
local PremiumConfig = loadModule("src/shared/Config/PremiumConfig.luau")
local WeightedRandom = loadModule("src/shared/Modules/WeightedRandom.luau")
local SaveLogic = loadModule("src/shared/Modules/SaveLogic.luau")
local SettingsConfig = loadModule("src/shared/Config/SettingsConfig.luau")
local ReceiptLedger = loadModule("src/shared/Modules/ReceiptLedger.luau")
local BattleConfig = loadModule("src/shared/Config/BattleConfig.luau")
local BattleLogic = loadModule("src/shared/Modules/BattleLogic.luau")

local failures = 0
local passed = 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failures += 1
		print(`  ÉCHEC {name}\n        {err}`)
	end
end

local function near(a: number, b: number, tolerance: number, what: string)
	if math.abs(a - b) > tolerance then
		error(`{what} : attendu {b}, obtenu {a} (tolérance {tolerance})`, 2)
	end
end

-- Générateur déterministe (Park-Miller, produits < 2^47 donc exacts en double) : mêmes résultats à chaque CI
local MODULUS = 2147483647
local function seededRng(seed: number)
	local state = seed % MODULUS
	return {
		NextNumber = function(_self)
			state = (state * 48271) % MODULUS
			return (state - 1) / (MODULUS - 1)
		end,
	}
end

-- Générateur qui renvoie une suite de valeurs imposées
local function fixedRng(values: { number })
	local i = 0
	return {
		NextNumber = function(_self)
			i += 1
			return values[(i - 1) % #values + 1]
		end,
	}
end

print("WeightedRandom")
test("les probabilités font 100 %", function()
	local odds = WeightedRandom.odds({ 1, 2, 7 }, function(w)
		return w
	end)
	near(odds[1] + odds[2] + odds[3], 1, 1e-12, "somme")
	near(odds[3], 0.7, 1e-12, "poids 7/10")
end)
test("les poids nuls ou négatifs ne sortent jamais", function()
	local entries = { { id = "a", w = 0 }, { id = "b", w = -3 }, { id = "c", w = 1 } }
	for _, roll in { 0, 0.5, 0.999999 } do
		local picked = WeightedRandom.pick(entries, function(e)
			return e.w
		end, fixedRng({ roll }))
		assert(picked.id == "c", `tirage {roll} -> {picked.id}`)
	end
end)
test("tirage exact aux bornes des intervalles", function()
	local entries = { { id = "a", w = 1 }, { id = "b", w = 3 } }
	local function pickAt(roll)
		return WeightedRandom.pick(entries, function(e)
			return e.w
		end, fixedRng({ roll })).id
	end
	assert(pickAt(0) == "a" and pickAt(0.2499) == "a", "a = [0 ; 0,25[")
	assert(pickAt(0.25) == "b" and pickAt(0.9999) == "b", "b = [0,25 ; 1[")
end)

-- Bannières testées : gacha gratuit (pièces) et Premium (Étoiles), mêmes règles de probabilités et de pity
type BannerCase = { label: string, banner: any, extraChecks: (banner: any) -> (), cost1: number, cost10: number }
local cases: { BannerCase } = {}
for bannerId, banner in GachaConfig.BANNERS do
	table.insert(cases, {
		label = `Gratuite {bannerId}`,
		banner = banner,
		cost1 = banner.costCoins,
		cost10 = banner.tenCostCoins,
		extraChecks = function(b)
			for _, item in b.items do
				assert(GachaConfig.FRAGMENT_PRICES[item.id], `pas d'échange en fragments pour {item.id}`)
				assert(GachaConfig.DUPLICATE_FRAGMENTS[item.rarity], `pas de fragments de doublon pour {item.rarity}`)
			end
		end,
	})
end
for bannerId, banner in PremiumConfig.BANNERS do
	table.insert(cases, {
		label = `Premium {bannerId}`,
		banner = banner,
		cost1 = banner.costStars,
		cost10 = banner.tenCostStars,
		extraChecks = function(b)
			for _, item in b.items do
				local style = PremiumConfig.STYLES[item.id]
				assert(style, `style inconnu : {item.id}`)
				assert(style.rarity == item.rarity, `rareté incohérente : {item.id}`)
				assert(
					style.directPrice > 0,
					`pas d'achat direct pour {item.id} (alternative non aléatoire obligatoire)`
				)
				-- Politique Roblox : un tirage doit toujours apporter un bénéfice non nul (doublon remboursé)
				assert((PremiumConfig.DUPLICATE_REFUND[item.rarity] or 0) > 0, `doublon sans remboursement : {item.id}`)
			end
		end,
	})
end

print("Premium : produits et styles")
test("produits : clés et ids uniques, Étoiles entières positives", function()
	local keys, ids = {}, {}
	for _, product in PremiumConfig.PRODUCTS do
		assert(not keys[product.key], `clé en double : {product.key}`)
		keys[product.key] = true
		if product.productId ~= 0 then
			assert(not ids[product.productId], `id en double : {product.productId}`)
			ids[product.productId] = true
			assert(PremiumConfig.getProductById(product.productId) == product, `getProductById({product.productId})`)
		end
		assert(product.stars > 0 and product.stars % 1 == 0, `Étoiles invalides : {product.key}`)
	end
	assert(PremiumConfig.getProductById(0) == nil, "l'id 0 (produit non créé) ne doit jamais être accordé")
end)
test("chaque style est listé une fois et achetable directement", function()
	local listed = {}
	for _, id in PremiumConfig.STYLE_ORDER do
		assert(PremiumConfig.STYLES[id], `STYLE_ORDER : style inconnu {id}`)
		assert(not listed[id], `STYLE_ORDER : doublon {id}`)
		listed[id] = true
	end
	for id, style in PremiumConfig.STYLES do
		assert(listed[id], `style absent de STYLE_ORDER : {id}`)
		assert(style.directPrice > 0 and style.directPrice % 1 == 0, `prix direct invalide : {id}`)
	end
end)

for _, case in cases do
	local banner = case.banner
	print(`Bannière {case.label}`)
	local function weightOf(item)
		return item.weight
	end

	test("probabilités affichées = poids / somme des poids", function()
		local total = 0
		for _, item in banner.items do
			assert(item.weight > 0, `poids non positif : {item.id}`)
			total += item.weight
		end
		local odds = GachaLogic.odds(banner, 0)
		local sum = 0
		for _, item in banner.items do
			near(odds[item.id], item.weight / total, 1e-12, item.id)
			sum += odds[item.id]
		end
		near(sum, 1, 1e-9, "somme")
	end)

	test("identifiants uniques et règles propres à la bannière", function()
		local seen = {}
		for _, item in banner.items do
			assert(not seen[item.id], `doublon dans la bannière : {item.id}`)
			seen[item.id] = true
		end
		case.extraChecks(banner)
	end)

	test("probabilités réelles (200 000 tirages sans pity) = probabilités affichées", function()
		local rng = seededRng(12345)
		local counts = {}
		local draws = 200000
		for _ = 1, draws do
			local item = WeightedRandom.pick(banner.items, weightOf, rng)
			counts[item.id] = (counts[item.id] or 0) + 1
		end
		local odds = GachaLogic.odds(banner, 0)
		for _, item in banner.items do
			local p = odds[item.id]
			-- tolérance de 5 écarts-types (binomiale) + petit plancher
			local tolerance = 5 * math.sqrt(p * (1 - p) / draws) + 1e-4
			near((counts[item.id] or 0) / draws, p, tolerance, item.id)
		end
	end)

	test("le pity garantit une rareté protégée au tirage n° threshold", function()
		-- rng qui tire toujours le tout premier objet (le plus commun) : sans pity, jamais de rareté protégée
		local rng = fixedRng({ 0 })
		local pity = 0
		for drawIndex = 1, banner.pity.threshold do
			local item
			item, pity = GachaLogic.draw(banner, pity, rng)
			local protected = banner.pity.rarities[item.rarity] == true
			if drawIndex < banner.pity.threshold then
				assert(not protected, `rareté protégée trop tôt (tirage {drawIndex})`)
			else
				assert(protected, `pas de garantie au tirage {drawIndex} : {item.id}`)
				assert(pity == 0, "le compteur doit revenir à 0")
			end
		end
	end)

	test("probabilités affichées pendant le pity = tirage pondéré parmi les raretés protégées", function()
		local pityCount = banner.pity.threshold - 1
		assert(GachaLogic.isPityDraw(banner, pityCount), "pity attendu")
		local odds = GachaLogic.odds(banner, pityCount)
		local total, sum = 0, 0
		for _, item in banner.items do
			if banner.pity.rarities[item.rarity] then
				total += item.weight
			end
		end
		assert(total > 0, "aucun objet protégé dans la bannière")
		for _, item in banner.items do
			local expected = if banner.pity.rarities[item.rarity] then item.weight / total else 0
			near(odds[item.id], expected, 1e-12, item.id)
			sum += odds[item.id]
		end
		near(sum, 1, 1e-9, "somme")
		-- et le tirage réel pendant le pity suit ces probabilités
		local rng = seededRng(777)
		local counts, draws = {}, 50000
		for _ = 1, draws do
			local item = GachaLogic.draw(banner, pityCount, rng)
			counts[item.id] = (counts[item.id] or 0) + 1
		end
		for _, item in banner.items do
			local p = odds[item.id]
			local tolerance = 5 * math.sqrt(p * (1 - p) / draws) + 1e-4
			near((counts[item.id] or 0) / draws, p, tolerance, `pity {item.id}`)
		end
	end)

	test("obtenir une rareté protégée remet le compteur à zéro, sinon il augmente", function()
		for _, item in banner.items do
			local nextPity = GachaLogic.nextPity(banner, 10, item)
			local expected = if banner.pity.rarities[item.rarity] then 0 else 11
			assert(nextPity == expected, `{item.id} : {nextPity} au lieu de {expected}`)
		end
	end)

	test("le dixième tirage coûte au plus 10 tirages simples", function()
		assert(case.cost1 > 0 and case.cost10 > 0, "prix manquant")
		assert(case.cost10 <= case.cost1 * 10, "×10 plus cher que 10 × ×1")
	end)
end

print("Sauvegarde (SaveLogic)")
test("ancien format (PlayerData brut) converti sans perte", function()
	local record = SaveLogic.toRecord({ version = 1, coins = 42 })
	assert(record.schema == SaveLogic.SCHEMA, "format")
	assert(record.data and record.data.coins == 42, "données perdues")
	assert(record.session == nil, "pas de verrou dans l'ancien format")
end)
test("clé vide ou valeur invalide = profil neuf", function()
	for _, raw in { nil, 5, "texte", true } do
		local record = SaveLogic.toRecord(raw)
		assert(record.data == nil and record.session == nil, `valeur {tostring(raw)}`)
	end
end)
test("format actuel relu à l'identique, verrou mal formé ignoré", function()
	local session = { id = "A", placeId = 1, lockedAt = 100 }
	local record = SaveLogic.toRecord({ schema = 2, data = { coins = 3 }, session = session })
	assert(record.data.coins == 3 and record.session == session, "relecture")
	local broken = SaveLogic.toRecord({ schema = 2, data = { coins = 3 }, session = { id = 7 } })
	assert(broken.session == nil, "verrou invalide accepté")
end)
test("verrou : libre ou à soi = OK ; tenu par un autre = refusé ; abandonné = repris", function()
	local other = { id = "B", placeId = 1, lockedAt = 1000 }
	assert(SaveLogic.canClaim(nil, "A", 1000, 600), "profil libre")
	assert(SaveLogic.canClaim({ id = "A", placeId = 1, lockedAt = 0 }, "A", 1000, 600), "déjà à soi")
	assert(not SaveLogic.canClaim(other, "A", 1599, 600), "verrou actif d'un autre serveur")
	assert(SaveLogic.canClaim(other, "A", 1600, 600), "verrou abandonné non repris")
end)
test("écriture autorisée seulement au détenteur du verrou", function()
	assert(SaveLogic.ownsSession({ id = "A", placeId = 1, lockedAt = 0 }, "A"), "détenteur")
	assert(not SaveLogic.ownsSession({ id = "B", placeId = 1, lockedAt = 0 }, "A"), "autre serveur")
	assert(not SaveLogic.ownsSession(nil, "A"), "verrou libéré : plus le droit d'écrire")
end)
test("migrations appliquées dans l'ordre jusqu'à la version cible", function()
	local order = {}
	local migrations = {
		[1] = function(data)
			table.insert(order, 1)
			data.gems = data.coins * 2
		end,
		[2] = function(data)
			table.insert(order, 2)
			data.coins = nil
		end,
	}
	local data = { version = 1, coins = 5 }
	assert(SaveLogic.migrate(data, migrations, 3) == "ok", "résultat")
	assert(data.version == 3 and data.gems == 10 and data.coins == nil, "contenu migré")
	assert(order[1] == 1 and order[2] == 2 and #order == 2, "ordre")
	local missing = { version = 1 }
	assert(SaveLogic.migrate(missing, {}, 2) == "invalid", "migration manquante détectée")
end)
test("donnée plus récente que le serveur : jamais touchée", function()
	local data = { version = 5, coins = 1 }
	assert(SaveLogic.migrate(data, {}, 3) == "newer", "résultat")
	assert(data.version == 5 and data.coins == 1, "donnée modifiée")
	assert(SaveLogic.migrate({ version = "2" }, {}, 3) == "invalid", "version texte")
	assert(SaveLogic.migrate({}, {}, 1) == "ok", "sans version = version 1")
end)
test("complétion : champs ajoutés, valeurs gardées, types corrompus réparés", function()
	local template = { coins = 0, styles = {}, grapples = { Starter = { level = 1 } }, flag = false }
	local data = { coins = 12, grapples = { Vine = { level = 3 } }, flag = "oui" }
	SaveLogic.reconcile(data, template)
	assert(data.coins == 12, "valeur écrasée")
	assert(type(data.styles) == "table" and data.styles ~= template.styles, "table partagée avec le modèle")
	assert(data.grapples.Vine.level == 3 and data.grapples.Starter.level == 1, "fusion des grappins")
	assert(data.flag == false, "type corrompu non réparé")
end)

print("Réglages (SettingsConfig)")
test("valeurs par défaut valides", function()
	for key, value in SettingsConfig.DEFAULTS do
		assert(SettingsConfig.validate(key, value), `défaut invalide : {key}`)
	end
end)
test("le serveur refuse clés inconnues, types et bornes invalides", function()
	local nan = 0 / 0
	local rejected = {
		{ "coins", 1 },
		{ "musicVolume", 1.5 },
		{ "musicVolume", -0.1 },
		{ "musicVolume", nan },
		{ "sfxVolume", "1" },
		{ "effects", "ultra" },
		{ "showNames", 1 },
		{ nil, true },
	}
	for _, case in rejected do
		assert(
			not SettingsConfig.validate(case[1], case[2]),
			`accepté à tort : {tostring(case[1])} = {tostring(case[2])}`
		)
	end
	assert(
		SettingsConfig.validate("effects", "low") and SettingsConfig.validate("sfxVolume", 0),
		"valeurs valides refusées"
	)
end)
test("volumes arrondis au pas de 10 % et bornés", function()
	assert(SettingsConfig.roundVolume(0.30000000004) == 0.3, "arrondi")
	assert(SettingsConfig.roundVolume(1.2) == 1 and SettingsConfig.roundVolume(-1) == 0, "bornes")
end)

print("Reçus Robux (ReceiptLedger)")
-- Reproduit l'ordre de PurchaseService : vérification, octroi en mémoire, sauvegarde (qui peut échouer), fin.
local function simulateGrant(ledger, profile, userId, key, saveSucceeds, duringSave)
	local decision = ReceiptLedger.check(ledger, profile.processed, userId, key)
	if decision ~= "new" then
		return if decision == "granted" then "PurchaseGranted" else "NotProcessedYet"
	end
	profile.stars += 100
	profile.processed[key] = true
	local nested = if duringSave then duringSave() else nil -- Roblox représente le reçu pendant la sauvegarde
	ReceiptLedger.finish(ledger, key)
	if not saveSucceeds then
		profile.stars -= 100
		profile.processed[key] = nil
		return "NotProcessedYet", nested
	end
	return "PurchaseGranted", nested
end
test("reçu représenté pendant une sauvegarde qui échoue : jamais « accordé »", function()
	local ledger = ReceiptLedger.new()
	local profile = { stars = 0, processed = {} }
	local first, second = simulateGrant(ledger, profile, 1, "R1", false, function()
		local answer = simulateGrant(ledger, profile, 1, "R1", true)
		return answer
	end)
	assert(first == "NotProcessedYet" and second == "NotProcessedYet", `réponses : {first}, {second}`)
	assert(profile.stars == 0 and profile.processed.R1 == nil, "annulation incomplète")
	-- Roblox représente le reçu plus tard : accordé une seule fois
	assert(simulateGrant(ledger, profile, 1, "R1", true) == "PurchaseGranted", "nouvel essai")
	assert(simulateGrant(ledger, profile, 1, "R1", true) == "PurchaseGranted", "reçu déjà accordé")
	assert(profile.stars == 100, `Étoiles : {profile.stars}`)
end)
test("reçu accordé une seule fois, plus aucun achat en cours ensuite", function()
	local ledger = ReceiptLedger.new()
	local profile = { stars = 0, processed = {} }
	local pendingDuringSave = false
	local answer = simulateGrant(ledger, profile, 7, "R2", true, function()
		pendingDuringSave = ReceiptLedger.hasPending(ledger, 7) and not ReceiptLedger.hasPending(ledger, 8)
		return nil
	end)
	assert(answer == "PurchaseGranted" and profile.stars == 100, "octroi")
	assert(pendingDuringSave, "achat en cours non signalé pendant la sauvegarde")
	assert(not ReceiptLedger.hasPending(ledger, 7), "achat encore marqué en cours")
	assert(simulateGrant(ledger, profile, 7, "R2", true) == "PurchaseGranted" and profile.stars == 100, "doublon")
end)

print("Champ de bataille (BattleLogic)")
test("vagues : plus nombreuses, plus solides, plafonnées", function()
	for wave = 1, 60 do
		local count = BattleLogic.waveCount(wave)
		assert(count >= 1 and count <= BattleConfig.COUNT_MAX, `nombre d'ennemis vague {wave} : {count}`)
		assert(count >= BattleLogic.waveCount(math.max(1, wave - 1)), `moins d'ennemis à la vague {wave}`)
		assert(BattleLogic.enemyHp(wave, false) > BattleLogic.enemyHp(math.max(1, wave - 1), false) or wave == 1, "PV")
		local speed = BattleLogic.enemySpeed(wave, false)
		assert(speed > 0 and speed <= BattleConfig.SPEED_MAX, `vitesse vague {wave} : {speed}`)
	end
end)
test("un seul gros ennemi, en dernier, aux vagues multiples de BOSS_EVERY", function()
	for wave = 1, 20 do
		local enemies = BattleLogic.buildWave(wave)
		assert(#enemies == BattleLogic.waveCount(wave), `taille de la vague {wave}`)
		local bosses = 0
		for i, enemy in enemies do
			if enemy.boss then
				bosses += 1
				assert(i == #enemies, "le gros ennemi doit être le dernier")
				assert(
					enemy.hp == BattleLogic.enemyHp(wave, true) and enemy.damage == BattleConfig.BOSS_DAMAGE,
					"stats"
				)
			end
		end
		local expected = if wave % BattleConfig.BOSS_EVERY == 0 then 1 else 0
		assert(bosses == expected, `vague {wave} : {bosses} gros ennemi(s)`)
	end
end)
test("récompenses entières, positives, croissantes et plafonnées", function()
	local previous = 0
	for wave = 1, 500 do
		local reward = BattleLogic.waveReward(wave)
		assert(reward % 1 == 0 and reward > 0 and reward <= BattleConfig.REWARD_MAX, `récompense vague {wave}`)
		assert(reward >= previous, "récompense en baisse")
		previous = reward
	end
end)
test("chaque rareté de monstre a des stats valides, croissantes", function()
	local order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
	local previous = nil
	for _, rarity in order do
		local stats = BattleConfig.DEFENDERS[rarity]
		assert(stats and stats.damage > 0 and stats.range > 0 and stats.cooldown > 0, `stats {rarity}`)
		if previous then
			assert(stats.damage / stats.cooldown > previous.damage / previous.cooldown, `{rarity} moins fort`)
		end
		previous = stats
	end
	assert(BattleLogic.defenderStats("Inconnu") == BattleConfig.DEFENDERS.Common, "rareté inconnue")
end)
test("ciblage : ennemi vivant à portée le plus avancé", function()
	local enemies = {
		{ x = 0, z = 10, progress = 50, alive = true },
		{ x = 0, z = 5, progress = 80, alive = false }, -- mort
		{ x = 0, z = 30, progress = 99, alive = true }, -- hors de portée
		{ x = 3, z = 4, progress = 60, alive = true }, -- à portée, le plus avancé
	}
	assert(BattleLogic.pickTarget(0, 0, 20, enemies) == 4, "mauvaise cible")
	assert(BattleLogic.pickTarget(0, 0, 2, enemies) == nil, "cible hors de portée")
	assert(BattleLogic.pickTarget(0, 0, 5, enemies) == 4, "portée exacte (distance 5) refusée")
end)
test("pose : emplacement valide, espèce capturée, une seule fois par voie", function()
	local owned = { Falotin = true, RuneOwl = true }
	local slots = { [1] = "Falotin", [2] = "", [3] = "", [4] = "", [5] = "", [6] = "" }
	assert(BattleLogic.canPlace(slots, owned, 2, "RuneOwl") == "ok", "pose valide refusée")
	assert(BattleLogic.canPlace(slots, owned, 1, "Falotin") == "ok", "reposer au même endroit")
	assert(BattleLogic.canPlace(slots, owned, 2, "Falotin") == "alreadyPlaced", "doublon accepté")
	assert(BattleLogic.canPlace(slots, owned, 2, "Grimopaille") == "notOwned", "espèce non capturée acceptée")
	for _, bad in { 0, 7, 1.5, -1, 0 / 0 } do
		assert(BattleLogic.canPlace(slots, owned, bad, "RuneOwl") == "badSlot", `emplacement {bad} accepté`)
	end
end)

print(`\n{passed} réussis, {failures} échoués`)
if failures > 0 then
	process.exit(1)
end
