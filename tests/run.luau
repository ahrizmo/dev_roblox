--!nocheck
-- Tests automatiques de la logique pure (gacha, tirage pondéré), lancés par Lune en local et dans la CI :
--   lune run tests/run
-- `lune run tests/run 2/4` ne lance que la 2e part sur 4 : quatre parts en parallèle = la suite entière, plus vite.
-- Les modules du jeu utilisent `require(script.Parent.X)` (Roblox) : ce chargeur reproduit ce `script`
-- en lisant les fichiers de src/shared, sans modifier le code du jeu.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local cache = {}
local anything
anything = setmetatable({}, {
	__index = function()
		return anything
	end,
	__call = function()
		return anything
	end,
})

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
		-- Types de l'API Roblox : seulement pour charger les configs qui en contiennent (positions, couleurs, touches)
		Vector2 = anything,
		Vector3 = anything,
		Color3 = anything,
		Enum = anything,
	}, { __index = _G })
	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = env })
	local result = chunk()
	cache[path] = result
	return result
end

local CaptureSceneConfig = loadModule("src/shared/Config/CaptureSceneConfig.luau")
local CaptureSceneLogic = loadModule("src/shared/Modules/CaptureSceneLogic.luau")
local GachaConfig = loadModule("src/shared/Config/GachaConfig.luau")
local PetConfig = loadModule("src/shared/Config/PetConfig.luau")
local PetLogic = loadModule("src/shared/Modules/PetLogic.luau")
local PetMotion = loadModule("src/shared/Modules/PetMotion.luau")
local MountConfig = loadModule("src/shared/Config/MountConfig.luau")
local MountLogic = loadModule("src/shared/Modules/MountLogic.luau")
local SummonCatalog = loadModule("src/shared/Modules/SummonCatalog.luau")
local GachaLogic = loadModule("src/shared/Modules/GachaLogic.luau")
local PremiumConfig = loadModule("src/shared/Config/PremiumConfig.luau")
local ShopLogic = loadModule("src/shared/Modules/ShopLogic.luau")
local WeightedRandom = loadModule("src/shared/Modules/WeightedRandom.luau")
local MutationConfig = loadModule("src/shared/Config/MutationConfig.luau")
local MutationLogic = loadModule("src/shared/Modules/MutationLogic.luau")
local SaveLogic = loadModule("src/shared/Modules/SaveLogic.luau")
local SettingsConfig = loadModule("src/shared/Config/SettingsConfig.luau")
local QualityConfig = loadModule("src/shared/Config/QualityConfig.luau")
local ReceiptLedger = loadModule("src/shared/Modules/ReceiptLedger.luau")
local BattleConfig = loadModule("src/shared/Config/BattleConfig.luau")
local BattleLogic = loadModule("src/shared/Modules/BattleLogic.luau")
local PaidMonsterConfig = loadModule("src/shared/Config/PaidMonsterConfig.luau")
local PaidMonster = loadModule("src/shared/Modules/PaidMonster.luau")
local PAID_ID = PaidMonsterConfig.MONSTERS[1].id
local ExclusiveMonsterConfig = loadModule("src/shared/Config/ExclusiveMonsterConfig.luau")
local BattleDifficulty = loadModule("src/shared/Modules/BattleDifficulty.luau")
local BattleRewards = loadModule("src/shared/Modules/BattleRewards.luau")
local EscapeConfig = loadModule("src/shared/Config/EscapeConfig.luau")
local AttackConfig = loadModule("src/shared/Config/AttackConfig.luau")
local AttackMotion = loadModule("src/shared/Modules/AttackMotion.luau")
local AttackCombo = loadModule("src/shared/Modules/AttackCombo.luau")
local AttackShots = loadModule("src/shared/Modules/AttackShots.luau")
local EscapeLogic = loadModule("src/shared/Modules/EscapeLogic.luau")
local EnemyAbilities = loadModule("src/shared/Modules/EnemyAbilities.luau")
local FeatureConfig = loadModule("src/shared/Config/FeatureConfig.luau")
local MissionConfig = loadModule("src/shared/Config/MissionConfig.luau")
local MissionLogic = loadModule("src/shared/Modules/MissionLogic.luau")
local AchievementConfig = loadModule("src/shared/Config/AchievementConfig.luau")
local AchievementLogic = loadModule("src/shared/Modules/AchievementLogic.luau")
local GuideConfig = loadModule("src/shared/Config/GuideConfig.luau")
local GuideLogic = loadModule("src/shared/Modules/GuideLogic.luau")
local BaseConfig = loadModule("src/shared/Config/BaseConfig.luau")
local BaseLogic = loadModule("src/shared/Modules/BaseLogic.luau")
local ParkourLogic = loadModule("src/shared/Modules/ParkourLogic.luau")
local TailMotion = loadModule("src/shared/Modules/TailMotion.luau")
local MonsterGait = loadModule("src/shared/Modules/MonsterGait.luau")
local SteerLogic = loadModule("src/shared/Modules/SteerLogic.luau")
local SpawnShape = loadModule("src/shared/Modules/SpawnShape.luau")
local ZoneConfig = loadModule("src/shared/Config/ZoneConfig.luau")

local failures = 0
local passed = 0

local shardText, shardsText = (process.args[1] or "1/1"):match("^(%d+)/(%d+)$")
local shard, shards = tonumber(shardText), tonumber(shardsText)
assert(shard and shards and shard >= 1 and shard <= shards, "part attendue : i/n, avec 1 <= i <= n")
local testIndex = 0

local function test(name: string, fn: () -> ())
	testIndex += 1
	if (testIndex - 1) % shards ~= shard - 1 then
		return
	end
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
		cost1 = banner.costStars or 1,
		cost10 = banner.tenCostStars or 10,
		extraChecks = function(b)
			for _, item in b.items do
				local entry = SummonCatalog.get(item.id)
				assert(entry and entry.kind == b.kind, `objet inconnu : {item.id}`)
				assert(entry.rarity == item.rarity, `familier inconnu ou rareté incohérente : {item.id}`)
			end
		end,
	})
end
print("Skins de grappin")
do
	local SkinConfig = loadModule("src/shared/Config/SkinConfig.luau")
	local SkinMotion = loadModule("src/shared/Modules/SkinMotion.luau")
	local RarityConfig = loadModule("src/shared/Config/RarityConfig.luau")
	-- Groupes et nombre de pièces du fichier généré (il contient des types Roblox : lu comme du texte)
	local meshGroups, current = {}, nil
	for line in fs.readFile("src/server/World/SkinMeshData.luau"):gmatch("[^\r\n]+") do
		local id = line:match("^\t(%w+) = {$") or line:match('^\t%["(%w+)"%] = {$')
		if id then
			current = {}
			meshGroups[id] = current
		end
		local group = line:match('group = "(%w+)"')
		if group and current then
			current[group] = true
		end
	end
	test("skins : prix entiers, ordre complet, du moins cher au plus cher, textes courts", function()
		local count, last = 0, 0
		for _, id in SkinConfig.ORDER do
			local skin = SkinConfig.SKINS[id]
			assert(skin and skin.id == id, id)
			assert(skin.price >= last and skin.price > 0 and skin.price % 1 == 0, `prix : {id}`)
			assert(RarityConfig.get(skin.rarity) ~= RarityConfig.get("?") or skin.rarity == "Common", `rareté : {id}`)
			assert(#skin.rope == 3 and #skin.projectile == 3 and utf8.len(skin.description) <= 40, id)
			last, count = skin.price, count + 1
		end
		for id in SkinConfig.SKINS do
			count -= 1
			assert(table.find(SkinConfig.ORDER, id), `absent de ORDER : {id}`)
		end
		assert(count == 0, "doublon dans ORDER")
	end)
	test("skins : chaque partie du modèle est animable, et inversement", function()
		for id in SkinConfig.SKINS do
			assert(meshGroups[id], `modèle absent : {id}`)
			local known = {}
			for _, group in SkinMotion.GROUPS[id] do
				assert(group.parent == nil or known[group.parent], `{id} : {group.name} avant son parent`)
				assert(meshGroups[id][group.name], `{id} : partie sans maillage {group.name}`)
				known[group.name] = true
			end
			for group in meshGroups[id] do
				assert(known[group], `{id} : maillage sans mouvement {group}`)
			end
			assert(known[SkinMotion.HEAD], `{id} : sans tête`)
		end
	end)
	test("skins : mouvements finis, bornés, sans saut d'une image à l'autre", function()
		-- Rotations continues (moulinet, orbite…) et éclairs qui sautent exprès : non bornés
		local free = { Reel = true, Gear = true, Crank = true, Orbit = true, Drops = true, Arc1 = true, Arc2 = true }
		for id in SkinConfig.SKINS do
			for _, group in SkinMotion.GROUPS[id] do
				for _, mode in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 0.5, 0.5 } } do
					local previous = nil
					for frame = 0, 240 do
						local t = 1000 + frame / 60
						local kick = math.max(0, 1 - frame / 60 / SkinMotion.KICK_TIME)
						local p = SkinMotion.pose(id, group.name, {
							t = t,
							open = mode[1],
							pull = mode[2],
							kick = kick,
							spin = 0,
						})
						if p == nil then
							continue
						end
						for key, value in p do
							assert(value == value and math.abs(value) < 1e5, `{id}.{group.name}.{key}`)
							if free[group.name] or (id == "CosmicYoyo" and group.name == "Head") then
								continue
							end
							assert(math.abs(value) < 2.6, `{id}.{group.name}.{key} = {value}`)
							assert(
								previous == nil or math.abs(value - previous[key]) < 0.3,
								`saut : {id}.{group.name}.{key}`
							)
						end
						previous = p
					end
				end
			end
		end
	end)
	test("skins : geste du bras fini, revenu à zéro à la fin", function()
		for id, skin in SkinConfig.SKINS do
			assert(SkinMotion.arm(skin.gesture, 0), id)
			assert(SkinMotion.arm(skin.gesture, SkinMotion.ARM_TIME) == nil and SkinMotion.arm(skin.gesture, -1) == nil)
			local last = SkinMotion.arm(skin.gesture, SkinMotion.ARM_TIME * 0.999)
			for key, value in last do
				assert(math.abs(value) < 0.02, `{id} : {key} = {value}`)
			end
		end
	end)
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
test("packs : bonus calculés sur les vrais prix, rien d'annoncé s'il en manque un", function()
	assert(next(PremiumConfig.getPackBonuses({})) == nil, "bonus annoncé sans prix")
end)
test("coffre étoilé : jamais de doublon, chances affichées = réelles, pour chaque collection possible", function()
	for bannerId, banner in PremiumConfig.BANNERS do
		local seen = {}
		for _, item in banner.items do
			local style = PremiumConfig.STYLES[item.id]
			assert(style and style.rarity == item.rarity and item.weight > 0 and not seen[item.id], item.id)
			seen[item.id] = true
		end
		local count = #banner.items
		for mask = 0, 2 ^ count - 1 do
			local owned, total = {}, 0
			for index, item in banner.items do
				if bit32.btest(mask, 2 ^ (index - 1)) then
					owned[item.id] = true
				else
					total += item.weight
				end
			end
			local chest = ShopLogic.chest(banner, owned)
			if total == 0 then
				assert(chest == nil, "collection complète : plus rien à vendre")
				continue
			end
			local sum, highest = 0, 0
			for _, item in banner.items do
				assert((chest.odds[item.id] ~= nil) == not owned[item.id], `{bannerId} {item.id}`)
				if not owned[item.id] then
					near(chest.odds[item.id], item.weight / total, 1e-12, item.id)
					sum += chest.odds[item.id]
					highest = math.max(highest, PremiumConfig.STYLES[item.id].directPrice)
				end
			end
			near(sum, 1, 1e-9, "somme")
			assert(chest.price > 0 and chest.price % 10 == 0 and chest.price < highest, `prix {chest.price}`)
			-- fréquences réelles
			local rng, counts, draws = seededRng(4242 + mask), {}, 4000
			for _ = 1, draws do
				local id = ShopLogic.openChest(chest, rng).id
				assert(not owned[id], `doublon : {id}`)
				counts[id] = (counts[id] or 0) + 1
			end
			for id, p in chest.odds do
				near((counts[id] or 0) / draws, p, 5 * math.sqrt(p * (1 - p) / draws) + 1e-3, id)
			end
		end
	end
end)
test("coffre étoilé : la dernière corde coûte moins cher que son achat direct", function()
	local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
	for _, last in banner.items do
		local owned = {}
		for _, item in banner.items do
			owned[item.id] = item ~= last or nil
		end
		local chest = ShopLogic.chest(banner, owned)
		assert(chest.odds[last.id] == 1 and chest.price < PremiumConfig.STYLES[last.id].directPrice, last.id)
	end
end)
test("cordes en vente : prix fixe, celui de la config", function()
	for id, style in PremiumConfig.STYLES do
		if not PremiumConfig.isEarned(style) then
			assert(style.directPrice > 0 and ShopLogic.priceOf(id) == style.directPrice, id)
		end
	end
	assert(ShopLogic.priceOf("Inconnu") == nil, "style inconnu avec un prix")
	assert(ShopLogic.remainingText(4 * 86400 + 19 * 3600 + 5) == "4d 19h", "texte en jours")
	assert(ShopLogic.remainingText(308) == "5m 08s", "texte en minutes")
	assert(ShopLogic.remainingText(-5) == "0m 00s", "temps négatif")
end)
test("étiquette du bouton Boutique : seulement une offre utile au joueur", function()
	local now = PaidMonsterConfig.OFFER_START + 5
	local offer = PaidMonster.offer(now)
	assert(ShopLogic.bestDiscount({}, now) == PaidMonsterConfig.OFFER_DISCOUNT, "offre en cours")
	assert(ShopLogic.bestDiscount({ [offer.nextId] = true }, now) == 20, "un autre monstre possédé ne la cache pas")
	assert(ShopLogic.bestDiscount({ [offer.id] = true }, now) == 0, "monstre possédé")
end)
test("effets des cordes : complets, bornés, blocs jamais hors de la corde", function()
	local RopeMotion = loadModule("src/shared/Modules/RopeMotion.luau")
	local used = {}
	for id, style in PremiumConfig.STYLES do
		local fx = style.fx
		assert(RopeMotion.MOVERS[fx.motion] and not used[fx.motion], `{id} : mouvement inconnu ou partagé`)
		used[fx.motion] = true
		assert(#fx.palette >= 2 and style.effect ~= "", `{id} : palette ou nom d'effet`)
		for _, length in { 0, 0.6, 5, 11, 40, 110 } do
			for step = 0, 60 do
				for index = 1, fx.blocks do
					local values = { RopeMotion.place(fx.motion, index, fx.blocks, step * 0.137, length) }
					assert(#values == 8, id)
					for _, value in values do
						assert(value == value and math.abs(value) < 1e4, `{id} : valeur invalide`)
					end
					assert(values[1] >= 0 and values[1] <= 1, `{id} : hors de la corde`)
					assert(math.abs(values[2]) < 1.5 and math.abs(values[3]) < 1.5, `{id} : trop loin de la corde`)
					for axis = 4, 6 do
						assert(values[axis] >= 0 and values[axis] <= 1, `{id} : taille {values[axis]}`)
					end
				end
			end
		end
	end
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
		assert(style.directPrice % 1 == 0, `prix direct invalide : {id}`)
		if PremiumConfig.isEarned(style) then
			-- Corde à gagner : jamais vendue, ni tirée
			assert(style.directPrice == 0 and ShopLogic.priceOf(id) == nil, `{id} : en vente`)
			for _, banner in PremiumConfig.BANNERS do
				for _, item in banner.items do
					assert(item.id ~= id, `{id} : dans le coffre`)
				end
			end
			assert((style.earnedZone == nil) ~= (style.earnedLevel == nil), `{id} : une seule condition`)
			if style.earnedZone then
				local zone = loadModule("src/shared/Config/ZoneConfig.luau").get(style.earnedZone)
				assert(
					zone and PremiumConfig.styleForZone(style.earnedZone) == style,
					`{id} : zone inconnue ou partagée`
				)
			end
		else
			assert(style.directPrice > 0, `{id} : gratuit`)
		end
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
		{ "touchSize", "huge" },
		{ "touchSize", 1.2 },
		{ "leftHanded", "true" },
		{ "vibration", 1 },
		{ "showNames", 1 },
		{ "cameraShake", "oui" },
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
test("tailles des boutons tactiles : toutes acceptées, de la plus petite à la plus grande", function()
	local previous = 0
	for _, size in SettingsConfig.TOUCH_SIZES do
		assert(SettingsConfig.validate("touchSize", size), `taille refusée : {size}`)
		assert(SettingsConfig.TOUCH_SCALES[size] > previous, `ordre des tailles : {size}`)
		previous = SettingsConfig.TOUCH_SCALES[size]
	end
	assert(SettingsConfig.TOUCH_SCALES[SettingsConfig.DEFAULTS.touchSize] == 1, "taille par défaut")
end)
test("volumes arrondis au pas de 10 % et bornés", function()
	assert(SettingsConfig.roundVolume(0.30000000004) == 0.3, "arrondi")
	assert(SettingsConfig.roundVolume(1.2) == 1 and SettingsConfig.roundVolume(-1) == 0, "bornes")
end)

print("Qualité visuelle (QualityConfig)")
test("niveau selon le réglage, l'écran et la lenteur", function()
	for _, effects in SettingsConfig.EFFECTS do
		assert(SettingsConfig.validate("effects", effects), `réglage refusé par le serveur : {effects}`)
		assert(QualityConfig.LEVELS[QualityConfig.resolve(effects, true, false)], `niveau inconnu : {effects}`)
	end
	assert(QualityConfig.resolve("auto", false, true) == "full", "PC en Auto")
	assert(QualityConfig.resolve("auto", true, false) == "low", "téléphone en Auto")
	assert(QualityConfig.resolve("auto", true, true) == "minimal", "téléphone lent en Auto")
	assert(QualityConfig.resolve("full", true, true) == "full", "choix du joueur remplacé")
	assert(QualityConfig.resolve("minimal", false, false) == "minimal", "Performance choisi sur PC")
end)
test("Performance automatique : lenteur durable seulement", function()
	-- Vrai si l'appareil est jugé trop lent en `seconds` secondes à `fps` images par seconde
	local function run(watch: any, fps: number, seconds: number): boolean
		for _ = 1, math.ceil(fps * seconds) do
			if QualityConfig.observe(watch, 1 / fps) then
				return true
			end
		end
		return false
	end
	assert(run(QualityConfig.newWatch(), 20, 20), "20 images/s non détecté")
	assert(not run(QualityConfig.newWatch(), 60, 120), "60 images/s détecté à tort")
	local watch = QualityConfig.newWatch()
	for _ = 1, 5 do
		assert(not run(watch, 20, 8) and not run(watch, 60, 12), "ralentissement bref détecté à tort")
	end
	watch = QualityConfig.newWatch()
	for _ = 1, 5 do
		assert(not run(watch, 20, 11), "détecté trop tôt")
		assert(not QualityConfig.observe(watch, 30), "retour d'arrière-plan compté comme lenteur")
	end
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

print("Champ de bataille (BattleLogic, BattleDifficulty, BattleRewards)")
local function rngFn(seed: number): () -> number
	local generator = seededRng(seed)
	return function()
		return generator:NextNumber()
	end
end
test("stats de base : croissantes, entières, plafonnées, au-delà de la vague 100", function()
	local previous = BattleDifficulty.baseStats(1)
	assert(previous.hp == BattleConfig.ENEMY_HP and previous.armor == 0, "vague 1")
	for wave = 2, 1000 do
		local stats = BattleDifficulty.baseStats(wave)
		assert(stats.hp % 1 == 0 and stats.hp >= previous.hp and stats.hp <= BattleConfig.HP_MAX, `PV vague {wave}`)
		assert(stats.speed >= previous.speed and stats.speed <= BattleConfig.SPEED_MAX, `vitesse vague {wave}`)
		assert(stats.damage >= previous.damage and stats.damage <= BattleConfig.DAMAGE_MAX, `dégâts vague {wave}`)
		assert(stats.armor >= previous.armor and stats.armor <= BattleConfig.ARMOR_BASE_MAX, `résistance {wave}`)
		previous = stats
	end
	assert(BattleDifficulty.baseStats(100).hp > BattleDifficulty.baseStats(10).hp * 5, "vague 100 trop facile")
end)
test("types d'ennemis : stats valides, résistance plafonnée", function()
	for kind in BattleConfig.ENEMY_KINDS do
		for _, wave in { 1, 50, 500 } do
			local spec = BattleDifficulty.enemy(kind, wave)
			assert(spec.kind == kind and spec.hp >= 1 and spec.speed > 0 and spec.damage >= 0, `{kind} vague {wave}`)
			assert(spec.armor >= 0 and spec.armor <= BattleConfig.ARMOR_MAX, `résistance {kind}`)
			assert(not spec.boss and spec.family == "", `{kind} marqué boss`)
		end
	end
	assert(BattleDifficulty.enemy("Inconnu", 1).kind == "Normal", "type inconnu")
	near(BattleLogic.applyArmor(100, 0.25), 75, 1e-9, "résistance 25 %")
	near(BattleLogic.applyArmor(100, 5), 100 * (1 - BattleConfig.ARMOR_MAX), 1e-9, "résistance plafonnée")
end)
test("tirage du type : chances affichées = fréquences réelles, types verrouillés exclus", function()
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	local odds = BattleDifficulty.kindOdds(CampaignConfig.KIND_WEIGHTS, 1)
	assert(odds.Normal == 1 and odds.Elite == nil, "vague 1 : seulement des Rôdeurs")
	local level = 20
	odds = BattleDifficulty.kindOdds(CampaignConfig.KIND_WEIGHTS, level)
	local total = 0
	for _, p in odds do
		total += p
	end
	near(total, 1, 1e-9, "somme des chances")
	local rng = rngFn(7)
	local counts: { [string]: number } = {}
	local n = 100_000
	for _ = 1, n do
		local kind = BattleDifficulty.pickKind(CampaignConfig.KIND_WEIGHTS, level, rng())
		counts[kind] = (counts[kind] or 0) + 1
	end
	for kind, p in odds do
		local sigma = math.sqrt(n * p * (1 - p))
		near(counts[kind] or 0, n * p, 5 * sigma + 1, `fréquence {kind}`)
	end
	assert(BattleDifficulty.pickKind(CampaignConfig.KIND_WEIGHTS, level, 0.999999) ~= nil, "borne haute")
end)
test("campagne : vagues plus nombreuses (plafonnées), boss toujours présent et plus fort", function()
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	local rng = rngFn(3)
	local previousCount = 0
	for wave = 1, 150 do
		local list = BattleDifficulty.campaignWave(wave, rng)
		assert(#list == BattleDifficulty.campaignCount(wave) + 1, `taille vague {wave}`)
		assert(#list >= previousCount and #list <= CampaignConfig.COUNT_MAX + 1, `nombre vague {wave}`)
		previousCount = #list
		local bossAt = 0
		for index, spec in list do
			if spec.boss then
				assert(bossAt == 0, `deux boss vague {wave}`)
				bossAt = index
			end
		end
		assert(bossAt > 1 and bossAt < #list, `boss de la vague {wave} : avec les ennemis, ni premier ni dernier`)
		local boss = BattleDifficulty.campaignBoss(wave)
		assert(boss.boss and boss.family ~= "" and boss.damage >= BattleConfig.BASE_HP, `boss vague {wave}`)
		for _, entry in BattleDifficulty.campaignKindWeights(wave) do
			if wave >= entry.from then
				local enemy = BattleDifficulty.enemy(entry.kind, BattleDifficulty.campaignStrength(wave))
				assert(
					boss.hp > enemy.hp * 1.25,
					`boss vague {wave} ({boss.hp} PV) face à {entry.kind} ({enemy.hp} PV)`
				)
			end
		end
		local interval = BattleDifficulty.campaignSpawnInterval(wave)
		assert(interval >= CampaignConfig.SPAWN_INTERVAL_MIN, "intervalle")
	end
	assert(
		BattleDifficulty.campaignBoss(1).family ~= BattleDifficulty.campaignBoss(11).family,
		"nouvelle famille de boss toutes les 10 vagues"
	)
end)
test("infini : ouverture, reprise au meilleur niveau, PV sans plafond", function()
	local InfiniteConfig = loadModule("src/shared/Config/InfiniteConfig.luau")
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	-- Ouvert en cours de Forêt, donc jamais au tout début ni après le premier monde
	assert(
		not InfiniteConfig.isUnlocked(0) and not InfiniteConfig.isUnlocked(InfiniteConfig.REQUIRED_WAVE - 1),
		"ouvert trop tôt"
	)
	assert(InfiniteConfig.isUnlocked(InfiniteConfig.REQUIRED_WAVE), "reste fermé")
	assert(InfiniteConfig.REQUIRED_WAVE > 1 and InfiniteConfig.REQUIRED_WAVE <= CampaignConfig.WAVES_PER_ZONE, "vague")
	assert(BattleDifficulty.infiniteStart(0) == 1, "sans record : niveau 1")
	assert(BattleDifficulty.infiniteStart(44) == 44, "reprise au meilleur niveau")
	assert(BattleDifficulty.infiniteStart(10 ^ 9) == InfiniteConfig.LEVEL_MAX, "départ : garde-fou")
	assert(BattleDifficulty.infiniteLevel(50, 0, 0) == 50, "niveau de départ")
	assert(BattleDifficulty.infiniteLevel(50, 60, 0) == 50 + InfiniteConfig.LEVEL_PER_MINUTE, "une minute")
	assert(BattleDifficulty.infiniteLevel(50, 0, 2) == 50 + 2 * InfiniteConfig.LEVEL_PER_BOSS, "deux boss")
	assert(BattleDifficulty.infiniteLevel(50, 10 ^ 9, 0) == InfiniteConfig.LEVEL_MAX, "garde-fou")
	-- PV du boss toujours croissants, bien au-delà de l'ancien plafond
	local hp = 0
	for level = 1, 400, 3 do
		local boss = BattleDifficulty.infiniteBosses(level, 1)[1]
		local relative = boss.hp / loadModule("src/shared/Config/BossConfig.luau").get(boss.family).hpMult
		assert(boss.boss and relative >= hp, `boss niveau {level}`)
		hp = relative
	end
	assert(hp > BattleConfig.HP_MAX * 10 ^ 6 and hp < math.huge, "PV du Chaos")
end)
test("infini : familles de la Campagne puis Chaos, tous les types ont un modèle, boss finaux et duos", function()
	local InfiniteConfig = loadModule("src/shared/Config/InfiniteConfig.luau")
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	local BossConfig = loadModule("src/shared/Config/BossConfig.luau")
	local rng = rngFn(5)
	for level = 1, 200 do
		local era = CampaignConfig.ERAS[(level - 1) // CampaignConfig.WAVES_PER_ZONE + 1]
		local stage = BattleDifficulty.infiniteStage(level)
		assert(stage == (if era then era.displayName else InfiniteConfig.CHAOS_NAME), `famille niveau {level}`)
		assert(BattleDifficulty.isChaos(level) == (era == nil), `chaos niveau {level}`)
		local interval = BattleDifficulty.infiniteSpawnInterval(level)
		assert(
			interval >= InfiniteConfig.SPAWN_INTERVAL_MIN and interval <= InfiniteConfig.SPAWN_INTERVAL,
			"intervalle"
		)
		for _ = 1, 40 do
			local spec = BattleDifficulty.infiniteEnemy(level, rng)
			assert(not spec.boss and BattleConfig.ENEMY_KINDS[spec.kind].model, `{spec.kind} : simple cube`)
			assert(not spec.champion or level >= InfiniteConfig.CHAMPION_FROM, `Champion au niveau {level}`)
		end
		for rank = 1, 12 do
			local bosses = BattleDifficulty.infiniteBosses(level, rank)
			local duo = era == nil and rank % InfiniteConfig.BOSS_DUO_EVERY == 0
			assert(#bosses == (if duo then 2 else 1), `boss {rank} niveau {level}`)
			for _, boss in bosses do
				local final = false
				for _, other in CampaignConfig.ERAS do
					final = final or other.BOSSES[#other.BOSSES].family == boss.family
				end
				assert(
					final == (era == nil or rank % InfiniteConfig.BOSS_FINAL_EVERY == 0),
					`boss final {level}/{rank}`
				)
				assert(BossConfig.get(boss.family) and boss.damage >= BattleConfig.BASE_HP, "boss")
			end
			assert(#bosses == 1 or bosses[1].family ~= bosses[2].family, "duo identique")
		end
	end
	assert(BattleDifficulty.infiniteBossTime(1) == InfiniteConfig.BOSS_FIRST, "premier boss")
	near(
		BattleDifficulty.infiniteBossTime(3) - BattleDifficulty.infiniteBossTime(2),
		InfiniteConfig.BOSS_INTERVAL,
		1e-9,
		"intervalle des boss"
	)
end)
test("infini : fréquence des Champions et du Voleur doré, sbires à la mesure du Chaos", function()
	local InfiniteConfig = loadModule("src/shared/Config/InfiniteConfig.luau")
	local rng = rngFn(11)
	local n, champions, thieves = 100_000, 0, 0
	for _ = 1, n do
		local spec = BattleDifficulty.infiniteEnemy(150, rng)
		champions += if spec.champion then 1 else 0
		thieves += if spec.kind == "Treasure" then 1 else 0
	end
	local treasure = InfiniteConfig.TREASURE_CHANCE
	near(thieves / n, treasure, 5 * math.sqrt(treasure / n), "Voleur doré")
	local chance = (1 - treasure) * InfiniteConfig.CHAMPION_CHANCE_CHAOS
	near(champions / n, chance, 5 * math.sqrt(chance / n), "Champions")
	assert(BattleDifficulty.infiniteChampionChance(1) == 0, "Champion dès le début")
	local ability =
		{ kind = "Summon", every = 1, duration = 0, amount = 0.5, count = 1, text = "", minion = "Emberling" }
	local scale = BattleDifficulty.infiniteHpScale(150)
	local plain, chaos = EnemyAbilities.minion(ability, 55), EnemyAbilities.minion(ability, 55, scale)
	near(chaos.hp / plain.hp, scale, 1e-3, "sbires du Chaos")
	assert(BattleDifficulty.infiniteHpScale(120) == 1, "rien avant le Chaos")
end)
test("grands nombres : lisibles, sans limite", function()
	local format = loadModule("src/shared/Modules/ShortNumber.luau").format
	local cases = {
		[0] = "0",
		[999] = "999",
		[12_345] = "12,345",
		[999_999] = "999,999",
		[1_000_000] = "1.00M",
		[12_340_000] = "12.3M",
		[999_600_000] = "1.00B",
		[4.56e12] = "4.56T",
	}
	for value, text in cases do
		assert(format(value) == text, `{value} : {format(value)}`)
	end
	assert(#format(1e60) <= 10 and format(0 / 0) == "0", "extrêmes")
end)
test("récompenses de campagne : entières, croissantes, palier payé une seule fois", function()
	local previous = 0
	for wave = 1, 300 do
		local reward = BattleRewards.campaignBoss(wave, "", wave)
		assert(reward.coins % 1 == 0 and reward.coins > 0, `entiers vague {wave}`)
		assert(reward.coins >= previous, `pièces en baisse vague {wave}`)
		assert(reward.milestone == 0, `palier imprévu vague {wave}`)
		previous = reward.coins
	end
	local first = BattleRewards.campaignBoss(10, "", 0)
	local again = BattleRewards.campaignBoss(10, "", 1)
	assert(first.milestone == 1 and first.coins > again.coins, "prime du palier 10")
	assert(again.milestone == 0, "palier payé deux fois")
end)
test("défaite en campagne : reprise juste après le dernier palier franchi", function()
	for wave, expected in { [1] = 1, [10] = 1, [11] = 11, [20] = 11, [21] = 21, [60] = 51 } do
		assert(BattleRewards.checkpointWave(wave) == expected, `défaite à la vague {wave}`)
	end
end)
test("fin de la Campagne : rien après la vague 120, les dernières vagues se rejouent", function()
	local playable = BattleRewards.playableWave
	assert(playable(1, 6) == 1 and playable(0, 6) == 1, "début")
	assert(playable(120, 6) == 120, "dernière vague")
	assert(playable(121, 6) == 111 and playable(400, 6) == 111, "terminée")
end)
test("Campagne : les vagues d'un monde demandent de l'avoir débloqué, sans jamais bloquer le joueur", function()
	local Zones = loadModule("src/shared/Config/ZoneConfig.luau")
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	local ordered = Zones.getOrdered()
	assert(#ordered * CampaignConfig.WAVES_PER_ZONE == CampaignConfig.LAST_WAVE, "une époque par monde")
	local unlocked = {}
	for open, zone in ordered do
		unlocked[zone.id] = true
		assert(Zones.countOpen(unlocked) == open, `{zone.id} : mondes ouverts`)
		local last = BattleRewards.lastOpenWave(open)
		assert(last == open * CampaignConfig.WAVES_PER_ZONE, `{zone.id} : dernière vague`)
		assert(BattleRewards.playableWave(last, open) == last, `{zone.id} : sa dernière vague se joue`)
		assert(BattleRewards.playableWave(last + 1, open) == last - 9, `{zone.id} : vagues suivantes fermées`)
		local following = ordered[open + 1]
		if following then
			-- La dernière vague accessible suffit toujours à pouvoir débloquer la suite
			assert(following.unlock.requiredWave <= last, `{following.id} impossible à débloquer`)
			assert(BattleRewards.playableWave(last + 1, open + 1) == last + 1, `{following.id} : première vague`)
		end
	end
	assert(Zones.countOpen({}) == 1, "le premier monde est toujours ouvert")
	assert(Zones.countOpen({ [ordered[3].id] = true }) == 1, "un monde sauté ne compte pas")
	assert(BattleRewards.playableWave(110, 5) == 91, "ancien joueur au-delà sans la Dimension")
end)
test("fin de la Campagne : bilan du profil, équipe dans l'ordre des socles, espèces retirées ignorées", function()
	local CampaignEnding = loadModule("src/shared/Modules/CampaignEnding.luau")
	local first, second = "Falotin", "RuneOwl"
	local summary = CampaignEnding.summary({
		paidMonsters = { [PAID_ID] = true },
		basePlacements = { ["8"] = first, ["2"] = PAID_ID, ["1"] = second, ["3"] = "Removed" },
		monsterLevels = { [first] = 7 },
		activeMutations = { [first] = "Golden" },
		bestiary = { [first] = { count = 1 }, [second] = { count = 2 }, Removed = { count = 3 } },
		campaign = { bossesDefeated = 120, coinsEarned = 5000 },
		totalCaptures = 42,
	}, { first, second, "BrierBoar" }, 900, true)
	assert(#summary.team == 3, "équipe")
	assert(summary.team[1].id == second and summary.team[1].level == 1, "socle 1")
	assert(summary.team[2].id == PAID_ID and summary.team[2].level == 0, "monstre payant sans niveau")
	assert(summary.team[3].level == 7 and summary.team[3].mutation == "Golden", "socle 8")
	assert(summary.species == 2 and summary.speciesTotal == 3, "Bestiaire")
	assert(summary.first and summary.reward == 900 and summary.bosses == 120 and summary.captures == 42, "bilan")
end)
test("captures : pièces entières, croissantes avec la rareté, multipliées par la zone", function()
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	local previous = 0
	for _, rarity in { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" } do
		local reward = EconomyConfig.getCaptureReward(rarity, 1)
		assert(reward % 1 == 0 and reward > previous, `récompense {rarity}`)
		assert(EconomyConfig.getCaptureReward(rarity, 1, 1) == reward, "multiplicateur neutre")
		assert(EconomyConfig.getCaptureReward(rarity, 1, 4) == reward * 4, "multiplicateur de zone")
		previous = reward
	end
	assert(EconomyConfig.getCaptureReward("Common", 3, 2.5) % 1 == 0, "récompense non entière")
end)
test("Game Passes : x2 sur un seul gain chacun, ids uniques, la plus grosse capture n'est jamais refusée", function()
	local PassConfig = loadModule("src/shared/Config/PassConfig.luau")
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	local ids, keys, attributes = {}, {}, {}
	for _, pass in PassConfig.PASSES do
		assert(not keys[pass.key] and not attributes[pass.attribute], `doublon {pass.key}`)
		keys[pass.key], attributes[pass.attribute] = true, true
		assert(pass.multiplier > 1 and pass.multiplier % 1 == 0, `gain non entier {pass.key}`)
		if pass.passId ~= 0 then
			assert(not ids[pass.passId] and PassConfig.getById(pass.passId) == pass, `id {pass.key}`)
			ids[pass.passId] = true
		end
	end
	assert(PassConfig.getById(0) == nil, "l'id 0 (pass non créé) ne donne rien")
	local function only(key)
		return function(pass)
			return pass.key == key
		end
	end
	assert(
		PassConfig.multiplier("Coins", only("Coins2x")) == 2
			and PassConfig.multiplier("MonsterXp", only("Coins2x")) == 1
	)
	assert(PassConfig.multiplier("MonsterXp", only("Xp2x")) == 2 and PassConfig.multiplier("Coins", only("Xp2x")) == 1)
	assert(PassConfig.multiplier("Coins", only("")) == 1, "aucun pass")
	-- Secret prismatique jamais vu, dernier monde, séries au maximum, familier, amis et pass
	local base = EconomyConfig.getCaptureReward("Secret", 1, 40 * 5)
	local best = EconomyConfig.getCaptureReward("Secret", 100, 40 * 5, 100, 0.15 + EconomyConfig.FRIEND_BONUS_MAX)
	local total = (best + base * EconomyConfig.getFirstCaptureBonus(true, true)) * 2
	assert(total <= EconomyConfig.MAX_SINGLE_GAIN, `gain de {total} refusé par CurrencyService`)
end)
test("première capture : espèce et mutation s'additionnent, rien quand tout est déjà connu", function()
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	local bonus = EconomyConfig.getFirstCaptureBonus
	assert(bonus(false, false) == 0, "rien de nouveau")
	assert(bonus(true, false) > 0 and bonus(false, true) > 0, "espèce ou mutation seule")
	assert(bonus(true, true) == bonus(true, false) + bonus(false, true), "les deux")
	assert(bonus(true, true) % 1 == 0, "gain non entier")
end)
test("capture parfaite : bonus croissant, plafonné, ajouté au bonus de série", function()
	local MonsterLevelLogic = loadModule("src/shared/Modules/MonsterLevelLogic.luau")
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	assert(EconomyConfig.getPerfectBonus(0) == 0, "capture imparfaite")
	near(EconomyConfig.getPerfectBonus(1), 0.25, 1e-9, "première parfaite")
	near(EconomyConfig.getPerfectBonus(3), 0.35, 1e-9, "troisième parfaite")
	near(EconomyConfig.getPerfectBonus(6), 0.5, 1e-9, "plafond atteint")
	assert(EconomyConfig.getPerfectBonus(1000) == EconomyConfig.PERFECT_BONUS_MAX, "plafond dépassé")
	assert(EconomyConfig.getCaptureReward("Rare", 1, 1, 0) == EconomyConfig.getCaptureReward("Rare", 1), "sans bonus")
	assert(EconomyConfig.getCaptureReward("Rare", 1, 1, 1) == 75, "Rare parfaite : 60 + 25 %")
	assert(EconomyConfig.getCaptureReward("Rare", 1000, 1, 1000) == 120, "série et parfaites au plafond : × 2")
	assert(MonsterLevelLogic.captureXp("Rare", 1, 0.25) == 50, "EXP parfaite : 40 + 25 %")
end)
test("bonus d'amis : +5 % par ami, plafonné à +15 %", function()
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	for count, expected in { [-1] = 0, [0] = 0, [1] = 0.05, [2] = 0.1, [3] = 0.15, [4] = 0.15, [7] = 0.15 } do
		near(EconomyConfig.getFriendBonus(count), expected, 1e-9, `{count} ami(s)`)
	end
end)
test(
	"bonus de capture : additionnés, jamais multipliés entre eux ; familier et amis rapportent au moins +1",
	function()
		local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
		local MonsterLevelLogic = loadModule("src/shared/Modules/MonsterLevelLogic.luau")
		local reward = EconomyConfig.getCaptureReward
		-- Secret 1 500 : série +50 %, parfaites +50 %, familier +15 %, amis +15 % = +130 %
		assert(reward("Secret", 100, 1, 100, 0.15 + 0.15) == 3450, "pièces : tout au plafond")
		assert(reward("Secret", 100, 2, 100, 0.15 + 0.15) == 6900, "la zone et la mutation multiplient la base")
		assert(MonsterLevelLogic.captureXp("Secret", 1, 0.5, 0.2 + 0.15) == 2775, "EXP : parfaites, familier, amis")
		assert(reward("Common", 1, 1, 0, 0.03) == 11, "au moins +1")
		assert(reward("Common", 1, 1, 0, 0) == 10 and EconomyConfig.withBonuses(0, 0.5, 0.2) == 0, "sans bonus")
	end
)
test("récompenses infinies : par type, plafonnées, réduites si inactif, boss plus généreux", function()
	local BattleRewardConfig = loadModule("src/shared/Config/BattleRewardConfig.luau")
	local last = 0
	for level = 1, 300 do
		local coins = BattleRewards.infiniteKillCoins("Normal", level)
		assert(coins >= last, `pièces en baisse niveau {level}`)
		last = coins
		assert(coins >= 1 and coins <= BattleRewardConfig.INFINITE.KILL_COINS_MAX, `pièces niveau {level}`)
	end
	assert(
		BattleRewards.infiniteKillCoins("Normal", 60, true) > BattleRewards.infiniteKillCoins("Normal", 60),
		"Champion pas plus rentable"
	)
	local active = BattleRewards.infiniteKill("Normal", 50, false)
	local idle = BattleRewards.infiniteKill("Normal", 50, true)
	assert(idle.coins < active.coins, "inactif non pénalisé")
	local boss = BattleRewards.infiniteBoss(1, 1, "", false)
	assert(boss.coins > BattleRewards.infiniteKillCoins("Normal", 1, true), "boss")
	assert(
		BattleRewards.infiniteBoss(10 ^ 6, 999, "", false).coins <= BattleRewardConfig.INFINITE.BOSS_COINS_MAX * 2,
		"boss plafonné"
	)
	assert(BattleRewards.idleMultiplier(0) == 1, "actif")
	assert(BattleRewards.idleMultiplier(BattleRewardConfig.INFINITE.IDLE_AFTER) < 1, "inactif")
end)
test("boss : familles valides, capacités connues, identifiants uniques", function()
	local BossConfig = loadModule("src/shared/Config/BossConfig.luau")
	local seen = {}
	local known = { Armor = true, Summon = true, Phase = true, Regen = true, Rush = true }
	assert(#BossConfig.FAMILIES >= 4, "pas assez de familles")
	for _, family in BossConfig.FAMILIES do
		assert(not seen[family.id], `id en double {family.id}`)
		seen[family.id] = true
		assert(known[family.ability.kind], `capacité inconnue {family.ability.kind}`)
		assert(family.hpMult > 0 and family.speedMult > 0 and family.coinMult > 0, `stats {family.id}`)
		assert(family.ability.text ~= "" and family.displayName ~= "", `textes {family.id}`)
		assert(BossConfig.get(family.id) == family, "get")
	end
end)
test(
	"époques : slimes jusqu'à la vague 20, gobelins de 21 à 40, Gelés de 41 à 60, trois autres familles jusqu'à 120, puis les types habituels",
	function()
		local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
		local rng = rngFn(21)
		local expected = 1
		for _, era in CampaignConfig.ERAS do
			assert(era.first == expected and era.last >= era.first, `{era.id} : trou ou recouvrement`)
			expected = era.last + 1
			assert(era.KIND_WEIGHTS[1].from == era.first and era.BOSSES[1].from == era.first, `début de {era.id}`)
			local kinds, bosses = {}, {}
			for _, entry in era.KIND_WEIGHTS do
				assert(BattleConfig.ENEMY_KINDS[entry.kind], `type inconnu {entry.kind}`)
				assert(BattleDifficulty.campaignNewKind(entry.from) == entry.kind, `annonce de {entry.kind}`)
				kinds[entry.kind] = true
			end
			for _, entry in era.BOSSES do
				bosses[entry.family] = true
			end
			for wave = era.first, era.last do
				for _, spec in BattleDifficulty.campaignWave(wave, rng) do
					assert(spec.boss or kinds[spec.kind], `{spec.kind} à la vague {wave}`)
				end
				assert(bosses[BattleDifficulty.campaignBoss(wave).family], `boss de la vague {wave}`)
			end
		end
		assert(expected == CampaignConfig.LAST_WAVE + 1 and expected == 121, "la Campagne finit avec les Échos")
		-- Boss final de chaque monde : jamais vu avant sa dernière vague
		local finals = {
			[20] = "TitanSlimeKing",
			[40] = "GoblinWarChief",
			[60] = "BlizzardColossus",
			[80] = "SlagLord",
			[100] = "StormArchon",
			[120] = "FirstEcho",
		}
		for last, final in finals do
			for wave = 1, last do
				assert(
					(BattleDifficulty.campaignBoss(wave).family == final) == (wave == last),
					`{final} à la vague {wave}`
				)
			end
		end
		for _, spec in BattleDifficulty.campaignWave(121, rng) do
			assert(
				spec.boss or BattleConfig.ENEMY_KINDS[spec.kind].model == nil,
				"ennemi d'une époque après la vague 120"
			)
		end
		assert(BattleDifficulty.campaignNewKind(2) == nil and BattleDifficulty.campaignNewKind(121) == nil, "annonce")
	end
)
test("campagne : 20 vagues par monde, force toujours croissante, îles spéciales à la moitié", function()
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	local size = CampaignConfig.WAVES_PER_ZONE
	assert(size == 20, "vagues par monde")
	local previous = 0
	for wave = 1, 200 do
		local strength = BattleDifficulty.campaignStrength(wave)
		assert(strength > previous, `force de la vague {wave}`)
		previous = strength
		local zone, inZone = BattleDifficulty.campaignZone(wave)
		assert((zone - 1) * size + inZone == wave and inZone >= 1 and inZone <= size, `zone de la vague {wave}`)
	end
	-- ZoneConfig utilise Vector3 (API Roblox) : lu comme du texte
	local text = fs.readFile("src/shared/Config/ZoneConfig.luau")
	local order = { "EnchantedForest", "DesertMystery", "FrozenMountains", "Volcano", "SkyIslands", "MysteryDimension" }
	for rank, id in order do
		local zone = text:match(`\n\t{id} = \{(.-)\n\t\},\n`)
		assert(zone, `zone {id} introuvable`)
		local gate = (rank - 1) * size
		if rank > 1 then
			assert(zone:find(`requiredWave = {gate}[^%d]`), `{id} : ouverture à la vague {gate}`)
		end
		assert(zone:find(`requiredWave = {gate + size // 2}[^%d]`), `{id} : île spéciale à la vague {gate + 10}`)
	end
end)
test("ennemis des époques : une capacité différente chacun, sbires et modèles existants", function()
	local BossConfig = loadModule("src/shared/Config/BossConfig.luau")
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	for _, era in CampaignConfig.ERAS do
		local seen = {}
		for rank, entry in era.KIND_WEIGHTS do
			local ability = BattleConfig.ENEMY_KINDS[entry.kind].ability
			-- Seul l'ennemi de base d'une famille (le premier) peut n'avoir aucune capacité
			assert(ability or rank == 1, `capacité de {entry.kind}`)
			if ability then
				assert(ability.text ~= "" and not seen[ability.kind], `capacité de {entry.kind}`)
				seen[ability.kind] = true
			end
		end
		for _, entry in era.BOSSES do
			local family = BossConfig.get(entry.family)
			assert(family and family.model, `boss {entry.family}`)
			local minion = family.ability.minion
			assert(minion == nil or BattleConfig.ENEMY_KINDS[minion], `sbire {entry.family}`)
		end
	end
	local EnemyModelConfig = loadModule("src/shared/Config/EnemyModelConfig.luau")
	for kind, def in BattleConfig.ENEMY_KINDS do
		assert(def.model == nil or EnemyModelConfig.get(def.model), `modèle de {kind}`)
	end
	for _, list in
		{
			BossConfig.SLIMES,
			BossConfig.GOBLINS,
			BossConfig.FROZEN,
			BossConfig.ASHEN,
			BossConfig.SKY_GUARD,
			BossConfig.ECHOES,
		}
	do
		for _, family in list do
			assert(EnemyModelConfig.get(family.model), `modèle de {family.id}`)
		end
	end
	for id, model in EnemyModelConfig.MODELS do
		assert(#model.parts >= 5 and #model.parts <= 160, `{id} : {#model.parts} pièces`)
		for index, part in model.parts do
			assert(#part.color == 6 and tonumber(part.color, 16), `{id} pièce {index} : couleur`)
			for axis = 1, 3 do
				assert(part.size[axis] > 0, `{id} pièce {index} : taille`)
			end
			assert(part.limb == nil or model.pivots[part.limb], `{id} pièce {index} : articulation`)
		end
	end
end)
local function unit(kind: string, progress: number)
	local spec = BattleDifficulty.enemy(kind, 1)
	return {
		spec = spec,
		hp = spec.hp,
		maxHp = spec.hp,
		progress = progress,
		alive = true,
		abilityLeft = 0,
		blocks = EnemyAbilities.shieldHits(spec),
		charges = EnemyAbilities.charges(spec),
	}
end
test("Dernière braise : se relève une seule fois, intouchable et immobile à terre", function()
	local ember = unit("DeadEmber", 50)
	local ability = EnemyAbilities.of(ember.spec)
	ember.hp = -5
	assert(not EnemyAbilities.afterHurt(ember) and ember.alive, "relevé")
	near(ember.hp, ember.maxHp * ability.amount, 1e-9, "PV rendus")
	assert(not EnemyAbilities.isTargetable(ember) and EnemyAbilities.speed(ember) == 0, "à terre")
	local bomb = unit("Cauldroner", 52)
	bomb.alive = false
	assert(not EnemyAbilities.detonate({ bomb }, { ember }), "explosion pendant qu'il est à terre")
	ember.abilityLeft = 0
	assert(EnemyAbilities.isTargetable(ember) and EnemyAbilities.speed(ember) == ember.spec.speed, "debout")
	ember.hp = 0
	assert(EnemyAbilities.afterHurt(ember) and not ember.alive, "se relève deux fois")
end)
test("Bond : au premier coup seulement", function()
	local scout = unit("WindScout", 50)
	local ability = EnemyAbilities.of(scout.spec)
	assert(EnemyAbilities.speed(scout) == scout.spec.speed, "avant le coup")
	scout.hp -= 1
	assert(not EnemyAbilities.afterHurt(scout), "mort")
	near(EnemyAbilities.speed(scout), scout.spec.speed * ability.amount, 1e-9, "bond")
	scout.abilityLeft = 0
	scout.hp -= 1
	assert(not EnemyAbilities.afterHurt(scout) and scout.abilityLeft == 0, "deuxième bond")
end)
test("Retour en arrière : sous le seuil, une seule fois, jamais avant le départ", function()
	local traveller = unit("Backstep", 100)
	local ability = EnemyAbilities.of(traveller.spec)
	traveller.hp = traveller.maxHp * 0.5
	EnemyAbilities.afterHurt(traveller)
	assert(traveller.progress == 100, "au-dessus du seuil")
	traveller.hp = traveller.maxHp * 0.1
	assert(not EnemyAbilities.afterHurt(traveller) and traveller.progress == 100 - ability.amount, "recul")
	near(traveller.hp, traveller.maxHp * (0.1 + ability.heal), 1e-6, "PV rendus")
	traveller.hp = 1
	EnemyAbilities.afterHurt(traveller)
	assert(traveller.progress == 100 - ability.amount, "deuxième recul")
	local early = unit("Backstep", 5)
	early.hp = 1
	EnemyAbilities.afterHurt(early)
	assert(early.progress == 0, "avant le départ")
	-- Tué d'un seul coup : il meurt
	local dead = unit("Backstep", 50)
	dead.hp = 0
	assert(EnemyAbilities.afterHurt(dead), "coup fatal")
end)
test("robustesse de la Campagne : × 1 à la vague 1, PV et boss jamais en baisse d'une vague à l'autre", function()
	local CampaignConfig = loadModule("src/shared/Config/CampaignConfig.luau")
	assert(BattleDifficulty.campaignToughness(1) == 1, "vague 1")
	for _, point in CampaignConfig.TOUGHNESS do
		near(BattleDifficulty.campaignToughness(point[1]), point[2], 1e-9, `vague {point[1]}`)
	end
	local previous = 0
	for wave = 1, CampaignConfig.LAST_WAVE do
		local hp = BattleDifficulty.baseStats(BattleDifficulty.campaignStrength(wave)).hp
			* BattleDifficulty.campaignToughness(wave)
		assert(hp > previous, `PV en baisse à la vague {wave}`)
		previous = hp
	end
end)
test("modèles à membres : chaque démarche anime tous les membres du modèle", function()
	local EnemyModelConfig = loadModule("src/shared/Config/EnemyModelConfig.luau")
	local EnemyGait = loadModule("src/shared/Modules/EnemyGait.luau")
	for id, model in EnemyModelConfig.MODELS do
		if model.pivots then
			assert(EnemyGait.STRIDE[model.style], `démarche de {id}`)
			local pose = EnemyGait.pose(model.style, 0.3, 1, 0.5)
			for limb in model.pivots do
				assert(pose.limbs[limb], `{id} : {limb} immobile`)
			end
		else
			assert(EnemyGait.STRIDE[model.style] == nil, `{id} : démarche sans membres`)
		end
	end
end)
test("Sauve-qui-peut : le coureur accélère sous la moitié de ses PV", function()
	local runner = unit("GoblinRunner", 10)
	assert(EnemyAbilities.speed(runner) == runner.spec.speed, "vitesse normale")
	runner.hp = runner.maxHp * 0.4
	near(EnemyAbilities.speed(runner), runner.spec.speed * 1.5, 1e-9, "rage")
end)
test("Bouclier : réduit exactement les premiers coups, puis casse", function()
	local brute = unit("GoblinBrute", 10)
	local ability = EnemyAbilities.of(brute.spec)
	for i = 1, ability.count do
		near(EnemyAbilities.blockHit(brute), 1 - ability.amount, 1e-9, `coup {i}`)
	end
	assert(brute.blocks == 0 and EnemyAbilities.blockHit(brute) == 1, "bouclier brisé")
	assert(EnemyAbilities.blockHit(unit("GoblinScout", 0)) == 1, "bouclier sans capacité")
end)
test("Bombe : explosions en chaîne, jamais les boss ni au-delà du rayon", function()
	local first, second, scout, far =
		unit("GoblinBomber", 50), unit("GoblinBomber", 58), unit("GoblinScout", 66), unit("GoblinScout", 90)
	local bossSpec = BattleDifficulty.campaignBoss(40)
	local boss = {
		spec = bossSpec,
		hp = 1,
		maxHp = bossSpec.hp,
		progress = 50,
		alive = true,
		abilityLeft = 0,
		blocks = 0,
		charges = 0,
	}
	first.alive, second.hp, scout.hp = false, 1, 1
	local killed = { first }
	assert(EnemyAbilities.detonate(killed, { first, second, scout, far, boss }), "aucun blessé")
	assert(#killed == 3 and killed[2] == second and killed[3] == scout and not scout.alive, "chaîne")
	assert(far.hp == far.maxHp and boss.alive and boss.hp == 1, "hors de portée ou boss touché")
	assert(not EnemyAbilities.detonate({ far }, { boss }), "explosion sans bombe")
end)
test("Transe et appel aux armes : accélèrent les autres à portée, sans cumul, jamais un boss", function()
	local scout, shaman, other, far =
		unit("GoblinScout", 50), unit("GoblinShaman", 55), unit("GoblinShaman", 45), unit("GoblinScout", 90)
	local spec = BattleDifficulty.campaignBoss(40)
	local chief =
		{ spec = spec, hp = spec.hp, maxHp = spec.hp, progress = 52, alive = true, abilityLeft = 0, blocks = 0 }
	local all = { scout, shaman, other, far, chief }
	local sources = EnemyAbilities.hasteSources(all)
	assert(#sources == 2, "le chef n'accélère que pendant l'appel")
	near(EnemyAbilities.speed(scout, sources), scout.spec.speed * 1.3, 1e-9, "transe")
	near(EnemyAbilities.speed(far, sources), far.spec.speed, 1e-9, "hors de portée")
	chief.abilityLeft = 1
	sources = EnemyAbilities.hasteSources(all)
	near(EnemyAbilities.speed(scout, sources), scout.spec.speed * 1.4, 1e-9, "meilleur bonus seulement")
	near(EnemyAbilities.speed(chief, sources), spec.speed, 1e-9, "boss accéléré")
end)
test("Carapace : résistante au-dessus du seuil, rapide en dessous", function()
	local husk = unit("FrostHusk", 10)
	local ability = EnemyAbilities.of(husk.spec)
	husk.hp = husk.maxHp * ability.threshold
	near(EnemyAbilities.armor(husk, { husk }), husk.spec.armor + ability.amount, 1e-9, "coque entière")
	near(EnemyAbilities.speed(husk), husk.spec.speed, 1e-9, "vitesse dans la coque")
	husk.hp -= 1
	near(EnemyAbilities.armor(husk, { husk }), husk.spec.armor, 1e-9, "coque brisée")
	near(EnemyAbilities.speed(husk), husk.spec.speed * (1 + ability.haste), 1e-9, "vitesse sans coque")
	near(EnemyAbilities.armor(unit("Shiverling", 0), {}), unit("Shiverling", 0).spec.armor, 1e-9, "sans coque")
end)
test("Cœur de tempête : le Colosse appelle des Grelottins affaiblis en se protégeant", function()
	local spec = BattleDifficulty.campaignBoss(60)
	local ability = EnemyAbilities.of(spec)
	assert(ability.kind == "Armor" and EnemyAbilities.isCall(ability), "appel")
	local minion = EnemyAbilities.minion(ability, 60)
	assert(minion.kind == "Shiverling", "sbire")
	near(minion.hp, BattleDifficulty.enemy("Shiverling", 60).hp * ability.share, 1, "PV du sbire")
	local passive = EnemyAbilities.of(unit("RedSlime", 0).spec)
	assert(not EnemyAbilities.isCall(passive), "la division n'est pas un appel")
end)
test("Division : deux mini-slimes, qui ne se divisent plus", function()
	local red = unit("RedSlime", 50)
	local pieces = EnemyAbilities.split(red)
	assert(#pieces == 2 and pieces[1].kind == "RedMini", "morceaux")
	assert(pieces[1].hp < red.maxHp / 2 and pieces[1].hp >= 1, "PV des morceaux")
	assert(#EnemyAbilities.split(unit("RedMini", 50)) == 0, "un mini-slime se divise encore")
	assert(EnemyAbilities.splitProgress(red, 2, 2, 50) <= 49, "morceau au-delà de la ligne")
end)
test("Ruée : plus rapide seulement pendant la capacité", function()
	local yellow = unit("YellowSlime", 0)
	assert(EnemyAbilities.speed(yellow) == yellow.spec.speed, "vitesse normale")
	yellow.abilityLeft = 1
	assert(EnemyAbilities.speed(yellow) > yellow.spec.speed * 1.5, "ruée")
end)
test("Rempart : protège les autres à portée, pas lui-même, sans cumul", function()
	local red, near1, near2, far =
		unit("RedSlime", 50), unit("BlueSlime", 55), unit("BlueSlime", 45), unit("BlueSlime", 90)
	local bonus = BattleConfig.ENEMY_KINDS.BlueSlime.ability.amount
	near(EnemyAbilities.armor(red, { red, far }), red.spec.armor, 1e-9, "hors de portée")
	near(EnemyAbilities.armor(red, { red, near1, near2 }), red.spec.armor + bonus, 1e-9, "un seul bonus")
	near(EnemyAbilities.armor(far, { far }), far.spec.armor, 1e-9, "se protège lui-même")
	near1.alive = false
	near(EnemyAbilities.armor(red, { red, near1 }), red.spec.armor, 1e-9, "mort mais protège encore")
end)
test("Venin : la base perd exactement montant × durée, sans cumul", function()
	local ability = BattleConfig.ENEMY_KINDS.GreenSlime.ability
	local poison = EnemyAbilities.newPoison()
	assert(not EnemyAbilities.applyLeak(poison, unit("RedSlime", 0).spec), "slime rouge toxique")
	assert(EnemyAbilities.applyLeak(poison, unit("GreenSlime", 0).spec), "slime vert non toxique")
	EnemyAbilities.applyLeak(poison, unit("GreenSlime", 0).spec)
	local total = 0
	for _ = 1, 200 do
		total += EnemyAbilities.stepPoison(poison, 0.07)
	end
	near(total, ability.amount * ability.duration, 1e-6, "dégâts du poison")
end)
test("Onde de vie : soigne les proches sans dépasser le maximum, jamais les boss", function()
	local healer, hurt, scratched, far =
		unit("PurpleSlime", 50), unit("RedSlime", 55), unit("RedSlime", 52), unit("RedSlime", 90)
	hurt.hp, scratched.hp, far.hp = 1, scratched.maxHp - 0.1, 1
	local bossSpec = BattleDifficulty.campaignBoss(9)
	local boss = { spec = bossSpec, hp = 1, maxHp = bossSpec.hp, progress = 50, alive = true, abilityLeft = 0 }
	local healed = EnemyAbilities.heal(healer, { healer, hurt, scratched, far, boss }, EnemyAbilities.of(healer.spec))
	assert(healed == 2, `{healed} soignés`)
	assert(hurt.hp > 1 and scratched.hp == scratched.maxHp and far.hp == 1 and boss.hp == 1, "PV")
end)
test("Cour royale : sujets fragiles, absorption plafonnée aux PV max", function()
	local spec = BattleDifficulty.campaignBoss(20)
	local king = { spec = spec, hp = spec.hp / 2, maxHp = spec.hp, progress = 10, alive = true, abilityLeft = 0 }
	local ability = EnemyAbilities.of(spec)
	local courtier = EnemyAbilities.courtier(king, ability)
	assert(courtier.kind == "Courtier" and courtier.hp < king.maxHp / 5 and courtier.speed == spec.speed, "sujet")
	EnemyAbilities.absorb(king, 0, ability)
	assert(king.hp == spec.hp / 2, "soin sans sujet absorbé")
	EnemyAbilities.absorb(king, 2, ability)
	near(king.hp, spec.hp / 2 + 2 * ability.heal * spec.hp, 1e-6, "soin")
	EnemyAbilities.absorb(king, 999, ability)
	assert(king.hp == king.maxHp, "au-delà du maximum")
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

	-- Tri par puissance (dégâts / s) : niveau et zone comptent, égalités dans l'ordre d'origine, inconnus à la fin
	near(BattleLogic.power({ damage = 30, range = 10, cooldown = 1.5 }), 20, 1e-9, "puissance")
	assert(
		BattleLogic.power(BattleLogic.defenderStats("Common", 1, nil, 3))
			> BattleLogic.power(BattleLogic.defenderStats("Rare", 1)),
		"un Commun de la 3e zone devrait dépasser un Rare de la 1re"
	)
	local unsorted = { "a", "b", "c", "d", "e" }
	local sorted = BattleLogic.sortByPower(unsorted, { a = 5, c = 9, d = 5 })
	assert(table.concat(sorted) == "cadbe", `ordre {table.concat(sorted)}`)
	assert(table.concat(unsorted) == "abcde", "la liste d'origine a changé")

	-- Meilleure équipe : les plus puissants, ceux déjà posés gardent leur socle, jamais plus de socles que débloqués
	local powers = { a = 1, b = 2, c = 3, d = 4, e = 5 }
	local function team(slots, unlocked)
		return table.concat(BattleLogic.bestTeam(slots, unsorted, powers, unlocked), ",")
	end
	assert(team({ "", "", "", "" }, 3) == "e,d,c")
	assert(team({ "a", "e", "", "" }, 3) == "d,e,c", team({ "a", "e", "", "" }, 3))
	assert(team({ "c", "d", "e", "" }, 3) == "c,d,e", "équipe déjà en place : rien ne bouge")
	assert(team({}, 7) == "e,d,c,b,a,,", "moins de monstres que de socles")
	assert(team({ "a" }, 0) == "")
end)
test("ciblage : ennemi vivant à portée le plus avancé", function()
	local enemies = {
		{ x = 0, z = 10, progress = 50, alive = true },
		{ x = 0, z = 5, progress = 80, alive = false }, -- mort ou intouchable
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
	for _, bad in { 0, BattleConfig.SLOTS_PER_LANE + 1, 1.5, -1, 0 / 0 } do
		assert(BattleLogic.canPlace(slots, owned, bad, "RuneOwl") == "badSlot", `emplacement {bad} accepté`)
	end
	assert(BattleLogic.isMode("Campaign") and BattleLogic.isMode("Infinite") and not BattleLogic.isMode("x"), "modes")
end)

test("fiche au survol : rayon et boîte du monstre", function()
	local RayBox = loadModule("src/shared/Modules/RayBox.luau")
	local half = { 1, 2, 3 }
	assert(RayBox.hit({ 0, 0, -10 }, { 0, 0, 1 }, half) == 7, "face avant")
	assert(RayBox.hit({ 1.5, 0, -10 }, { 0, 0, 1 }, half) == nil, "à côté")
	assert(RayBox.hit({ 0, 0, -10 }, { 0, 0, -1 }, half) == nil, "derrière la caméra")
	assert(RayBox.hit({ 0, 0, 0 }, { 0, 1, 0 }, half) == 0, "depuis l'intérieur")
	assert(RayBox.hit({ -10, -10, 0 }, { 1, 1, 0 }, half) ~= nil, "en diagonale")
end)

print("Missions du jour, de la semaine et succès")
test("tirage : bon nombre, groupes distincts, missions de la période, aucune invocation", function()
	for _, periodId in MissionConfig.PERIOD_ORDER do
		local period = MissionConfig.PERIODS[periodId]
		local seen = {}
		for seed = 1, 300 do
			local state = MissionLogic.newState(periodId, 10, seededRng(seed * 7919))
			assert(#state.list == period.count, "nombre de missions")
			local groups = {}
			for _, entry in state.list do
				local def = MissionConfig.BY_ID[entry.id]
				assert(def and table.find(period.missions, def), `mission inconnue {entry.id}`)
				assert(not groups[def.group], `groupe en double {def.group}`)
				assert(def.kind ~= "Pull", "mission d'invocation : elle pousserait à payer")
				groups[def.group] = true
				seen[def.id] = true
				assert(def.target > 0 and def.stars > 0 and def.stars % 1 == 0, `cible ou récompense nulle : {def.id}`)
			end
		end
		for _, def in period.missions do
			assert(seen[def.id] or def.kind == "Pull", `mission jamais tirée : {def.id}`)
		end
	end
end)
test("nouvelle période = nouvelles missions ; même période = état gardé", function()
	assert(MissionConfig.PERIODS.Weekly.length == 7 * 86400, "durée de la semaine")
	assert((MissionConfig.PERIODS.Weekly.epoch - 4 * 86400) % (7 * 86400) == 0, "début : lundi")
	for _, periodId in MissionConfig.PERIOD_ORDER do
		local period = MissionConfig.PERIODS[periodId]
		local start = period.epoch + 5 * period.length
		local state = MissionLogic.newState(periodId, MissionLogic.periodIndex(periodId, start + 10), seededRng(3))
		local same, replaced = MissionLogic.ensureCurrent(periodId, state, start + period.length - 1, seededRng(4))
		assert(same == state and not replaced, "état remplacé pendant la période")
		local _, replacedNext = MissionLogic.ensureCurrent(periodId, state, start + period.length, seededRng(4))
		assert(replacedNext, "pas de nouvelles missions à la période suivante")
		state.list[1].id = "Retiree"
		local _, replacedBad = MissionLogic.ensureCurrent(periodId, state, start + 100, seededRng(4))
		assert(replacedBad, "mission retirée de la config gardée")
		-- Liste plus courte (ancien profil à 3 missions) : complétée, ce qui est fait reste fait
		local old = MissionLogic.newState(periodId, MissionLogic.periodIndex(periodId, start), seededRng(5))
		while #old.list > 3 do
			table.remove(old.list)
		end
		old.list[1].claimed = true
		local first = old.list[1].id
		local filled, changed = MissionLogic.ensureCurrent(periodId, old, start + 100, seededRng(6))
		assert(changed and filled == old and #filled.list == period.count, "liste non complétée")
		assert(filled.list[1].id == first and filled.list[1].claimed, "mission déjà réclamée perdue")
		local groups = {}
		for _, entry in filled.list do
			local group = MissionConfig.BY_ID[entry.id].group
			assert(not groups[group], `groupe en double {group}`)
			groups[group] = true
		end
		while #old.list > 3 do
			table.remove(old.list)
		end
		old.bonusClaimed = true
		local _, reopened = MissionLogic.ensureCurrent(periodId, old, start + 100, seededRng(6))
		assert(not reopened, "missions ajoutées après l'ouverture du coffre")
		near(MissionLogic.secondsUntilReset(periodId, start + 100), period.length - 100, 0, "temps restant")
	end
end)
test("Étoiles des missions : le total d'une semaine reste borné", function()
	-- Les cinq mieux payées, une par groupe : le plus qu'un joueur puisse gagner dans une période
	local function best(periodId)
		local period = MissionConfig.PERIODS[periodId]
		local byGroup, list = {}, {}
		for _, def in period.missions do
			byGroup[def.group] = math.max(byGroup[def.group] or 0, def.stars)
		end
		for _, stars in byGroup do
			table.insert(list, stars)
		end
		table.sort(list, function(a, b)
			return a > b
		end)
		local total = period.bonusStars
		for i = 1, period.count do
			total += list[i]
		end
		return total
	end
	local week = best("Daily") * 7 + best("Weekly")
	assert(week <= 210, `{week} Étoiles au plus par semaine`)
end)
test("rotation : aucune mission de la période précédente, aucune mission impossible", function()
	for _, periodId in MissionConfig.PERIOD_ORDER do
		local period = MissionConfig.PERIODS[periodId]
		local rng = seededRng(777)
		-- Le cas le plus serré : grappins et monstres au niveau maximal
		for _, limits in { {}, { Upgrade = 0, LevelUp = 0 }, { Upgrade = 1, LevelUp = 3 } } do
			local state = MissionLogic.newState(periodId, 0, rng, nil, limits)
			for index = 1, 300 do
				local before = {}
				for _, entry in state.list do
					before[entry.id] = true
				end
				local now = period.epoch + index * period.length
				state = MissionLogic.ensureCurrent(periodId, state, now, rng, limits)
				assert(state.day == index and #state.list == period.count, "nombre de missions")
				for _, entry in state.list do
					local def = MissionConfig.BY_ID[entry.id]
					assert(not before[entry.id], `{entry.id} deux fois de suite`)
					assert(def.target <= (limits[def.kind] or math.huge), `{entry.id} impossible`)
				end
			end
		end
	end
end)
test("missions : captures parfaites et mutées comptées à part, pastille", function()
	local state = {
		day = 0,
		bonusClaimed = false,
		list = {
			{ id = "Perfect2", progress = 0, claimed = false },
			{ id = "Mutation1", progress = 0, claimed = false },
		},
	}
	local row = {
		day = 0,
		bonusClaimed = false,
		list = {
			{ id = "PerfectRow3", progress = 0, claimed = false },
			{ id = "LevelUp2", progress = 0, claimed = false },
		},
	}
	for _, perfectStreak in { 1, 2, 0, 1 } do
		MissionLogic.apply(row, { kind = "Capture", perfect = perfectStreak > 0, perfectStreak = perfectStreak })
	end
	assert(row.list[1].progress == 2 and row.list[2].progress == 0, "parfaites d'affilée")
	MissionLogic.apply(row, { kind = "LevelUp" })
	assert(row.list[1].progress == 2 and row.list[2].progress == 1, "niveau de monstre")
	MissionLogic.apply(state, { kind = "Capture", rarity = "Common", streak = 1, perfect = false, mutated = false })
	assert(state.list[1].progress == 0 and state.list[2].progress == 0, "capture ordinaire comptée")
	MissionLogic.apply(state, { kind = "Capture", rarity = "Common", streak = 1, perfect = true, mutated = true })
	assert(state.list[1].progress == 1 and state.list[2].progress == 1, "capture parfaite ou mutée ignorée")
	assert(MissionLogic.countClaimable(state) == 1, "une mission à réclamer")
	state.list[1].claimed, state.list[2].claimed = true, true
	assert(MissionLogic.countClaimable(state) == 1, "coffre à réclamer")
	state.bonusClaimed = true
	assert(MissionLogic.countClaimable(state) == 0, "plus rien à réclamer")
end)
test("quêtes : tout réclamer paie chaque récompense une seule fois, coffre compris", function()
	for _, periodId in { "Daily", "Weekly" } do
		local state = MissionLogic.newState(periodId, 10, seededRng(7919))
		assert(MissionLogic.claimAll(periodId, state) == 0, "rien d'accompli")
		local expected = MissionConfig.PERIODS[periodId].bonusStars
		for index, entry in state.list do
			local def = MissionConfig.BY_ID[entry.id]
			entry.progress = if index == 1 then 0 else def.target
			expected += def.stars
		end
		local first = MissionConfig.BY_ID[state.list[1].id]
		local partial = MissionLogic.claimAll(periodId, state)
		assert(not state.bonusClaimed and not state.list[1].claimed, "coffre fermé, mission en cours gardée")
		state.list[1].progress = first.target
		local rest = MissionLogic.claimAll(periodId, state)
		assert(state.bonusClaimed and partial + rest == expected, "total exact")
		assert(MissionLogic.claimAll(periodId, state) == 0, "jamais payé deux fois")
	end
	local stats, claimed, expected = {}, {}, 0
	for _, def in AchievementConfig.ACHIEVEMENTS do
		stats[def.stat] = 1e9
		for _, tier in def.tiers do
			expected += tier.stars
		end
	end
	claimed.Hunter = 1
	expected -= AchievementConfig.BY_ID.Hunter.tiers[1].stars
	assert(AchievementLogic.claimAll(stats, claimed) == expected, "tous les paliers restants")
	assert(AchievementLogic.claimAll(stats, claimed) == 0, "paliers jamais payés deux fois")
end)
test("calendrier de connexion : une fois par jour, sans rien perdre, monstre une seule fois", function()
	local DailyRewardConfig = loadModule("src/shared/Config/DailyRewardConfig.luau")
	local Logic = loadModule("src/shared/Modules/DailyRewardLogic.luau")
	local days = DailyRewardConfig.DAYS
	assert(#days == 7, "calendrier d'une semaine")
	for index, reward in days do
		assert(reward.monster == (index == #days), "monstre au dernier jour seulement")
		assert(reward.monster or reward.stars > 0 or reward.eggs > 0, `jour {index} vide`)
	end
	local state = { claimed = 0, day = 0 }
	local now = 1798243200 + 3600
	local owns, monsters = false, 0
	for turn = 1, 2 do
		for index = 1, #days do
			assert(Logic.canClaim(state, now) and Logic.nextIndex(state) == index, `place du jour {index}`)
			assert(Logic.doneInCycle(state, now) == index - 1, "récompenses reçues")
			local reward = Logic.claim(state, now, owns)
			assert(reward and Logic.claim(state, now + 60, owns) == nil, "réclamée deux fois le même jour")
			assert(Logic.claim(state, now - 86400, owns) == nil, "horloge qui recule")
			assert(Logic.doneInCycle(state, now) == index, "tour affiché")
			if reward.monster then
				monsters += 1
				owns = true
			elseif index == #days then
				assert(turn == 2 and reward.stars == DailyRewardConfig.FINAL_REPEAT_STARS, "dernier jour du 2e tour")
			end
			now += 86400 * (if index % 3 == 0 then 4 else 1) -- jours manqués : la place est gardée
		end
	end
	assert(monsters == 1, "monstre donné plus d'une fois")
end)
test("monstres exclusifs : le meilleur monstre capturé sert de référence, jamais un autre exclusif", function()
	local DailyRewardConfig = loadModule("src/shared/Config/DailyRewardConfig.luau")
	-- MonsterConfig utilise des types Roblox : remplacé par trois fiches le temps du test
	local path = "src/shared/Config/MonsterConfig.luau"
	local defs = {
		RuneOwl = { id = "RuneOwl", rarity = "Rare", zone = "EnchantedForest" },
	}
	for id in loadModule("src/shared/Config/ExclusiveMonsterConfig.luau").POWER do
		defs[id] = { id = id, rarity = "Transcendent", zone = "" }
	end
	local saved = cache[path]
	cache[path] = {
		get = function(id)
			return defs[id]
		end,
	}
	local Roster = loadModule("src/shared/Modules/DefenderRoster.luau")
	cache[path] = saved
	local owned = { PAID_ID, DailyRewardConfig.MONSTER_ID, "RuneOwl" }
	local roster = { owned = owned, levels = { RuneOwl = 5 }, mutations = {}, collections = {} }
	local best = BattleLogic.power(Roster.stats(defs.RuneOwl, roster))
	for id, power in ExclusiveMonsterConfig.POWER do
		near(BattleLogic.power(Roster.stats(defs[id], roster)) / best, power, 1e-9, id)
	end
	assert(DailyRewardConfig.MONSTER_POWER > 1 and DailyRewardConfig.MONSTER_POWER < PaidMonsterConfig.POWER, "ordre")
end)
test("menu admin : réservé aux comptes de la liste, demandes truquées refusées", function()
	local Rules = loadModule("src/server/AdminRules.luau")
	local EconomyConfig = loadModule("src/shared/Config/EconomyConfig.luau")
	local admin, other = Rules.USER_IDS[1], 12345
	assert(
		Rules.isAdmin(admin) and not Rules.isAdmin(other) and not Rules.isAdmin(0) and not Rules.isAdmin(-1),
		"accès"
	)
	assert(Rules.MAX_COINS <= EconomyConfig.MAX_SINGLE_GAIN, "don refusé par CurrencyService")
	assert(Rules.parse("Coins", other, 500).amount == 500 and Rules.parse("Stars", admin, 10).kind == "Stars", "dons")
	for _, value in { 0, -5, 1.5, 0 / 0, math.huge, "500", Rules.MAX_COINS + 1 } do
		assert(Rules.parse("Coins", other, value) == nil, `montant accepté : {value}`)
	end
	assert(Rules.parse("Coins", other, nil) == nil and Rules.parse("Coins", "x", 5) == nil, "types")
	assert(Rules.parse("Stars", other, Rules.MAX_STARS + 1) == nil, "trop d'Étoiles")
	assert(Rules.parse("Kick", other) and Rules.parse("Kick", admin) == nil, "un admin n'est pas expulsé")
	assert(Rules.parse("Ban", other, -1) and Rules.parse("Ban", other, 0) == nil, "durée de ban")
	assert(Rules.parse("Ban", admin, 1) == nil and Rules.parse("Reset", admin), "ban d'un admin, sa remise à zéro")
	assert(Rules.parse("Message", nil, "  Hello \n you ").text == "Hello you", "message")
	assert(Rules.parse("Message", nil, "  ") == nil and Rules.parse("Message", nil, 5) == nil, "message vide")
	assert(Rules.parse("Message", nil, string.rep("a", Rules.MAX_MESSAGE + 1)) == nil, "message trop long")
	assert(Rules.parse("Autre", other, 1) == nil and Rules.parse(nil, other, 1) == nil, "action inconnue")
end)
test("cadeau de remerciement : une seule fois, et jamais promis en échange d'un like", function()
	local ThanksConfig = loadModule("src/shared/Config/ThanksConfig.luau")
	local goal = ThanksConfig.CAPTURES
	assert(not ThanksConfig.isReady(goal - 1, false), "trop tôt")
	assert(ThanksConfig.isReady(goal, false) and ThanksConfig.isReady(goal + 500, false), "ancien joueur compris")
	assert(not ThanksConfig.isReady(goal, true), "déjà reçu")
	assert(ThanksConfig.STARS > 0 and ThanksConfig.STARS <= 50 and ThanksConfig.STARS % 1 == 0, "montant")
end)
test("succès : paliers croissants et atteignables, total d'Étoiles borné", function()
	local total = 0
	for _, def in AchievementConfig.ACHIEVEMENTS do
		local goal = 0
		for _, tier in def.tiers do
			assert(tier.goal > goal and tier.stars > 0 and tier.stars % 1 == 0, `paliers de {def.id}`)
			goal = tier.goal
			total += tier.stars
		end
		assert(string.find(def.text, "{n}", 1, true), `objectif absent du texte : {def.id}`)
	end
	-- Environ 15 % du prix de toute la Boutique : quelques cordes offertes, pas le catalogue
	assert(total <= 800, `{total} Étoiles offertes`)
	local function last(id)
		local list = AchievementConfig.BY_ID[id].tiers
		return list[#list].goal
	end
	local zones, secrets = 0, 0
	for _, zone in ZoneConfig.ZONES do
		zones += 1
		secrets += #zone.world.secrets
	end
	assert(last("Collections") <= zones and last("Parkour") <= zones and last("Secrets") <= secrets, "mondes")
	assert(last("Builder") <= BaseConfig.MAX_LEVEL, "niveau de base")
	assert(last("Trainer") <= loadModule("src/shared/Config/MonsterLevelConfig.luau").LEVEL_MAX, "niveau de monstre")
end)
test("succès : réclamés dans l'ordre, une seule fois ; sauvegarde corrompue bornée", function()
	local def = AchievementConfig.BY_ID.Hunter
	local claimed = {}
	assert(AchievementLogic.claimable(def, { captures = 24 }, claimed) == nil, "palier pas atteint")
	local stats = { captures = 100 }
	assert(AchievementLogic.countClaimable(stats, claimed) == 2, "deux paliers à réclamer")
	assert(AchievementLogic.claimable(def, stats, claimed) == def.tiers[1], "palier 1 d'abord")
	claimed.Hunter = 2
	assert(AchievementLogic.claimable(def, stats, claimed) == nil, "palier 3 pas atteint")
	assert(AchievementLogic.countClaimable(stats, claimed) == 0, "plus rien à réclamer")
	claimed.Hunter = #def.tiers
	assert(AchievementLogic.claimable(def, { captures = 1e9 }, claimed) == nil, "succès terminé")
	for _, bad in { -3, 0 / 0, "2" } do
		assert(AchievementLogic.claimedTiers(def, { Hunter = bad }) == 0, `sauvegarde {bad}`)
	end
	assert(AchievementLogic.claimedTiers(def, { Hunter = 99 }) == #def.tiers, "trop de paliers")
end)
test("progression : rareté minimale, série, plafond, réclamation", function()
	local state = {
		day = 0,
		bonusClaimed = false,
		list = {
			{ id = "CaptureRare2", progress = 0, claimed = false },
			{ id = "Streak3", progress = 0, claimed = false },
			{ id = "Pull1", progress = 0, claimed = false },
		},
	}
	MissionLogic.apply(state, { kind = "Capture", rarity = "Uncommon", streak = 1 })
	assert(state.list[1].progress == 0, "Peu commun compté pour Rare")
	MissionLogic.apply(state, { kind = "Capture", rarity = "Epic", streak = 2 })
	local done = MissionLogic.apply(state, { kind = "Capture", rarity = "Rare", streak = 5 })
	assert(state.list[1].progress == 2 and state.list[2].progress == 3, "progression")
	assert(#done == 2, "missions accomplies non signalées")
	MissionLogic.apply(state, { kind = "Pull", amount = 10 })
	assert(state.list[3].progress == 1, "plafond de la cible")
	assert(MissionLogic.canClaim(state, 1) == "ok", "réclamation refusée")
	assert(MissionLogic.canClaimBonus(state) == "notDone", "coffre avant les missions")
	for i = 1, 3 do
		state.list[i].claimed = true
	end
	assert(MissionLogic.canClaim(state, 1) == "claimed", "double réclamation")
	assert(MissionLogic.canClaimBonus(state) == "ok", "coffre refusé")
	for _, bad in { 0, 4, 1.5, -1, 0 / 0, "1" } do
		assert(MissionLogic.canClaim(state, bad) == "badIndex", `index {bad} accepté`)
	end
end)

print("\nBases individuelles")
test("prix croissants, définis pour chaque niveau, aucun après le maximum", function()
	local previous = 0
	for level = BaseConfig.FREE_LEVEL + 1, BaseConfig.MAX_LEVEL do
		local cost = BaseConfig.UPGRADE_COST[level]
		assert(typeof(cost) == "number" and cost % 1 == 0 and cost > previous, `prix du niveau {level}`)
		previous = cost
		assert(BaseConfig.LEVEL_DECOR[level], `décor du niveau {level}`)
	end
	assert(BaseLogic.nextCost(BaseConfig.MAX_LEVEL) == nil, "prix au-delà du maximum")
	assert(BaseLogic.nextCost(2) == BaseConfig.UPGRADE_COST[3], "prix du niveau 3")
end)
test("2e socle : offert par la vague 1, jamais vendu, jamais une baisse de niveau", function()
	assert(BaseConfig.FREE_WAVE == 1 and BaseConfig.FREE_LEVEL == 2, "vague 1 -> niveau 2")
	assert(BaseLogic.nextCost(1) == nil and BaseLogic.canUpgrade(1, 1e9) == "wave", "niveau 2 vendu")
	assert(BaseLogic.withFreeLevel(1, 0) == 1 and BaseLogic.withFreeLevel(1, 1) == 2, "vague 1")
	assert(BaseLogic.withFreeLevel(6, 50) == 6 and BaseLogic.withFreeLevel(0 / 0, 3) == 2, "niveau gardé ou réparé")
end)
test("niveau N = N socles ; niveaux corrompus bornés", function()
	for level = 1, BaseConfig.MAX_LEVEL do
		assert(BaseLogic.slotsFor(level) == level, `socles au niveau {level}`)
		assert(BaseLogic.isSlotUnlocked(level, level), `socle {level} verrouillé`)
		assert(not BaseLogic.isSlotUnlocked(level, level + 1), `socle {level + 1} ouvert`)
	end
	assert(BaseLogic.clampLevel(0 / 0) == 1 and BaseLogic.clampLevel("8") == 1, "valeur invalide")
	assert(BaseLogic.clampLevel(99) == BaseConfig.MAX_LEVEL and BaseLogic.clampLevel(-3) == 1, "bornes")
	assert(not BaseLogic.isSlotUnlocked(8, 1.5) and not BaseLogic.isSlotUnlocked(8, 0), "socle invalide")
end)
test("amélioration : solde insuffisant, exact, niveau maximal", function()
	local cost = BaseConfig.UPGRADE_COST[3]
	assert(BaseLogic.canUpgrade(2, cost - 1) == "funds", "solde insuffisant accepté")
	assert(BaseLogic.canUpgrade(2, cost) == "ok", "solde exact refusé")
	assert(BaseLogic.canUpgrade(BaseConfig.MAX_LEVEL, 1e9) == "max", "au-delà du maximum")
end)
test("monstres posés sauvegardés : socles verrouillés, espèces non possédées et doublons retirés", function()
	local saved = { ["1"] = "A", ["2"] = "B", ["3"] = "A", ["4"] = "C", ["9"] = "D" }
	local out = BaseLogic.sanitizePlacements(saved, 4, { A = true, B = true, D = true })
	assert(out[1] == "A" and out[2] == "B", "poses valides perdues")
	assert(out[3] == nil, "doublon gardé")
	assert(out[4] == nil, "espèce non possédée gardée")
	assert(out[9] == nil, "socle verrouillé gardé")
	assert(BaseLogic.sanitizePlacements(saved, 1, { A = true })[2] == nil, "socle 2 au niveau 1")
end)

test(
	"monstre payant : 150 % exactement du meilleur monstre, quels que soient sa rareté, son niveau et sa zone",
	function()
		for _, rarity in { "Common", "Epic", "Secret" } do
			for level = 1, 10, 3 do
				for rank = 1, 6 do
					local best = BattleLogic.defenderStats(rarity, level, "Prismatic", rank)
					local stats = PaidMonster.statsFrom(best)
					near(BattleLogic.power(stats) / BattleLogic.power(best), 1.5, 1e-9, "puissance")
					assert(
						stats.range == best.range and stats.cooldown == best.cooldown,
						"portée et cadence du meilleur"
					)
				end
			end
		end
		local alone = PaidMonster.statsFrom(nil)
		near(alone.damage, BattleConfig.DEFENDERS.Common.damage * 1.5, 1e-9, "aucun monstre capturé")
		assert(AttackConfig.areaOf(PAID_ID) == 8, "zone d'effet")
	end
)

test("monstres payants : un seul à −20 % à la fois, chacun son tour, deux jours chacun", function()
	local list = PaidMonsterConfig.MONSTERS
	assert(#list >= 2 and #list <= PaidMonsterConfig.MAX_MONSTERS, "rotation")
	local span = 2 * 86400
	local seen, ids = {}, {}
	for _, def in list do
		assert(not ids[def.id] and def.price > 0 and def.price * 80 % 100 == 0, `{def.id} : doublon ou prix non entier`)
		ids[def.id] = true
	end
	for turn = -3, 3 * #list do -- horloge en avance comprise
		local start = PaidMonsterConfig.OFFER_START + turn * span
		local offer = PaidMonster.offer(start)
		assert(offer.endsAt == start + span and PaidMonster.offer(offer.endsAt - 1).id == offer.id, "durée")
		assert(PaidMonster.offer(offer.endsAt).id == offer.nextId and offer.nextId ~= offer.id, "suivant annoncé")
		for _, def in list do
			local expected = if def.id == offer.id then def.price * 0.8 else def.price
			assert(PaidMonster.priceAt(def.id, start) == expected, def.id)
			assert(PaidMonster.priceAt(def.id, offer.endsAt - 1) == expected, def.id)
		end
		if turn >= 0 then
			seen[offer.id] = (seen[offer.id] or 0) + 1
		end
	end
	for _, def in list do
		assert(seen[def.id] >= 3, `{def.id} : jamais en offre`)
		assert(AttackConfig.areaOf(def.id) == 8 and AttackConfig.COMBOS[def.id], `{def.id} : attaques`)
	end
	assert(PaidMonster.priceAt("Falotin", 0) == nil and PaidMonster.get(12) == nil, "monstre jamais vendu")
end)

test("monstres exclusifs : aucune attaque longue partagée", function()
	local moves, names = {}, {}
	for id, combos in AttackConfig.COMBOS do
		for _, combo in combos do
			assert(not moves[combo.move] and not names[combo.id], `{id} : {combo.id} déjà utilisée`)
			moves[combo.move], names[combo.id] = true, true
		end
	end
end)

-- Niveaux des espèces et équilibrage (simulateur du champ de bataille)
local MonsterLevelConfig = loadModule("src/shared/Config/MonsterLevelConfig.luau")
local MonsterLevelLogic = loadModule("src/shared/Modules/MonsterLevelLogic.luau")
local BattleSim = loadModule("src/shared/Modules/BattleSim.luau")
local LEVEL_RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

test("défenseurs : niveau 1 = stats de base, croissants par niveau, niveaux invalides bornés", function()
	for _, rarity in LEVEL_RARITIES do
		local base = BattleConfig.DEFENDERS[rarity]
		assert(BattleLogic.defenderStats(rarity, 1) == base, `niveau 1 {rarity}`)
		local previous = base
		for level = 2, MonsterLevelConfig.LEVEL_MAX do
			local stats = BattleLogic.defenderStats(rarity, level)
			assert(stats.damage > previous.damage, `dégâts {rarity} {level}`)
			assert(stats.range >= previous.range, `portée {rarity} {level}`)
			assert(stats.cooldown <= previous.cooldown and stats.cooldown > 0, `recharge {rarity} {level}`)
			previous = stats
		end
		local top = BattleLogic.defenderStats(rarity, MonsterLevelConfig.LEVEL_MAX)
		assert(BattleLogic.defenderStats(rarity, 99).damage == top.damage, `au-delà du max {rarity}`)
		assert(BattleLogic.defenderStats(rarity, -4) == base, `sous 1 {rarity}`)
	end
end)
test("niveaux des espèces : EXP croissante, montée automatique exacte", function()
	local previousGain = 0
	for _, rarity in LEVEL_RARITIES do
		local gain = MonsterLevelLogic.captureXp(rarity, 1)
		assert(gain > previousGain, `une rareté plus haute doit rapporter plus d'EXP ({rarity})`)
		previousGain = gain
		local previousXp = 0
		for level = 1, MonsterLevelConfig.LEVEL_MAX - 1 do
			local xp = MonsterLevelLogic.nextXp(rarity, level) :: number
			assert(xp > previousXp and xp == math.floor(xp), `EXP {rarity} {level}`)
			previousXp = xp
		end
		assert(MonsterLevelLogic.nextXp(rarity, MonsterLevelConfig.LEVEL_MAX) == nil, `EXP max {rarity}`)
	end
	assert(MonsterLevelLogic.captureXp("Common", nil) == MonsterLevelLogic.captureXp("Common", 1), "sans palier")
	assert(MonsterLevelLogic.captureXp("Common", -2) == MonsterLevelLogic.captureXp("Common", 1), "palier négatif")
	local need = MonsterLevelLogic.nextXp("Common", 1) :: number
	local level, rest = MonsterLevelLogic.addXp("Common", 1, 0, need - 1)
	assert(level == 1 and rest == need - 1, "niveau monté trop tôt")
	level, rest = MonsterLevelLogic.addXp("Common", 1, need - 1, 1)
	assert(level == 2 and rest == 0, "EXP exacte refusée")
	level, rest = MonsterLevelLogic.addXp("Common", 1, 0, need + (MonsterLevelLogic.nextXp("Common", 2) :: number) + 5)
	assert(level == 3 and rest == 5, "plusieurs niveaux d'un coup")
	level, rest = MonsterLevelLogic.addXp("Common", 1, 0, 1e9)
	assert(level == MonsterLevelConfig.LEVEL_MAX and rest == 0, "niveau maximal")
	level, rest = MonsterLevelLogic.addXp("Common", 4, 7, -50)
	assert(level == 4 and rest == 7, "EXP négative")
	assert(MonsterLevelLogic.teamShare(100, 4) == 25 and MonsterLevelLogic.teamShare(3, 8) == 1, "partage")
	assert(MonsterLevelLogic.teamShare(100, 0) == 0 and MonsterLevelLogic.teamShare(0, 3) == 0, "partage vide")
	assert(MonsterLevelLogic.clampProgress(0 / 0) == 0 and MonsterLevelLogic.clampProgress("9") == 0, "EXP corrompue")
	assert(MonsterLevelLogic.clampLevel(0 / 0) == 1 and MonsterLevelLogic.clampLevel("3") == 1, "corrompu")
	assert(MonsterLevelLogic.clampLevel(42) == MonsterLevelConfig.LEVEL_MAX, "borne haute")
end)

-- Peuplement des îles
local SpawnConfig = loadModule("src/shared/Config/SpawnConfig.luau")
local SpawnLogic = loadModule("src/shared/Modules/SpawnLogic.luau")

test("îles : toutes les raretés partout, de plus en plus rares et plus d'EXP avec le palier", function()
	local previousRare, previousXp = 0, 0
	for _, tierId in { "Beginner", "Intermediate", "Advanced", "Landmark" } do
		local tier = SpawnConfig.TIERS[tierId]
		local total = 0
		for _, rarity in LEVEL_RARITIES do
			assert((tier.rarityWeights[rarity] or 0) > 0, `{tierId} : {rarity} absent`)
			total += tier.rarityWeights[rarity]
		end
		near(total, 1000, 1e-9, `somme {tierId}`)
		local rare = tier.rarityWeights.Legendary + tier.rarityWeights.Mythic + tier.rarityWeights.Secret
		assert(rare > previousRare and tier.xpMultiplier > previousXp, `palier {tierId}`)
		assert(tier.maxMonsters >= 10, `cap {tierId}`)
		previousRare, previousXp = rare, tier.xpMultiplier
	end
end)
test("îles : poids partagé entre monstres de même rareté, fréquences = chances affichées", function()
	local monsters = {
		{ id = "a", rarity = "Common" },
		{ id = "b", rarity = "Common" },
		{ id = "c", rarity = "Rare" },
		{ id = "d", rarity = "Secret" },
	}
	local tier = SpawnConfig.TIERS.Landmark
	local weights = SpawnLogic.weights(monsters, tier)
	near(weights.a + weights.b, tier.rarityWeights.Common, 1e-9, "communs")
	local odds = SpawnLogic.odds(monsters, tier)
	near(odds.a + odds.b + odds.c + odds.d, 1, 1e-9, "somme")
	local rng, counts, draws = seededRng(77), { a = 0, b = 0, c = 0, d = 0 }, 200000
	for _ = 1, draws do
		local picked = WeightedRandom.pick(monsters, function(m)
			return weights[m.id]
		end, rng)
		counts[picked.id] += 1
	end
	for id, chance in odds do
		near(counts[id] / draws, chance, 5 * math.sqrt(chance * (1 - chance) / draws), id)
	end
end)

-- Objectifs d'équilibrage (simulation déterministe) : changer les formules sans les respecter casse la CI.
-- Recalibrer avec tools/sim/calibrate, puis ajuster ces bornes avec le porteur du projet.
local function simRng(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end
local FOREST = { "Secret", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }
local BALANCE_TARGETS = {
	{ name = "1 Commun niv. 1", rarities = { "Common" }, level = 1, min = 3, max = 6 },
	{ name = "C+PC+R niv. 3", rarities = { "Rare", "Uncommon", "Common" }, level = 3, min = 10, max = 16 },
	-- Au-delà de la vague 20, les PV suivent la puissance des zones : la Forêt seule ne suffit plus
	{ name = "Forêt niv. 5", rarities = FOREST, level = 5, min = 38, max = 50 },
	{ name = "Forêt niv. 10", rarities = FOREST, level = 10, min = 52, max = 66 },
	{ name = "rang 3 niv. 5", rarities = FOREST, level = 5, rank = 3, min = 60, max = 76 },
	{ name = "rang 6 niv. 5", rarities = FOREST, level = 5, rank = 6, min = 96, max = 112 },
	{ name = "rang 6 niv. 10", rarities = FOREST, level = 10, rank = 6, min = 117, max = 120 },
}
test("équilibrage : vague atteinte par composition dans les objectifs", function()
	for _, target in BALANCE_TARGETS do
		local defenders = BattleSim.defendersFor(target.rarities, target.level, nil, nil, target.rank)
		local result = BattleSim.campaign(defenders, simRng(12345), target.max + 5)
		assert(
			result.maxWave >= target.min and result.maxWave <= target.max,
			`{target.name} : vague {result.maxWave} (objectif {target.min}..{target.max})`
		)
	end
end)
-- Mode Infini : départ au niveau 1, plus l'équipe est forte plus la partie est longue ; aucune n'est invincible (tools/sim/infinite_sim)
local OP_TEAM = { "Secret", "Secret", "Secret", "Secret", "Secret", "Secret", "Mythic", "Mythic" }
local INFINITE_TARGETS = {
	{
		name = "débutant",
		rarities = { "Uncommon", "Common", "Common" },
		level = 2,
		rank = 1,
		min = 4,
		max = 13,
		from = 1,
		to = 30,
	},
	{ name = "Forêt niv. 5", rarities = FOREST, level = 5, rank = 1, min = 24, max = 40, from = 35, to = 55 },
	{ name = "rang 3 niv. 5", rarities = FOREST, level = 5, rank = 3, min = 40, max = 56, from = 58, to = 75 },
	{ name = "rang 6 niv. 10", rarities = FOREST, level = 10, rank = 6, min = 70, max = 92, from = 110, to = 121 },
	{ name = "6 Secret niv. 10", rarities = OP_TEAM, level = 10, rank = 6, min = 80, max = 102, from = 122, to = 141 },
	{
		name = "Prismatique",
		rarities = OP_TEAM,
		level = 10,
		rank = 6,
		mutation = "Prismatic",
		min = 85,
		max = 110,
		from = 142,
		to = 160,
	},
}
test("infini : boss jamais plus faibles qu'en Campagne", function()
	local InfiniteConfig = loadModule("src/shared/Config/InfiniteConfig.luau")
	for zone = 1, 6 do
		local wave = zone * 20
		local campaign = BattleDifficulty.campaignBoss(wave)
		local boss = BattleDifficulty.infiniteBosses(wave, InfiniteConfig.BOSS_FINAL_EVERY)[1]
		assert(boss.family == campaign.family, `famille, vague {wave}`)
		assert(boss.hp >= campaign.hp * 0.999, `vague {wave} : {boss.hp} contre {campaign.hp}`)
	end
end)
test("infini : Étoiles tous les 20 niveaux, une seule fois par palier, annonce = versé", function()
	local atOnce, milestones = BattleRewards.infiniteStars(125, 0) -- plusieurs paliers en attente : tout d'un coup
	assert(milestones == 6, "paliers au niveau 125")
	local total, paid = 0, 0
	for level = 1, 125 do
		local nextLevel, nextStars = BattleRewards.nextInfiniteStars(paid)
		local stars, reached = BattleRewards.infiniteStars(level + 0.9, paid)
		assert((stars > 0) == (level == nextLevel), `niveau {level}`)
		assert(stars == 0 or stars == nextStars, `annonce, niveau {level}`)
		total += stars
		paid = reached
	end
	assert(total == atOnce and total <= 150, `{total} contre {atOnce}`)
	-- Rejouer, même plus bas, ne paie rien et n'efface rien
	local again, kept = BattleRewards.infiniteStars(40, 6)
	assert(again == 0 and kept == 6, "déjà payés")
	assert((BattleRewards.infiniteStars(999, 48)) == 50, "plafond")
end)
test("classement mondial : joueurs présents à jour, comptes masqués, zéros exclus, ordre stable", function()
	local LeaderboardConfig = loadModule("src/shared/Config/LeaderboardConfig.luau")
	local LeaderboardLogic = loadModule("src/shared/Modules/LeaderboardLogic.luau")
	local world = {
		{ userId = 1, value = 900 },
		{ userId = 2, value = 500 },
		{ userId = 3, value = 500 },
		{ userId = 4, value = 100 },
		{ userId = 9, value = 5000 },
	}
	-- 1 a dépensé ses pièces, 5 vient de battre tout le monde, 6 n'a rien, 9 est masqué
	local top = LeaderboardLogic.top(world, { [1] = 50, [5] = 1000, [6] = 0 }, { 9 }, 4)
	local ids = {}
	for _, entry in top do
		table.insert(ids, entry.userId)
	end
	assert(table.concat(ids, ",") == "5,2,3,4", table.concat(ids, ","))
	assert(#LeaderboardLogic.top({}, {}, {}, 5) == 0, "vide")
	local data = { coins = 12.7, totalCaptures = 3, bestStreak = 2, infinite = { bestLevel = 41 } }
	for stat, expected in { coins = 12, captures = 3, streak = 2, endless = 41 } do
		assert(table.find(LeaderboardConfig.STATS, stat), stat)
		assert(LeaderboardLogic.valueOf(data, stat) == expected, stat)
	end
end)
test("infini : seul un boss battu fait monter le niveau de reprise", function()
	-- Équipe dépassée : elle survit quelques instants, sans battre de boss, et repart du même niveau
	local weak = BattleSim.infinite(BattleSim.defendersFor({ "Common" }, 1), simRng(678), 600, nil, nil, 60)
	assert(weak.start == 60 and weak.bosses == 0 and weak.cleared == 60, `équipe faible : {weak.cleared}`)
	local strong = BattleSim.infinite(BattleSim.defendersFor({ "Secret", "Secret" }, 10), simRng(678), 200, nil, nil, 5)
	assert(strong.start == 5 and strong.bosses > 0, "aucun boss battu")
	assert(strong.cleared > 5 and strong.cleared <= math.floor(strong.level) + 1, `équipe forte : {strong.cleared}`)
end)
test("corde du mode Infini : à la portée de la meilleure équipe, pas d'une équipe ordinaire", function()
	local secrets = { "Secret", "Secret", "Secret", "Secret", "Secret", "Secret", "Mythic", "Mythic" }
	local function reach(mutation, exclusives)
		local defenders = BattleSim.defendersFor(secrets, 10, mutation, nil, 6)
		for slot, power in exclusives do
			defenders[slot] = table.clone(defenders[1])
			defenders[slot].damage *= power
			defenders[slot].area = 8
		end
		return BattleSim.infinite(defenders, simRng(678), 10800)
	end
	local best = reach("Prismatic", { [7] = 1.5, [8] = 1.25 })
	local usual = reach(nil, {})
	for id, style in PremiumConfig.STYLES do
		local level = style.earnedLevel
		if level then
			assert(best.level >= level, `{id} : impossible ({best.level})`)
			assert(usual.level < level, `{id} : trop facile ({usual.level})`)
		end
	end
end)
-- Un test par équipe : ils se répartissent entre les parts de la suite (les simulations sont longues).
-- Les fourchettes de niveaux ne se chevauchent pas : une équipe plus forte va toujours plus loin.
for index, target in INFINITE_TARGETS do
	test(`équilibrage : survie en mode Infini, {target.name}`, function()
		local team = BattleSim.defendersFor(target.rarities, target.level, target.mutation, nil, target.rank)
		local result = BattleSim.infinite(team, simRng(678), 10800)
		local minutes = result.time / 60
		assert(minutes >= target.min and minutes <= target.max, `{minutes} min`)
		assert(result.level >= target.from and result.level <= target.to, `niveau {result.level}`)
		assert(index == 1 or target.from > INFINITE_TARGETS[index - 1].to, "fourchettes")
	end)
end
-- Demande du porteur : le niveau 140 se bat avec 6 Secret + 2 Mythique niv. 10, tous au moins Géants, sans monstre payant
test("équilibrage : 6 Secret + 2 Mythique Géants niv. 10 battent le niveau 140, pas sans mutation", function()
	local AttackShots = loadModule("src/shared/Modules/AttackShots.luau")
	local function reached(mutation: string?, seed: number): number
		local team = {}
		for id, rarity in
			{
				ParadoxWyrm = "Secret",
				GalaxyDragon = "Secret",
				FrostfireLich = "Secret",
				AuroraPhoenix = "Secret",
				PyramidWyrm = "Secret",
				PrimordialWyrm = "Secret",
				VoidSovereign = "Mythic",
				ConstellationSeraph = "Mythic",
			}
		do
			local stats = BattleLogic.defenderStats(rarity, 10, mutation, 6)
			table.insert(team, {
				id = id,
				damage = stats.damage,
				range = stats.range,
				cooldown = stats.cooldown,
				mutation = mutation,
				area = AttackConfig.areaOf(id),
				delay = AttackShots.impactDelay(id, stats.cooldown, 30),
			})
		end
		table.sort(team, function(a, b) -- ordre fixe des socles
			return a.id < b.id
		end)
		return BattleSim.infinite(team, simRng(seed), 10800).level
	end
	for _, seed in { 678, 91, 4242 } do
		local giant = reached("Giant", seed)
		assert(giant >= 141, `Géant, graine {seed} : {giant}`)
	end
	local plain = reached(nil, 678)
	assert(plain < 141, `sans mutation : {plain}`)
end)
test("équilibrage : vagues 1 à 3 gagnées avec 2 Commun niv. 1 (un seul pour la vague 1)", function()
	for wave = 1, 3 do
		local team = if wave == 1 then { "Common" } else { "Common", "Common" }
		for seed = 1, 20 do
			local result = BattleSim.campaignWave(BattleSim.defendersFor(team, 1), wave, simRng(1000 * seed))
			assert(result.won, `vague {wave}, graine {seed}`)
		end
	end
end)
-- Vrais monstres (dégâts de zone et délais compris), collections complètes (rang 6)
local FINAL_TEAM = {
	{ "ParadoxWyrm", "Secret" },
	{ "GalaxyDragon", "Secret" },
	{ "FrostfireLich", "Secret" },
	{ "AuroraPhoenix", "Secret" },
	{ "VoidSovereign", "Mythic" },
	{ "CipherLeviathan", "Legendary" },
	{ "RiftMantis", "Epic" },
	{ "VoidSentinel", "Rare" },
	{ "ShardChameleon", "Uncommon" },
}
test("équilibrage : la vague 120 demande 4 Secret et la Dimension au niveau 5", function()
	local AttackShots = loadModule("src/shared/Modules/AttackShots.luau")
	local function wins(secrets: number, level: number): number
		local team = {}
		for index, entry in FINAL_TEAM do
			if (index <= secrets or index > 4) and #team < 8 then
				local stats = BattleLogic.defenderStats(entry[2], level, nil, 6)
				table.insert(team, {
					damage = stats.damage,
					range = stats.range,
					cooldown = stats.cooldown,
					area = AttackConfig.areaOf(entry[1]),
					delay = AttackShots.impactDelay(entry[1], stats.cooldown, 30),
				})
			end
		end
		local count = 0
		for seed = 1, 10 do
			if BattleSim.campaignWave(team, 120, simRng(1000 * seed + 120)).won then
				count += 1
			end
		end
		return count
	end
	local full, three, low = wins(4, 5), wins(3, 5), wins(4, 4)
	assert(full >= 8, `4 Secret niv. 5 : {full}/10`)
	assert(three <= 2, `3 Secret niv. 5 : {three}/10`)
	assert(low <= 2, `4 Secret niv. 4 : {low}/10`)
end)
local ZonePower = loadModule("src/shared/Modules/ZonePower.luau")
local PowerZones = loadModule("src/shared/Config/ZoneConfig.luau").getOrdered()
test("puissance par zone : rang de la zone, collections complètes en chaîne", function()
	assert(#PowerZones == BattleConfig.ZONE_POWER_RANKS, "un rang par zone")
	local first, second, third = PowerZones[1].id, PowerZones[2].id, PowerZones[3].id
	for index, zone in PowerZones do
		assert(ZonePower.rank(zone.id) == index and ZonePower.rank(zone.id, {}) == index, `rang {zone.id}`)
	end
	assert(ZonePower.rank(first, { [first] = true }) == 2, "Forêt complète")
	assert(ZonePower.rank(first, { [second] = true }) == 1, "la collection d'une autre zone ne suffit pas")
	assert(ZonePower.rank(first, { [first] = true, [third] = true }) == 2, "chaîne interrompue")
	local all = {}
	for _, zone in PowerZones do
		all[zone.id] = true
	end
	assert(ZonePower.rank(first, all) == #PowerZones and ZonePower.rank(third, all) == #PowerZones, "tout complet")
	assert(ZonePower.rank("Inconnue", all) == 1, "zone inconnue")
end)
test("puissance par zone : dégâts seulement, PV des ennemis à la même échelle", function()
	local base = BattleLogic.defenderStats("Rare", 4)
	for rank = 1, BattleConfig.ZONE_POWER_RANKS do
		local stats = BattleLogic.defenderStats("Rare", 4, nil, rank)
		near(stats.damage, base.damage * BattleConfig.ZONE_POWER ^ (rank - 1), 1e-6, `dégâts rang {rank}`)
		assert(stats.range == base.range and stats.cooldown == base.cooldown, `portée et cadence {rank}`)
	end
	assert(BattleLogic.zoneMultiplier(nil) == 1 and BattleLogic.zoneMultiplier(0 / 0) == 1, "rang invalide")
	assert(BattleLogic.zoneMultiplier(99) == BattleLogic.zoneMultiplier(BattleConfig.ZONE_POWER_RANKS), "rang borné")
	for index = 1, BattleConfig.ZONE_POWER_RANKS do
		local factor = BattleDifficulty.zoneFactor(BattleDifficulty.campaignStrength(index * 20))
		near(factor, BattleConfig.ZONE_POWER ^ (index - 1), 1e-6, `fin de la zone {index}`)
	end
	local previous = 0
	for wave = 1, 200 do
		local factor = BattleDifficulty.zoneFactor(BattleDifficulty.campaignStrength(wave))
		assert(factor >= previous and factor <= BattleConfig.ZONE_POWER ^ 5 + 1e-6, `vague {wave}`)
		previous = factor
	end
end)
test("monstres sauvages : durée de vie, plus longue pour les plus rares", function()
	for _, rarity in { "Common", "Uncommon", "Rare", "Epic" } do
		assert(SpawnConfig.lifetimeOf(rarity) == 180, rarity)
	end
	for _, rarity in { "Legendary", "Mythic", "Secret" } do
		assert(SpawnConfig.lifetimeOf(rarity) == 300, rarity)
	end
end)
test("équilibrage : simulation déterministe, niveaux utiles", function()
	local defenders = BattleSim.defendersFor(FOREST, 5)
	local a = BattleSim.campaign(defenders, simRng(7), 80)
	local b = BattleSim.campaign(defenders, simRng(7), 80)
	assert(a.maxWave == b.maxWave and a.failedBy == b.failedBy, "même graine, résultat différent")
	local low = BattleSim.campaign(BattleSim.defendersFor(FOREST, 1), simRng(7), 80)
	assert(low.maxWave < a.maxWave, "monter de niveau ne fait pas tenir plus longtemps")
end)

-- Mutations
local mutationState = 2024
local mutationRng = {
	NextNumber = function()
		mutationState = (mutationState * 16807) % 2147483647
		return mutationState / 2147483647
	end,
}
test("mutations : poids sur 1 000, chances affichées = poids", function()
	local total = MutationConfig.NONE_WEIGHT
	local seen = {}
	for _, def in MutationConfig.MUTATIONS do
		assert(def.weight > 0 and not seen[def.id] and def.id ~= "" and #def.id <= 32, def.id)
		seen[def.id] = true
		total += def.weight
		assert(math.abs(MutationLogic.odds()[def.id] - def.weight / 1000) < 1e-9, `chance {def.id}`)
	end
	assert(total == 1000, `total {total}`)
end)
test("mutations : fréquences réelles = chances affichées", function()
	local draws = 200000
	local counts = {}
	for _ = 1, draws do
		local id = MutationLogic.roll(mutationRng)
		counts[id] = (counts[id] or 0) + 1
	end
	for id, chance in MutationLogic.odds() do
		local sigma = math.sqrt(chance * (1 - chance) / draws)
		local real = (counts[id] or 0) / draws
		assert(math.abs(real - chance) <= 5 * sigma, `"{id}" : {real} au lieu de {chance}`)
	end
end)
test("mutations : collection et mutation active", function()
	local collection = {}
	local isNew, first = MutationLogic.record(collection, "Falotin", "Golden")
	assert(isNew and first, "première mutation")
	isNew, first = MutationLogic.record(collection, "Falotin", "Golden")
	assert(not isNew and not first and collection.Falotin.Golden == 2, "doublon")
	isNew, first = MutationLogic.record(collection, "Falotin", "Giant")
	assert(isNew and not first and MutationLogic.countOwned(collection, "Falotin") == 2, "deuxième mutation")
	assert(not MutationLogic.record(collection, "Falotin", "Inconnue"), "identifiant inconnu enregistré")
	assert(not MutationLogic.record(collection, "Falotin", ""), "monstre normal enregistré")
	assert(MutationLogic.active(collection, { Falotin = "Golden" }, "Falotin") == "Golden", "active")
	assert(MutationLogic.active(collection, { Falotin = "Prismatic" }, "Falotin") == "", "non possédée")
	assert(MutationLogic.active(collection, { Falotin = 3 }, "Falotin") == "", "valeur corrompue")
	assert(MutationLogic.active(collection, {}, "Autre") == "", "sans choix")
end)
test("mutations : stats, taille et effets des coups", function()
	local base = BattleLogic.defenderStats("Common", 1)
	assert(BattleLogic.defenderStats("Common", 1, "") == base, "sans mutation")
	assert(math.abs(BattleLogic.defenderStats("Common", 1, "Prismatic").damage - base.damage * 1.75) < 1e-9, "prisme")
	assert(MutationLogic.scaleFor("Giant", 4) == 1.4 and MutationLogic.scaleFor("Golden", 4) == 1, "taille")
	assert(MutationLogic.scaleFor("Giant", 20) == 1.2 and MutationLogic.scaleFor("Giant", 40) == 1, "taille bornée")
	assert(MutationLogic.ignoresArmor("Spectral") and not MutationLogic.ignoresArmor(""), "résistance")

	local status = MutationLogic.newStatus()
	MutationLogic.applyHit(status, "Frozen", 10)
	assert(MutationLogic.speedFactor(status, false) == 0.8 and MutationLogic.speedFactor(status, true) == 0.9, "gel")
	MutationLogic.stepStatus(status, 2)
	assert(MutationLogic.speedFactor(status, false) == 1, "le ralentissement se termine")

	MutationLogic.applyHit(status, "Burning", 10)
	MutationLogic.applyHit(status, "Burning", 5) -- plus faible : prolonge sans affaiblir ni cumuler
	local burned = 0
	for _ = 1, 50 do
		burned += MutationLogic.stepStatus(status, 0.1)
	end
	assert(math.abs(burned - 10 * MutationConfig.BURN_SHARE) < 1e-6, `brûlure {burned}`)
end)
test("mutations : utiles au combat sans casser la progression", function()
	-- Comparées en force : une vague de Campagne vaut moins qu'un point de force
	local strength = BattleDifficulty.campaignStrength
	local normal = BattleSim.campaign(BattleSim.defendersFor(FOREST, 5), simRng(12345), 150).maxWave
	for _, def in MutationConfig.MUTATIONS do
		local mutated = BattleSim.campaign(BattleSim.defendersFor(FOREST, 5, def.id), simRng(12345), 150).maxWave
		print(`   équipe entière {def.id} : vague {mutated} (normale {normal})`)
		assert(
			mutated >= normal and strength(mutated) <= strength(normal) + 20,
			`{def.id} : vague {mutated} (normale {normal})`
		)
	end
end)

test("parcours : checkpoints dans l'ordre, arrivée une seule fois", function()
	local function check(current, index, expected, expectedStep)
		local reached, step = ParkourLogic.advance(current, index, 4)
		assert(reached == expected and step == expectedStep, `{current} -> {index} : {reached} {step}`)
	end
	check(nil, 0, 0, "Start")
	check(0, 0, 0, "None")
	check(0, 1, 1, "Checkpoint")
	check(1, 1, 1, "None")
	check(3, 0, 3, "None") -- revenir au départ ne fait rien perdre
	check(3, 2, 3, "None")
	check(3, 4, 4, "Finish")
	check(1, 4, 1, "Skipped") -- arrivée sans les checkpoints : refusée
	check(nil, 4, nil, "Skipped") -- arrivée depuis l'île
	check(nil, 1, nil, "Skipped")
end)

test("parcours : geysers et lave, un cycle régulier avec avertissement", function()
	local Timing = loadModule("src/shared/Modules/ParkourTiming.luau")
	local counts = { Idle = 0, Warning = 0, Active = 0 }
	local previous = nil
	for i = 0, 3199 do -- un cycle de 3,2 s, par millième
		local phase = Timing.phase(i / 1000, 3.2, 0.8, 0.9, 0)
		counts[phase] += 1
		if phase == "Active" and previous ~= "Active" then
			assert(previous == "Warning", "éruption sans avertissement")
		end
		previous = phase
	end
	assert(math.abs(counts.Active - 800) <= 1 and math.abs(counts.Warning - 900) <= 1, "durées")
	assert(Timing.phase(1e9 + 3, 3.2, 0.8, 0.9, 0) == Timing.phase(1e9 + 3 + 3.2, 3.2, 0.8, 0.9, 0), "périodique")
	assert(Timing.phase(0, 3.2, 0.8, 0.9, 3) == "Active" and Timing.phase(0, 3.2, 0.8, 0.9, 0) == "Idle", "décalage")
	assert(Timing.phase(12.3, 0, 0, 0.6, 0) == "Active", "une mare brûle toujours")
end)

test("parcours : nuages sans à-coup, et toujours une dalle sur deux présente", function()
	local Timing = loadModule("src/shared/Modules/ParkourTiming.luau")
	local last = Timing.sway(0, 5, 0)
	for i = 1, 1200 do -- 20 s à 60 images/s
		local now = Timing.sway(i / 60, 5, 0)
		assert(math.abs(now) <= 1 and math.abs(now - last) < 0.03, "à-coup")
		last = now
	end
	assert(math.abs(Timing.sway(1.25, 5, 0) - 1) < 1e-6 and Timing.sway(3, 0, 0) == 0, "amplitude")
	-- Dimension : deux dalles décalées de 2,5 s sur 5 ne manquent jamais en même temps
	for i = 0, 4999 do
		local a = Timing.phase(i / 1000, 5, 1.8, 0.9, 0)
		local b = Timing.phase(i / 1000, 5, 1.8, 0.9, 2.5)
		assert(a ~= "Active" or b ~= "Active", "aucune dalle")
	end

	-- Dalles voisines (décalées de -1,25 s) : il faut une vraie fenêtre où l'on quitte l'une et atteint l'autre (vol 0,9 s)
	local window = 0
	for i = 0, 499 do
		local t = i / 100
		if Timing.phase(t, 5, 1.8, 0, 0) ~= "Active" and Timing.phase(t + 0.9, 5, 1.8, 0, 3.75) ~= "Active" then
			window += 0.01
		end
	end
	assert(window > 2, `fenêtre de saut trop courte : {window} s`)
end)

test("zones hautes : chacune ouverte au prix du plan, avec le grappin vendu au même prix", function()
	local text = fs.readFile("src/shared/Config/ZoneConfig.luau")
	local Store = loadModule("src/shared/Config/GrappleStoreConfig.luau")
	local plan = {
		FrozenMountains = { "cost = 30000, requiredWave = 40", "coinMultiplier = 5,", "Frost" },
		SkyIslands = { "cost = 120000, requiredWave = 80", "coinMultiplier = 20,", "Astral" },
		MysteryDimension = { "cost = 270000, requiredWave = 100", "coinMultiplier = 40,", "Destiny" },
	}
	for id, expected in plan do
		local zone = text:match(`\n\t{id} = \{(.-)\n\t\},\n`)
		assert(zone, `zone {id} introuvable`)
		assert(zone:find(expected[1], 1, true) and zone:find(expected[2], 1, true), id)
		local offer = Store.getOffer(expected[3])
		assert(offer.zone == id and zone:find(`cost = {offer.price},`, 1, true), `grappin de {id}`)
	end
end)

test("parcours en aperçu : jamais pour un monde qui a déjà sa zone", function()
	-- ZoneConfig utilise Vector3 (API Roblox) : lu comme du texte
	local text = fs.readFile("src/shared/Config/ZoneConfig.luau")
	local list = text:match("PREVIEW_PARKOURS = table.freeze%((.-)%} ::")
	assert(list, "liste introuvable")
	for folder in list:gmatch('folder = "(%w+)"') do
		local _, count = text:gsub(`folder = "{folder}"`, "")
		assert(count == 1, `{folder} : déjà le monde d'une zone, à retirer des aperçus`)
	end
end)

test("Volcan : ouverture et gains du plan de progression, zone vendue par le magasin", function()
	-- ZoneConfig utilise Vector3 (API Roblox) : lu comme du texte
	local text = fs.readFile("src/shared/Config/ZoneConfig.luau")
	local volcano = text:match("\n\tVolcano = {(.-)\n\t},\n")
	assert(volcano, "zone Volcano introuvable")
	assert(volcano:find("cost = 60000, requiredWave = 60", 1, true), "ouverture")
	assert(volcano:find("coinMultiplier = 10,", 1, true), "multiplicateur")
	local offer = loadModule("src/shared/Config/GrappleStoreConfig.luau").getOffer("Ember")
	assert(offer.zone == "Volcano" and offer.price == 60000, "grappin de la zone")
end)

test("magasin de grappins : un par zone, prix croissants", function()
	local Store = loadModule("src/shared/Config/GrappleStoreConfig.luau")
	local ids, zones, lastPrice = {}, {}, 0
	for _, offer in Store.OFFERS do
		assert(not ids[offer.id] and not zones[offer.zone], `doublon : {offer.id}`)
		ids[offer.id], zones[offer.zone] = true, true
		assert(offer.price % 1 == 0 and offer.price > lastPrice, `prix : {offer.id}`)
		lastPrice = offer.price
		assert(Store.getZoneGrapple(offer.zone) == offer.id and Store.getOffer(offer.id) == offer, offer.id)
	end
	assert(ids[Store.REFERENCE_GRAPPLE] and Store.getOffer("Starter") == nil)
	assert(Store.getZoneGrapple("Inconnue") == Store.REFERENCE_GRAPPLE and Store.getZoneGrapple(nil) == "Vine")
end)

test("capture : le grappin de la zone vaut celui de référence, l'ancien est trop faible", function()
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local reference = { pullPower = 1.2, clickPower = 1.2, fillSpeed = 1.05 }
	local zoneGrapple = { pullPower = 1.8, clickPower = 1.8, fillSpeed = 1.1 }
	local own = CaptureLogic.effectivePower(zoneGrapple, zoneGrapple, reference)
	local old = CaptureLogic.effectivePower(reference, zoneGrapple, reference)
	local home = CaptureLogic.effectivePower(reference, reference, reference)
	for field, value in reference do
		assert(math.abs(own[field] - value) < 1e-9 and math.abs(home[field] - value) < 1e-9, field)
		assert(old[field] < value, `ancien grappin : {field}`)
	end
end)

test("indicateur de difficulté : exemples attendus, améliorations, résistance d'une espèce", function()
	local CaptureConfig = loadModule("src/shared/Config/CaptureConfig.luau")
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local GrappleStoreConfig = loadModule("src/shared/Config/GrappleStoreConfig.luau")
	local GrappleConfig = loadModule("src/shared/Config/GrappleConfig.luau")
	local function level(rarity, grapple, grappleLevel, zone)
		local power = CaptureLogic.powerAgainst(GrappleConfig.getStats(grapple, grappleLevel), zone, "Falotin")
		return CaptureLogic.shownLevelFor(CaptureConfig.DIFFICULTIES[rarity], power).id
	end
	assert(level("Common", "Starter", 1) == "Easy")
	assert(level("Rare", "Starter", 1) == "Hard")
	assert(level("Legendary", "Starter", 1) == "Extreme")
	assert(level("Rare", "Vine", 1) == "Medium" and level("Rare", "Vine", 5) == "Easy")
	-- Même grappin, zone plus avancée : plus difficile ; grappin de la zone : comme en Forêt
	assert(
		level("Rare", "Vine", 1, "DesertMystery") == "Extreme" or level("Rare", "Vine", 1, "DesertMystery") == "Hard"
	)
	assert(level("Rare", "Amber", 1, "DesertMystery") == "Medium")
	-- Impossible : même un joueur parfait échoue ; de meilleurs grappins le rendent possible
	assert(
		level("Secret", "Starter", 1) == "Impossible" and level("Legendary", "Starter", 1, "Volcano") == "Impossible"
	)
	assert(level("Secret", "Destiny", 10) ~= "Impossible")
	assert(CaptureConfig.getLevel("Impossible") == CaptureConfig.IMPOSSIBLE_LEVEL)

	local last = 0
	for _, entry in CaptureConfig.DIFFICULTY_LEVELS do
		assert(entry.maxEffort > last, `ordre : {entry.id}`)
		assert(CaptureConfig.getLevel(entry.id) == entry)
		last = entry.maxEffort
	end
	assert(last == math.huge and CaptureConfig.getLevel(nil) == nil)
	for id, value in CaptureConfig.MONSTER_RESISTANCE do
		assert(value > 0 and CaptureSceneConfig.MONSTERS[id], `résistance : {id}`)
	end

	-- Grappin conseillé : suffit vraiment, au niveau le plus bas ; le grappin équipé amélioré passe d'abord
	for _, zone in GrappleStoreConfig.OFFERS do
		for rarity, difficulty in CaptureConfig.DIFFICULTIES do
			for _, id in GrappleConfig.GRAPPLE_ORDER do
				for current = 1, GrappleConfig.UPGRADE.MAX_LEVEL do
					local function shown(grapple, grappleLevel)
						local stats = GrappleConfig.getStats(grapple, grappleLevel)
						return CaptureLogic.shownLevelFor(
							difficulty,
							CaptureLogic.powerAgainst(stats, zone.zone, "Falotin")
						).id
					end
					if shown(id, current) == "Impossible" then
						local what = `{zone.zone}, {rarity}, {id} niv. {current}`
						local advice = CaptureLogic.adviceFor(difficulty, zone.zone, "Falotin", id, current)
						assert(advice, `aucun conseil : {what}`)
						local result = shown(advice.grappleId, advice.level)
						assert(result ~= "Impossible" and result ~= "Extreme", what)
						assert(advice.grappleId ~= id or advice.level > current, what)
						local lowest = if advice.grappleId == id then current + 1 else 1
						if advice.level > lowest then
							local before = shown(advice.grappleId, advice.level - 1)
							assert(before == "Impossible" or before == "Extreme", `niveau trop haut : {what}`)
						end
					end
				end
			end
		end
	end

	-- Message après une fuite : grappin trop faible ET joueur actif
	local extreme, easy = CaptureConfig.getLevel("Extreme"), CaptureConfig.getLevel("Easy")
	assert(CaptureLogic.isGrappleToBlame(extreme, 20, 5) and CaptureLogic.isGrappleToBlame(extreme, 1, 1.2))
	assert(not CaptureLogic.isGrappleToBlame(extreme, 0, 1.2), "aucun clic")
	assert(not CaptureLogic.isGrappleToBlame(extreme, 3, 10), "joueur presque inactif")
	assert(not CaptureLogic.isGrappleToBlame(easy, 20, 5), "grappin adapté")
end)

test("œuf payé en Étoiles : mêmes chances, prix cohérents, autres façons de l'obtenir", function()
	local pets, mounts = GachaConfig.BANNERS.Pets, GachaConfig.BANNERS.Mounts
	assert(pets.costCoins == nil and mounts.costCoins == nil, "jamais en pièces")
	local one, ten = GachaConfig.getStarPrice(pets, 1), GachaConfig.getStarPrice(pets, 10)
	assert(one > 0 and ten > one and ten <= one * 10)
	assert(GachaConfig.getStarPrice(mounts, 1) == nil, "œuf de monture : pas vendu en Étoiles")
	for id, banner in GachaConfig.BANNERS do
		-- Politique Roblox : un joueur privé de tirages payants garde les œufs gagnés par les captures
		if banner.costStars then
			assert(banner.tenCostStars and banner.captureEggs, id)
		end
	end
end)

test("doublon payé en Étoiles : du lien, jamais perdu tant qu'il reste de la place", function()
	local PetLogic = loadModule("src/shared/Modules/PetLogic.luau")
	local PetConfig = loadModule("src/shared/Config/PetConfig.luau")
	assert(PetConfig.BOND_DUPLICATE > 0)
	local max = PetConfig.BOND_THRESHOLDS[#PetConfig.BOND_THRESHOLDS]
	local owned = { Sprig = true, Droplet = true, Ambermoon = true }
	assert(PetLogic.bondReceiver(owned, { Sprig = 20 }, "Sprig") == "Sprig")
	assert(PetLogic.bondReceiver(owned, { Sprig = max, Droplet = 50, Ambermoon = 8 }, "Sprig") == "Ambermoon")
	assert(PetLogic.bondReceiver(owned, { Sprig = max, Droplet = 50, Ambermoon = 60 }, "Sprig") == "Droplet")
	assert(PetLogic.bondRoom(owned, { Sprig = max, Droplet = max - 5 }) == max + 5)
	assert(PetLogic.bondRoom({ Sprig = true }, { Sprig = max }) == 0, "plein : achat refusé")
end)

test("jauge d'œuf : points par rareté, surplus gardé, un œuf toutes les 25 captures Communes", function()
	local EggGauge = loadModule("src/shared/Modules/EggGauge.luau")
	local gauge, eggs = 0, 0
	for _ = 1, 50 do
		local won
		gauge, won = EggGauge.add(gauge, "Common")
		eggs += won
	end
	assert(gauge == 0 and eggs == 2)
	gauge, eggs = EggGauge.add(24, "Secret")
	assert(gauge == 4 and eggs == 1, "surplus gardé")
	gauge, eggs = EggGauge.add(-3, "Inconnue")
	assert(gauge == 1 and eggs == 0)
	local last = 0
	for _, rarity in { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" } do
		local points = EggGauge.pointsFor(rarity)
		assert(points >= last and points < GachaConfig.EGG_GAUGE.goal, rarity)
		last = points
	end
end)

test("Étoiles des captures : 1 par capture, 50 par heure au plus, reconnexion sans effet", function()
	local StarFarm = loadModule("src/shared/Modules/StarFarm.luau")
	local start = 1_800_000_000
	-- Une capture toutes les `every` secondes pendant `hours` heures
	local function farm(every: number, hours: number): number
		local readyAt, total = 0, 0
		for now = start, start + hours * 3600 - 1, every do
			local stars
			stars, readyAt = StarFarm.capture(readyAt, now)
			total += stars
		end
		return total
	end
	assert(farm(5, 10) >= 500 and farm(5, 10) <= 503, `rapide : {farm(5, 10)}`)
	assert(farm(57, 10) >= 495 and farm(57, 10) <= 503, `moyen : {farm(57, 10)}`)
	assert(farm(120, 10) == 300, "lent : chaque capture paie")
	-- L'attente annoncée est exacte
	local readyAt, stars, wait = 0, 0, 0
	repeat
		stars, readyAt, wait = StarFarm.capture(readyAt, start)
	until stars == 0
	assert(wait == 72, `attente : {wait}`)
	assert((StarFarm.capture(readyAt, start + wait - 1)) == 0)
	assert((StarFarm.capture(readyAt, start + wait)) == 1)
	-- Horloge en avance : jamais bloqué plus longtemps que la réserve
	local _, fixed = StarFarm.capture(start * 2, start)
	assert(fixed <= start + 3 * 72)
end)

test("familiers : un cri à chacun, tous différents", function()
	local SOUNDS = loadModule("src/shared/Config/SoundConfig.luau").SOUNDS
	local seen = {}
	for id, pet in PetConfig.PETS do
		local sound = SOUNDS[pet.call]
		assert(sound and not seen[sound.id], `cri : {id}`)
		seen[sound.id] = true
	end
end)

test("cordes : une par monde, offerte pour son Bestiaire complet", function()
	for _, zone in loadModule("src/shared/Config/ZoneConfig.luau").getOrdered() do
		assert(PremiumConfig.styleForZone(zone.id), `aucune corde : {zone.id}`)
	end
end)

test("cordes : un bruit à chacune, tous différents", function()
	local SOUNDS = loadModule("src/shared/Config/SoundConfig.luau").SOUNDS
	local seen = {}
	for id, style in PremiumConfig.STYLES do
		local sound = SOUNDS[style.sound]
		assert(sound and not seen[sound.id], `bruit : {id}`)
		seen[sound.id] = true
	end
end)

test("familiers : liste cohérente, petits bonus, gain entier", function()
	local seen, count, last = {}, 0, 0
	for _, id in PetConfig.PET_ORDER do
		local pet = PetConfig.PETS[id]
		assert(pet and pet.id == id and not seen[id], id)
		seen[id] = true
		count += 1
		assert(pet.bonus > last and pet.bonus <= 0.2, `bonus : {id}`)
		last = pet.bonus
	end
	for id in PetConfig.PETS do
		assert(seen[id], `absent de PET_ORDER : {id}`)
		count -= 1
	end
	assert(count == 0)
	local owned = { Sprig = true }
	assert(PetLogic.bonus(owned, "Sprig", "Coins") == 0.03 and PetLogic.bonus(owned, "Sprig", "MonsterXp") == 0)
	assert(PetLogic.bonus(owned, "Sunling", "MonsterXp") == 0, "familier non possédé")
	assert(PetLogic.bonus({}, "", "Coins") == 0 and PetLogic.active({ Inconnu = true }, "Inconnu") == nil)
end)

test("familiers : mouvements bornés, pattes immobiles à l'arrêt, parents sans boucle", function()
	local groups = { "Head", "EarL", "EarR", "Moon", "Body", "Curl", "FinL", "FinR", "WingL", "WingR", "Tail", "TailA" }
	for _, group in { "TailB", "AngelL", "AngelR", "LegFL", "LegFR", "LegBL", "LegBR", "LegL", "LegR", "Torso" } do
		table.insert(groups, group)
	end
	for _, group in groups do
		for i = 0, 400 do
			local x, y, z = PetMotion.angles(group, i * 0.13, i * 0.31, i % 2)
			assert(math.abs(x) <= 0.7 and math.abs(y) <= 0.7 and math.abs(z) <= 0.7, group)
		end
		local parent = PetMotion.PARENTS[group]
		assert(parent == nil or PetMotion.PARENTS[parent] == nil, group)
	end
	assert(PetMotion.angles("LegFL", 5, 1, 0) == 0 and PetMotion.hop(1, 0) == 0)
	assert(PetMotion.angles("LegFL", 0, 1, 1) == -PetMotion.angles("LegFR", 0, 1, 1))
	local _, _, left = PetMotion.angles("WingL", 1, 0, 0)
	local _, _, right = PetMotion.angles("WingR", 1, 0, 0)
	assert(left == -right, "ailes symétriques")
	for _, pet in PetConfig.PETS do
		assert(pet.motion == "Walk" or pet.motion == "Fly", pet.id)
	end
end)

test("familiers : flair de chacun, priorité et cible gardée", function()
	local function score(id, target, captured)
		return PetLogic.senseScore(PetConfig.PETS[id], target, captured or { Falotin = true })
	end
	local common = { rarity = "Common", mutation = "", monsterId = "Falotin" }
	for _, id in PetConfig.PET_ORDER do
		assert(score(id, common) == nil, `{id} signale un commun déjà capturé`)
		local sense = PetConfig.PETS[id].sense
		for _, mutation in sense.mutations or {} do
			assert(MutationLogic.get(mutation), `mutation inconnue : {mutation}`)
		end
		assert(sense.title ~= "" and sense.text ~= "" and sense.range >= 100, id)
	end
	local epic = { rarity = "Epic", mutation = "", monsterId = "Falotin" }
	assert(score("Sprig", common, {}) > score("Sprig", epic), "nouvelle espèce avant un Épique")
	local golden = { rarity = "Common", mutation = "Golden", monsterId = "Falotin" }
	assert(score("Droplet", golden) and score("Crystalou", golden) == nil and score("Sunling", golden) == nil)
	local spectral = { rarity = "Common", mutation = "Spectral", monsterId = "Falotin" }
	assert(score("Droplet", spectral) and score("Crystalou", spectral) and score("Sunling", spectral))
	assert(score("Nightwisp", spectral) == nil)
	for rarity, ids in
		{
			Epic = { "Sprig" },
			Legendary = { "Ambermoon", "Sunling" },
			Mythic = { "Nightwisp", "Sunling" },
			Secret = { "Nightwisp", "Sunling" },
		}
	do
		for _, id in PetConfig.PET_ORDER do
			local found = score(id, { rarity = rarity, mutation = "", monsterId = "Falotin" }) ~= nil
			assert(found == (table.find(ids, id) ~= nil), `{id} / {rarity}`)
		end
	end
	for _, id in PetConfig.PET_ORDER do
		assert((score(id, { secret = true }) ~= nil) == (id == "Crystalou"), `lieu secret : {id}`)
	end

	local near = { key = "near", score = 5, distance = 20 }
	local far = { key = "far", score = 5, distance = 90 }
	local rare = { key = "rare", score = 7, distance = 95 }
	local out = { key = "out", score = 7, distance = 115 }
	assert(PetLogic.pickTarget({ far, near }, 100, nil) == near, "la plus proche")
	assert(PetLogic.pickTarget({ near, rare }, 100, nil) == rare, "la plus rare d'abord")
	assert(PetLogic.pickTarget({ near, rare }, 100, "near") == near, "cible gardée")
	assert(PetLogic.pickTarget({ out }, 100, nil) == nil and PetLogic.pickTarget({ out }, 100, "out") == out, "marge")
	assert(PetLogic.pickTarget({}, 100, "near") == nil)
end)

test("familiers : lien d'affection, paliers et valeurs abîmées", function()
	local thresholds = PetConfig.BOND_THRESHOLDS
	assert(#thresholds == 10 and thresholds[1] == 0)
	for level = 2, 10 do
		assert(thresholds[level] > thresholds[level - 1])
		assert(
			PetLogic.bondLevel(thresholds[level]) == level and PetLogic.bondLevel(thresholds[level] - 1) == level - 1
		)
	end
	assert(PetLogic.bondLevel(nil) == 1 and PetLogic.bondLevel(-5) == 1 and PetLogic.bondLevel(0 / 0) == 1)
	assert(PetLogic.bondLevel(99999) == 10 and PetLogic.addBond(359, 10) == 360 and PetLogic.addBond(nil, 3) == 3)
	assert(PetLogic.addBond(10, -5) == 10, "le lien ne baisse jamais")
	local into, needed = PetLogic.bondProgress(7)
	assert(into == 2 and needed == 10)
	local _, last = PetLogic.bondProgress(360)
	assert(last == nil)
	assert(PetLogic.nextReward(1).level == 2 and PetLogic.nextReward(4).level == 6 and PetLogic.nextReward(10) == nil)
	assert(
		PetLogic.senseRange(PetConfig.PETS.Sprig, 1) == 100 and PetLogic.senseRange(PetConfig.PETS.Sunling, 10) == 195
	)
end)

test("invocation : œuf de familier ouvert, montures selon FeatureConfig", function()
	assert(FeatureConfig.isSummonOpen("Pet") and FeatureConfig.isSummonOpen("Mount") == FeatureConfig.MOUNTS_OPEN)
	assert(not FeatureConfig.isWip("gacha") and not FeatureConfig.isWip("pets"))
end)

test("montures : liste cohérente, vitesses croissantes et sans risque, règles de selle", function()
	local SprintConfig = loadModule("src/shared/Config/SprintConfig.luau")
	local last, count = SprintConfig.SPRINT_SPEED, 0
	for _, id in MountConfig.MOUNT_ORDER do
		local mount = MountConfig.MOUNTS[id]
		assert(mount and mount.id == id, id)
		assert(PetConfig.PETS[id] == nil, `identifiant déjà pris par un familier : {id}`)
		assert(mount.speed > last and mount.speed <= 40, `vitesse : {id}`)
		last = mount.speed
		count += 1
	end
	for _ in MountConfig.MOUNTS do
		count -= 1
	end
	assert(count == 0, "MOUNT_ORDER incomplet")
	assert(MountLogic.active({ Mossback = true }, "Mossback").speed == 28)
	assert(MountLogic.active({}, "Mossback") == nil and MountLogic.active({ X = true }, "X") == nil)
	local function ride(changes)
		local context = { wantsRide = true, alive = true, sitting = false, capturing = false, onParkour = false }
		for key, value in changes do
			context[key] = value
		end
		return MountLogic.canRide(context)
	end
	assert(ride({}))
	for _, key in { "sitting", "capturing", "onParkour" } do
		assert(not ride({ [key] = true }), key)
	end
	assert(not ride({ wantsRide = false }) and not ride({ alive = false }))
end)

test("invocation : bannières toutes affichées", function()
	local listed = {}
	for _, id in GachaConfig.BANNER_ORDER do
		listed[id] = true
	end
	for id in GachaConfig.BANNERS do
		assert(listed[id], `bannière absente de BANNER_ORDER : {id}`)
	end
end)

-- MonsterConfig utilise des types Roblox (Vector3) : on lit seulement les ids et les vitesses dans le fichier.
local function monsterFleeSpeeds()
	local speeds = {}
	local source = fs.readFile("src/shared/Config/MonsterConfig.luau")
	for id, body in source:gmatch('\n\t\tid = "(%w+)",(.-)rootHeight') do
		speeds[id] = tonumber(body:match("fleeSpeed = ([%d%.]+)"))
	end
	return speeds
end

test("fuites : chaque monstre a la sienne, et aucune pour un monstre inconnu", function()
	local speeds = monsterFleeSpeeds()
	local count = 0
	for id in speeds do
		count += 1
		assert(EscapeConfig.get(id), `{id} : aucune méthode de fuite`)
	end
	assert(
		count == 60 + #PaidMonsterConfig.MONSTERS + 1, -- 60 capturables, les payants et celui du calendrier
		`{count} monstres lus`
	)
	for id, escape in EscapeConfig.ESCAPES do
		assert(speeds[id], `{id} : monstre inconnu`)
		assert(#escape.colors >= 2 and (escape.mode == "Run" or escape.distance.max > escape.distance.min), id)
	end
end)

test("attaques : chaque monstre a la sienne, unique, avec des couleurs", function()
	local ids = monsterFleeSpeeds()
	local seen = {}
	for id in ids do
		local def = AttackConfig.get(id)
		assert(def, `{id} : aucune attaque`)
		local key = `{def.move} {def.strike} {def.impact}`
		assert(seen[key] == nil, `{id} : même attaque que {seen[key]} ({key})`)
		seen[key] = id
		assert(AttackMotion.MOVES[def.move], `{id} : mouvement {def.move}`)
		for _, hex in def.colors or EscapeConfig.get(id).colors do
			assert(#hex == 6 and tonumber(hex, 16), `{id} : couleur {hex}`)
		end
	end
	for id in AttackConfig.ATTACKS do
		assert(ids[id], `{id} : monstre inconnu`)
	end
end)

test("attaques : départ et retour au repos, contact au bon moment, finies avant la suivante", function()
	local channels = {
		"travel",
		"lift",
		"pitch",
		"yaw",
		"roll",
		"head",
		"front",
		"back",
		"arm",
		"armL",
		"armOut",
		"wing",
		"tailYaw",
		"tailPitch",
	}
	for move, def in AttackMotion.MOVES do
		for _, name in channels do
			local channel = def[name]
			if channel then
				for i = 3, #channel, 2 do
					assert(channel[i] > channel[i - 2], `{move}.{name} : instants dans le désordre`)
				end
				local last = channel[#channel]
				local turns = last / (2 * math.pi)
				assert(channel[1] == 0 and channel[2] == 0 and channel[#channel - 1] == 1, `{move}.{name} : bornes`)
				assert(math.abs(turns - math.round(turns)) < 1e-9, `{move}.{name} : ne revient pas au repos`)
			end
		end
		local reach = AttackMotion.body(move, def.release).travel
		assert(if def.melee then reach > 0.9 else math.abs(reach) < 0.15, `{move} : contact à {reach}`)
	end
	for rarity in BattleConfig.DEFENDERS do
		assert(AttackConfig.POWER[rarity], rarity)
		for level = 1, BattleConfig.DEFENDER_LEVEL.LEVEL_MAX do
			local cooldown = BattleLogic.defenderStats(rarity, level).cooldown
			local duration = AttackConfig.duration(cooldown)
			assert(duration < cooldown and duration > 0.35, `{rarity} {level} : {duration} s`)
		end
	end
end)

test("attaques longues : temps dans l'ordre, jamais deux fois la même, dégâts avant le coup suivant", function()
	for id, combos in AttackConfig.COMBOS do
		assert(AttackConfig.get(id), `{id} : pas d'attaque de secours`)
		assert(#combos >= 2, id)
		for _, combo in combos do
			assert(AttackMotion.MOVES[combo.move], `{id} : mouvement {combo.move}`)
			assert(#combo.impact == combo.beats, `{id} {combo.id} : un instant de dégâts par temps`)
			for beat, share in combo.impact do
				assert(share > 0.2 and share < 0.9, `{id} {combo.id} {beat}`)
				assert(AttackCombo.impactDelay(combo, beat, 0.7) == share * 0.7)
			end
		end
		-- Coups réguliers : chaque attaque va au bout de ses temps, toutes sont jouées, jamais la même deux fois de suite
		local state, now, previous = AttackCombo.new(), 0, 0
		local counts = {}
		for _ = 1, 600 do
			now += 0.7
			local index, beat = state.index, state.beat
			AttackCombo.advance(id, state, now, 0.7, math.random())
			if state.beat == 1 then
				assert(index == 0 or beat == combos[index].beats, `{id} : attaque coupée`)
				assert(state.index ~= previous, `{id} : même attaque deux fois`)
				previous = state.index
				counts[state.index] = (counts[state.index] or 0) + 1
			else
				assert(state.index == index and state.beat == beat + 1)
			end
		end
		for index = 1, #combos do
			assert((counts[index] or 0) > 10, `{id} : attaque {index} presque jamais jouée`)
		end
		-- Plus d'ennemi un moment : la suivante repart du premier temps ; roll = 1 reste dans la liste
		AttackCombo.advance(id, state, now + 10, 0.7, 1)
		assert(state.beat == 1 and combos[state.index])
	end
	local none = AttackCombo.new()
	AttackCombo.advance("Falotin", none, 1, 1, 0.5)
	assert(none.beat == 0 and AttackCombo.current("Falotin", none) == nil)
end)

-- Ennemi minimal pour les tirs en vol
local function shotUnit(progress: number, hp: number)
	local spec = { kind = "Normal", hp = hp, speed = 5, damage = 1, armor = 0, size = 3, boss = false, family = "" }
	return { spec = spec, hp = hp, maxHp = hp, progress = progress, alive = true, abilityLeft = 0, blocks = 0 }
end

test("tirs en vol : dégâts à l'impact seulement, sur l'ennemi visé même s'il a avancé", function()
	local target, other = shotUnit(50, 100), shotUnit(52, 100)
	local units, shots = { target, other }, {}
	AttackShots.launch(shots, target, units, 10, "", 0, 0.4)
	local function hit(unit, _, damage)
		unit.hp -= damage
	end
	AttackShots.step(shots, units, 0.3, hit)
	assert(target.hp == 100 and #shots == 1, "dégâts avant l'impact")
	target.progress = 60 -- l'autre ennemi est maintenant plus près du point visé au départ
	AttackShots.step(shots, units, 0.2, hit)
	assert(target.hp == 90 and other.hp == 100 and #shots == 0, "mauvaise cible")
end)

test("tirs en vol : zone = coup entier sur la cible, part réduite autour, rien au-delà", function()
	local target, near, far = shotUnit(50, 100), shotUnit(56, 100), shotUnit(57, 100)
	local units, shots = { target, near, far }, {}
	local function hit(unit, _, damage)
		unit.hp -= damage
	end
	AttackShots.launch(shots, target, units, 10, "", 6, 0.1)
	AttackShots.step(shots, units, 0.1, hit)
	assert(target.hp == 90 and near.hp == 100 - 10 * AttackConfig.AREA_SHARE and far.hp == 100)
	-- cible éliminée avant l'impact : la zone éclate quand même
	AttackShots.launch(shots, target, units, 10, "", 6, 0.1)
	target.alive = false
	near.hp = 100
	AttackShots.step(shots, units, 0.1, hit)
	assert(target.hp == 90 and near.hp == 100 - 10 * AttackConfig.AREA_SHARE)
end)

test("tirs en vol : une cible condamnée n'attire plus de coups", function()
	local target = shotUnit(50, 15)
	local units, shots = { target }, {}
	assert(not AttackShots.isDoomed(shots, target))
	AttackShots.launch(shots, target, units, 10, "", 0, 0.5)
	assert(not AttackShots.isDoomed(shots, target))
	AttackShots.launch(shots, target, units, 10, "", 0, 0.5)
	assert(AttackShots.isDoomed(shots, target))
end)

test("tirs en vol : chaque monstre touche vite ; seuls certains font des dégâts de zone", function()
	local areas, total = 0, 0
	for id, def in AttackConfig.ATTACKS do
		total += 1
		areas += if AttackConfig.areaOf(id) > 0 then 1 else 0
		assert(AttackConfig.strikeTime(def.strike, 40), `{id} : durée de {def.strike}`)
		for _, stats in BattleConfig.DEFENDERS do
			local delay = AttackShots.impactDelay(id, stats.cooldown, stats.range)
			assert(delay > 0.1 and delay < 0.9, `{id} : impact après {delay} s`)
		end
	end
	assert(areas >= 15 and areas <= total / 2, `{areas} monstres de zone sur {total}`)
end)

test("démarches : arrêtées = immobiles, en marche = visibles et continues", function()
	local roles = { "head", "legFL", "legBR", "hoverL", "hoverR", "scytheL", "armR", "wingFoldR" }
	local function values(gait: string, phase: number, weight: number): { number }
		local out = {}
		local offsets = { MonsterGait.body(gait, phase, weight) }
		for _, role in roles do
			table.insert(offsets, MonsterGait.role(gait, role, phase, weight) or MonsterGait.body("", 0, 0))
		end
		for _, o in offsets do
			for _, value in { o.x, o.y, o.z, o.pitch, o.yaw, o.roll } do
				table.insert(out, value)
			end
		end
		for i = 0, 4 do
			local yaw, pitch = MonsterGait.tail(gait, i, 5, phase, weight)
			table.insert(out, yaw)
			table.insert(out, pitch)
		end
		return out
	end
	for gait in MonsterGait.STRIDE do
		local previous = values(gait, 0, 1)
		local range = 0
		for step = 1, 200 do
			local phase = step / 200 * 2 * math.pi
			local now = values(gait, phase, 1)
			for i, value in now do
				assert(math.abs(value - previous[i]) < 0.05 and math.abs(value) < 0.8, `{gait} : saut ou excès`)
				range = math.max(range, math.abs(value - values(gait, 0, 1)[i]))
			end
			for _, value in values(gait, phase, 0) do
				assert(value == 0, `{gait} : bouge à l'arrêt`)
			end
			previous = now
		end
		for i, value in values(gait, 0, 1) do
			assert(math.abs(value - previous[i]) < 1e-6, `{gait} : le pas ne boucle pas`)
		end
		assert(range > 0.1, `{gait} : invisible`)
		assert(MonsterGait.advance(gait, 0, 5, 1) == 0 and MonsterGait.advance(gait, 6, 5, 1) > 0, gait)
	end
	-- toute démarche citée dans la config existe
	local count = 0
	for name in string.gmatch(fs.readFile("src/shared/Config/MonsterConfig.luau"), 'gait = "(%a+)"') do
		assert(MonsterGait.STRIDE[name], name)
		count += 1
	end
	assert(count >= 6, `{count} démarches`)
end)

test("attente propre : continue, mesurée, gestes à tour de rôle", function()
	local IdleMotion = loadModule("src/shared/Modules/IdleMotion.luau")
	local groups = { "Head", "Halo", "WingL", "LowR", "ArmL", "ArmR", "Tail", "LegFL", "LampAL", "LampBR" }
	local function values(idle: string, t: number, rest: number, weight: number): { number }
		local out = { 0 }
		local offsets = { IdleMotion.body(idle, t, rest, weight) }
		for _, group in groups do
			table.insert(offsets, IdleMotion.group(idle, group, t, rest, weight))
		end
		for _, o in offsets do
			for _, value in { o.x, o.y, o.z, o.pitch, o.yaw, o.roll } do
				table.insert(out, value)
			end
		end
		return out
	end
	for idle, list in IdleMotion.GESTURES do
		local cycle, seen = 0, {}
		for _, gesture in list do
			cycle += IdleMotion.PAUSE + gesture.length
		end
		assert(IdleMotion.gesture(idle, IdleMotion.PAUSE * 0.9) == nil, "geste trop tôt")
		local previous, lastRank = values(idle, 0, 0, 1), 0
		for step = 1, math.floor(cycle * 2 * 60) do
			local at = step / 60
			local now = values(idle, at, at, 1)
			for i, value in now do
				assert(
					math.abs(value - previous[i]) < 0.12 and math.abs(value) < 1.3,
					`{idle} : saut ou excès à {at} s`
				)
			end
			for _, value in values(idle, at, at, 0) do
				assert(value == 0, `{idle} : bouge quand il est occupé`)
			end
			local gesture, progress, rank = IdleMotion.gesture(idle, at)
			if gesture then
				assert(progress >= 0 and progress < 1 and (rank == lastRank or rank == lastRank + 1), "rang")
				seen[gesture.name], lastRank = true, rank
			end
			assert(IdleMotion.rush(idle, at) >= 0, "les cubes reculent")
			previous = now
		end
		assert(lastRank == 2 * #list, `{lastRank} gestes`)
		for _, gesture in list do
			assert(seen[gesture.name], gesture.name)
		end
	end
	local count = 0
	for name in string.gmatch(fs.readFile("src/shared/Config/MonsterConfig.luau"), 'idle = "(%a+)"') do
		assert(IdleMotion.GESTURES[name], name)
		count += 1
	end
	assert(count >= 1, "aucune attente")
end)

test("fuites : trajets continus, départ et arrivée au sol, vitesses rattrapables", function()
	local speeds = monsterFleeSpeeds()
	for id, escape in EscapeConfig.ESCAPES do
		if escape.mode == "Arc" then
			local previous = 0
			for step = 0, 200 do
				local travel = EscapeLogic.travel(escape.pose, step / 200)
				local height = EscapeLogic.height(escape.pose, step / 200)
				assert(travel >= previous and travel <= 1 and height >= 0 and height <= 1 + 1e-9, id)
				-- au-delà de 60 studs / s, le client croit à une téléportation
				local speed = (travel - previous) * escape.distance.max / (escape.duration / 200)
				assert(speed < 40, `{id} : {speed} studs / s`)
				previous = travel
			end
			assert(previous == 1 and EscapeLogic.travel(escape.pose, 0) == 0, id)
			assert(math.abs(EscapeLogic.height(escape.pose, 0)) < 1e-9, id)
			assert(math.abs(EscapeLogic.height(escape.pose, 1)) < 1e-9, id)
		elseif escape.mode == "Run" then
			local total = 0
			for step = 0, 9999 do
				total += (EscapeLogic.run(escape, step / 1000)) / 10000
			end
			assert(total <= 1.4, `{id} : {total} fois sa vitesse de fuite en moyenne`)
			assert(speeds[id] * escape.speed < 40, id)
		end
	end
end)

local function guideFacts(overrides)
	local facts = {
		captures = 0,
		hasBase = false,
		placed = 0,
		bestWave = 0,
		baseLevel = 1,
		monsterLevel = 1,
		grapples = { Starter = { level = 1 } },
		zones = { EnchantedForest = true },
		parkours = {},
		species = {},
		rarities = {},
		secrets = 0,
		collections = 0,
		pets = 0,
		freeEggs = 0,
		usedPortal = false,
	}
	for key, value in overrides or {} do
		facts[key] = value
	end
	return facts
end

test("quête annexe : montrée au bon moment, une seule fois, sans décaler les objectifs", function()
	local side
	for _, other in GuideConfig.SIDE_QUESTS do
		side = if other.step.id == "FirstPet" then other else side
	end
	local ready = guideFacts({ freeEggs = 1 })
	assert(GuideLogic.side(side.after - 1, {}, ready) == nil)
	assert(
		GuideLogic.side(side.after, {}, guideFacts()) == nil,
		"aucun œuf prêt : l'objectif en cours reste affiché"
	)
	assert(
		GuideLogic.side(side.after, {}, guideFacts({ pets = 1 })) == side.step,
		"familier déjà possédé : à valider"
	)
	local step = GuideLogic.side(side.after, {}, ready)
	assert(step == side.step and step.id == "FirstPet" and step.reward > 0)
	local others = { UpgradeGrapple = true, UsePortal = true }
	assert(GuideLogic.side(#GuideConfig.STEPS, others, ready) == step)
	others.FirstPet = true
	assert(GuideLogic.side(#GuideConfig.STEPS, others, ready) == nil)
	assert(GuideLogic.progress(step, { pets = 0 }) == 0 and GuideLogic.progress(step, { pets = 3 }) == 1)
	for _, other in GuideConfig.STEPS do
		assert(other.id ~= step.id)
	end
end)

test("tutoriel guidé : améliorer son grappin, puis prendre un portail", function()
	local arrived = guideFacts({ parkours = { EnchantedForest = 1 } })
	assert(GuideLogic.side(5, {}, arrived) == nil, "pas avant le 2e monstre posé")
	local upgrade = GuideLogic.side(6, {}, arrived)
	assert(upgrade.id == "UpgradeGrapple" and GuideLogic.progress(upgrade, arrived) == 1)
	-- N'importe quel grappin amélioré compte
	for _, id in { "Starter", "Vine" } do
		local facts = guideFacts({ grapples = { Starter = { level = 1 }, [id] = { level = 2 } } })
		assert(GuideLogic.progress(upgrade, facts) == upgrade.target, id)
	end
	local finished = { UpgradeGrapple = true }
	assert(GuideLogic.side(6, finished, guideFacts()) == nil, "aucun portail ouvert : objectif infaisable")
	local portal = GuideLogic.side(6, finished, arrived)
	assert(portal.id == "UsePortal" and GuideLogic.progress(portal, arrived) == 0)
	assert(GuideLogic.progress(portal, guideFacts({ usedPortal = true })) == portal.target)
	finished.UsePortal = true
	assert(GuideLogic.side(6, finished, arrived) == nil)
end)

test("tutoriel guidé : chaque flèche montre un bouton déclaré par l'interface", function()
	local sources = ""
	for _, folder in { "src/client/UI", "src/client/Controllers" } do
		for _, name in fs.readDir(folder) do
			sources ..= fs.readFile(`{folder}/{name}`)
		end
	end
	local steps = table.clone(GuideConfig.STEPS)
	for _, side in GuideConfig.SIDE_QUESTS do
		table.insert(steps, side.step)
	end
	local count = 0
	for _, step in steps do
		for _, id in step.arrows or {} do
			count += 1
			local declared = sources:find(`GuideArrow.register("{id}"`, 1, true)
				or sources:find(`id = "{id}"`, 1, true) -- bouton de menu
				or sources:find(`_ID = "{id}"`, 1, true)
				or sources:find(`_WINDOW = "{id}"`, 1, true)
				or (step.grappleId and id == `buy_{step.grappleId}`)
			assert(declared, `{step.id} : bouton « {id} » inconnu`)
		end
	end
	assert(count > 0)
end)

test("tutoriel guidé : objectifs valides, vagues égales à celles de ZoneConfig", function()
	local seen = {}
	for _, step in GuideConfig.STEPS do
		assert(not seen[step.id] and step.target >= 1 and step.reward > 0, step.id)
		seen[step.id] = true
		assert(
			step.grappleId == nil or loadModule("src/shared/Config/GrappleStoreConfig.luau").getOffer(step.grappleId),
			step.id
		)
		-- Un nouveau joueur ne remplit aucun objectif d'avance
		assert(GuideLogic.progress(step, guideFacts()) < step.target, `{step.id} : déjà rempli au départ`)
	end
	local zones = fs.readFile("src/shared/Config/ZoneConfig.luau")
	local desert = tonumber(zones:match("cost = 1500, requiredWave = (%d+)"))
	assert(desert == 20 and GuideConfig.ZONE_WAVES.DESERT == desert, "vague du Désert")
	local tutorial = GuideConfig.CHAPTERS[1]
	assert(
		tutorial.count == 13,
		"objectif ajouté ou retiré : les joueurs plus avancés seraient décalés (guideStep)"
	)
	assert(GuideConfig.STEPS[tutorial.count].target == desert, "dernier objectif du tutoriel")
end)

test("quêtes : un chapitre par monde, à la suite, réalisables et à l'échelle", function()
	local ZoneConfig = loadModule("src/shared/Config/ZoneConfig.luau")
	local BaseConfig = loadModule("src/shared/Config/BaseConfig.luau")
	local species = require("../tools/sim/EconomyModel")(loadModule, fs.readFile).species
	local zones = ZoneConfig.getOrdered()
	assert(#GuideConfig.CHAPTERS == #zones + 1, "tutoriel, cinq mondes, épilogue")
	local nextFirst = 1
	for index, chapter in GuideConfig.CHAPTERS do
		assert(chapter.first == nextFirst and chapter.count > 0, chapter.title)
		nextFirst += chapter.count
		local zone, following = zones[index], zones[index + 1]
		local wave, total = 0, 0
		for i = chapter.first, chapter.first + chapter.count - 1 do
			local step = GuideConfig.STEPS[i]
			local number, found, rank = GuideLogic.chapter(i - 1)
			assert(number == index and found == chapter and rank == i - chapter.first + 1, step.id)
			assert(step.reward % 1 == 0, `{step.id} : prime non entière`)
			total += step.reward
			if index > 1 and zone then
				assert(step.zoneId == zone.id, step.id)
				local present, count = species[zone.id], 0
				for _, amount in present do
					count += amount
				end
				assert(step.kind ~= "Species" or step.target <= count, step.id)
				assert(step.kind ~= "Rarity" or present[step.rarity], step.id)
			end
			assert(step.kind ~= "BaseLevel" or step.target <= BaseConfig.MAX_LEVEL, step.id)
			assert(step.kind ~= "Secrets" and step.kind ~= "Collections" or step.target <= #zones, step.id)
			if step.kind == "Wave" then
				assert(step.target > wave, `{step.id} : vagues dans le désordre`)
				wave = step.target
			end
		end
		if zone and following then
			assert(wave == following.unlock.requiredWave, `{chapter.title} : ne mène pas au monde suivant`)
		end
		if index > 1 and zone then
			assert(total == 1500 * zone.coinMultiplier, `{chapter.title} : {total} pièces`)
		end
	end
	assert(nextFirst == #GuideConfig.STEPS + 1 and GuideLogic.chapter(#GuideConfig.STEPS) == nil)
end)

test("quêtes : fin de chapitre annoncée, vieux grappin jamais exigé", function()
	local desert = GuideConfig.CHAPTERS[2]
	local facts = guideFacts({ zones = { DesertMystery = true }, parkours = { DesertMystery = 1 } })
	local result = GuideLogic.advance(desert.first - 1, facts)
	assert(result.done == desert.first + 1 and result.chapter == nil, "déblocage et parcours")
	-- Dernier objectif du chapitre
	local last = GuideLogic.advance(desert.first + desert.count - 2, guideFacts({ bestWave = 40 }))
	assert(last.chapter == desert and last.done == desert.first + desert.count - 1)
	for _, step in GuideConfig.STEPS do
		if step.id == "DesertMystery_GrappleLevel" then
			local function progress(grapples)
				return GuideLogic.progress(step, guideFacts({ grapples = grapples }))
			end
			assert(progress({ Amber = { level = 2 } }) == 2)
			assert(progress({ Vine = { level = 10 } }) == 0, "grappin d'un monde précédent")
			assert(progress({ Frost = { level = 1 } }) == step.target, "grappin d'un monde suivant")
		end
	end
	-- Une rareté se compte par monde, ou partout
	for _, step in GuideConfig.STEPS do
		if step.kind == "Rarity" then
			local key = if step.zoneId then `{step.zoneId}/{step.rarity}` else step.rarity
			assert(GuideLogic.progress(step, guideFacts({ rarities = { [key] = 2 } })) == step.target, step.id)
		end
	end
end)

test("tutoriel guidé : dans l'ordre, primes versées une fois, joueur avancé rattrapé", function()
	local start = GuideLogic.advance(0, guideFacts())
	assert(start.done == 0 and start.reward == 0)
	-- La vague 3 ne fait pas sauter les objectifs précédents
	local ahead = GuideLogic.advance(0, guideFacts({ captures = 1, bestWave = 3 }))
	assert(ahead.done == 1 and ahead.reward == GuideConfig.STEPS[1].reward)
	assert(GuideLogic.advance(ahead.done, guideFacts({ captures = 1, bestWave = 3 })).reward == 0)
	-- Un objectif acquis le reste (base libérée ensuite)
	assert(GuideLogic.advance(3, guideFacts({ captures = 5 })).done == 3)
	local total = 0
	local zones, parkours, species, rarities, grapples = {}, {}, {}, { Secret = 1 }, { Vine = { level = 1 } }
	for _, step in GuideConfig.STEPS do
		total += step.reward
		if step.zoneId then
			zones[step.zoneId], parkours[step.zoneId], species[step.zoneId] = true, 1, 10
			rarities[`{step.zoneId}/Legendary`] = 1
		end
		if step.grappleId then
			grapples[step.grappleId] = { level = 10 }
		end
	end
	local veteran = GuideLogic.advance(
		0,
		guideFacts({
			captures = 99,
			hasBase = true,
			placed = 3,
			bestWave = 120,
			baseLevel = 8,
			monsterLevel = 3,
			grapples = grapples,
			zones = zones,
			parkours = parkours,
			species = species,
			rarities = rarities,
			secrets = 6,
			collections = 6,
		})
	)
	assert(veteran.done == #GuideConfig.STEPS and veteran.reward == total)
	assert(GuideLogic.current(veteran.done) == nil)
	assert(GuideLogic.advance(veteran.done + 5, guideFacts()).reward == 0)
end)

test("queues : aucun saut après 10 h de jeu, quand le monstre démarre, s'arrête ou est accroché", function()
	local dt, moving, hooked, phase = 1 / 60, 0, 0, 0
	local before: { number } = {}
	for frame = 1, 60 * 60 do
		moving += ((if frame // 90 % 2 == 0 then 1 else 0) - moving) * dt * 8
		hooked += ((if frame // 400 % 3 == 2 then 1 else 0) - hooked) * dt * 6
		phase = (phase + dt * TailMotion.speed(moving)) % (2 * math.pi)
		local state = { moving = moving, hooked = hooked, react = 0, reactProgress = 0 }
		for i = 0, 5 do
			local yaw = TailMotion.angles(i, 6, phase, 36000 + frame * dt, state)
			local last = before[i + 1]
			assert(last == nil or math.abs(yaw - last) < 0.09, `segment {i} : saut de {yaw - (last or 0)} rad`)
			before[i + 1] = yaw
		end
	end
end)

test("queues : angle total borné, quel que soit le nombre de segments", function()
	for count = 1, 8 do
		for step = 0, 100 do
			local progress = step / 100
			local react = math.sin(math.pi * progress)
			local curl, lift = 0, 0
			for i = 0, count - 1 do
				local yaw, pitch = TailMotion.angles(
					i,
					count,
					step * 0.3,
					step * 0.17,
					{ moving = 0, hooked = 1, react = react, reactProgress = progress }
				)
				curl += yaw
				lift += pitch
			end
			assert(math.abs(curl) <= TailMotion.MAX_CURL + 0.25, `{count} segments : enroulement {curl}`)
			assert(lift >= -TailMotion.MAX_LIFT - 1e-6, `{count} segments : levée {lift}`)
			assert(lift <= TailMotion.MAX_LIFT * TailMotion.LOWER_FACTOR + 1e-6, `{count} segments : abattue {lift}`)
		end
	end
end)

test("détection : à la limite du rayon, un monstre ne bascule pas entre fuite et promenade", function()
	local alert, changes = false, 0
	for step = 0, 2000 do
		local now = SteerLogic.isAlert(alert, 20 + math.sin(step * 0.7) * 2, 20) -- joueur qui oscille à la limite
		changes += if now ~= alert then 1 else 0
		alert = now
	end
	assert(changes == 1 and alert, `{changes} bascules`)
	assert(not SteerLogic.isAlert(true, 28, 20), "se calme quand le joueur s'éloigne")
	assert(not SteerLogic.isAlert(true, 0, 0), "detectRadius nul : jamais inquiet")
end)

-- Terrain d'essai : segments bouchés décrits par une fonction (x, z) -> bouché ?
local function steerWalk(blocked, startX: number, startZ: number, targetX: number, targetZ: number, steps: number)
	local x, z, heading = startX, startZ, nil
	local look = 6
	for step = 0, steps do
		if (targetX - x) ^ 2 + (targetZ - z) ^ 2 < 4 then
			return true, step
		end
		if step % 7 == 0 then
			heading = SteerLogic.choose(math.atan2(targetZ - z, targetX - x), heading, nil, look, function(angle)
				for d = 0.5, look, 0.5 do
					if blocked(x + math.cos(angle) * d, z + math.sin(angle) * d) then
						return d - 0.5
					end
				end
				return look
			end)
			assert(heading, "cap introuvable")
		end
		x += math.cos(heading) * 0.4
		z += math.sin(heading) * 0.4
		assert(not blocked(x, z), "entré dans un mur")
	end
	return false, steps
end

test("direction : contourne un mur, sort d'un coin, renonce si tout est bouché", function()
	local wall = function(x, z)
		return math.abs(x - 10) < 1 and math.abs(z) < 6
	end
	local reached = steerWalk(wall, 0, 0, 20, 0, 400)
	assert(reached, "mur non contourné")
	assert(SteerLogic.choose(0, nil, nil, 5, function()
		return 5
	end) == 0)
	assert(SteerLogic.choose(0, nil, nil, 5, function()
		return 0
	end) == nil)
	-- Acculé dans un coin (libre seulement vers l'arrière) : il repart à l'opposé au lieu de rester bloqué
	local out = SteerLogic.choose(0, nil, nil, 5, function(angle)
		return if math.cos(angle) < -0.5 then 5 else 0.5
	end)
	assert(out and math.cos(out) < -0.5)
	-- Un cap qui vient de buter n'est pas repris
	local other = SteerLogic.choose(0, 0, 0, 5, function()
		return 5
	end)
	assert(other and math.abs(other) >= math.rad(20))
end)

test("scène de capture : le clip suit le mini-jeu sans jamais le bloquer", function()
	local function nextClip(clip, elapsed, phase, gauge, slipped, powerDone)
		return CaptureSceneLogic.nextClip(
			{ clip = clip, elapsed = elapsed, length = 2, powerDone = powerDone == true },
			{ phase = phase, gauge = gauge, slipped = slipped == true }
		)
	end
	-- Le lancer et la fuite se terminent, puis le tirage dépend de la jauge
	assert(nextClip("Launch", 0.5, "Reel", 0.4) == "Launch")
	assert(nextClip("Launch", 1.95, "Reel", 0.4) == "Pull_2")
	assert(nextClip("Flee", 1, "Qte", 0.4) == "Flee")
	assert(nextClip("Struggle", 1, "Reel", 0.1) == "Pull_3")
	assert(nextClip("Struggle", 1, "Reel", 0.7) == "Pull_1")
	assert(nextClip("Pull_1", 1, "Reel", 1) == "Exhausted")
	-- Pas d'aller-retour autour d'un seuil, ni de changement trop rapide
	assert(nextClip("Pull_3", 1, "Reel", 0.31) == "Pull_3")
	assert(nextClip("Pull_3", 1, "Reel", 0.35) == "Pull_2")
	assert(nextClip("Pull_2", 1, "Reel", 0.28) == "Pull_2")
	assert(nextClip("Pull_2", 1, "Reel", 0.25) == "Pull_3")
	assert(nextClip("Pull_3", 0.2, "Reel", 0.5) == "Pull_3")
	-- Résistance, touche ratée
	assert(nextClip("Pull_2", 0.1, "Qte", 0.4) == "Struggle")
	assert(nextClip("Struggle", 0.1, "Qte", 0.4, true) == "Flee")
	-- QTE final : traction immédiate, même pendant un autre clip, puis épuisement ; un échec fait fuir
	for _, clip in { "Launch", "Flee", "Struggle", "Exhausted", "Pull_1" } do
		assert(nextClip(clip, 0.1, "Final", 1) == "Power")
	end
	assert(nextClip("Power", 1, "Final", 1, false, true) == "Power")
	assert(nextClip("Power", 1.95, "Final", 1, false, true) == "Exhausted")
	assert(nextClip("Exhausted", 0.1, "Final", 1, false, true) == "Exhausted")
	assert(nextClip("Power", 1, "Final", 0.5, true, true) == "Flee")
end)

test("scène de capture : animations et monstres déclarés existent", function()
	local monsters = fs.readFile("src/shared/Config/MonsterConfig.luau")
	for id in CaptureSceneConfig.MONSTERS do
		assert(monsters:find(`id = "{id}"`, 1, true), `monstre inconnu : {id}`)
	end
	local clips = { Launch = true, Flee = true, Struggle = true, Power = true }
	for _, pull in CaptureSceneConfig.PULLS do
		clips[pull.clip] = true
	end
	local count = 0
	for clip in clips do
		local source = fs.readFile(`src/client/Effects/CaptureMotion/Clips/{clip}.luau`)
		local name = source:match('player = "([%w_]+)"')
		assert(name and CaptureSceneConfig.ANIMATIONS[name] ~= nil, `animation non déclarée : {clip}`)
		assert(
			string.match(CaptureSceneConfig.ANIMATIONS[name], "^rbxassetid://%d+$"),
			`animation non publiée : {name} (la scène serait absente du jeu publié)`
		)
		count += 1
	end
	assert(count == 8)
	-- Tout monstre du jeu a sa scène
	for id in monsters:gmatch('\n\t\tid = "(%w+)"') do
		if ExclusiveMonsterConfig.POWER[id] == nil then -- jamais capturé
			assert(CaptureSceneConfig.MONSTERS[id], `monstre sans scène de capture : {id}`)
		end
	end
	-- Monstres qui ont leurs propres clips : tous présents, avec leur carrure ; durée identique à celle du joueur
	local motion = fs.readFile("src/client/Effects/CaptureMotion/init.luau")
	local list = motion:match("local OWN: { Family } = (%b{})")
	local own: { [string]: boolean } = {}
	for id in list:gmatch('"(%w+)"') do
		own[id] = true
		assert(CaptureSceneConfig.MONSTERS[id], `clips sans scène : {id}`)
		local folder = `src/client/Effects/CaptureMotion/Clips/{id}`
		assert(fs.isFile(`{folder}/Rig.luau`), `carrure absente : {id}`)
		-- La taille du monstre vient de la hauteur d'un os : au ras du sol, on diviserait par zéro
		local rig = fs.readFile(`{folder}/Rig.luau`)
		local bone = rig:match('scaleBone = "(%w+)"')
		local height = tonumber(rig:match(`\n\t\t{bone} = Vector3%.new%([^,]+, ([^,]+),`))
		assert(height and height > 0.3, `{id} : hauteur de {bone} inutilisable`)
		for clip in clips do
			local _, frames = fs.readFile(`{folder}/{clip}.luau`):gsub('\n\t\t"', "")
			local _, player = fs.readFile(`{folder}/../{clip}.luau`):gsub('\n\t\t"', "")
			assert(frames > 0 and frames == player, `{id}/{clip} : {frames} images, joueur {player}`)
		end
	end
	for id, look in CaptureSceneConfig.SECRETS do
		assert(own[id], `Secret sans clips à lui : {id}`)
		for _, hex in { look.glow, look.edge, table.unpack(look.debris) } do
			assert(hex:match("^%x%x%x%x%x%x$"), `couleur invalide : {hex}`)
		end
	end
end)

print("\nÉconomie")
local economy = require("../tools/sim/EconomyModel")(loadModule, fs.readFile)

test("indicateur de difficulté : fidèle aux chances réelles simulées", function()
	local CaptureConfig = loadModule("src/shared/Config/CaptureConfig.luau")
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local GrappleConfig = loadModule("src/shared/Config/GrappleConfig.luau")
	-- Facile et Moyen : même un joueur occasionnel réussit ; Difficile : le joueur moyen réussit presque toujours, pas
	-- l'occasionnel ; Extrême : le joueur moyen échoue souvent
	local casualHardFails, impossibleSeen = false, false
	-- Peu de combinaisons (la simulation est lente) ; elles couvrent tous les efforts, de 0,03 à 1,65
	for _, zone in { "EnchantedForest" } do
		for _, grapple in { "Starter", "Vine", "Amber" } do
			for _, level in { 1, 5, 10 } do
				local power = CaptureLogic.powerAgainst(GrappleConfig.getStats(grapple, level), zone)
				for _, rarity in economy.RARITIES do
					local id = CaptureLogic.shownLevelFor(CaptureConfig.DIFFICULTIES[rarity], power).id
					local casual = economy.captureOdds(rarity, grapple, level, zone, "casual").chance
					local average = economy.captureOdds(rarity, grapple, level, zone, "average").chance
					local what = `{rarity}, {grapple} niv. {level}, {zone} : {id}, {casual} / {average}`
					if id == "Easy" or id == "Medium" then
						assert(casual >= 0.9, what)
					elseif id == "Hard" then
						assert(average >= 0.75, what)
						casualHardFails = casualHardFails or casual < 0.5
					elseif id == "Impossible" then
						assert(economy.captureOdds(rarity, grapple, level, zone, "expert").chance == 0, what)
						impossibleSeen = true
					else
						assert(average <= 0.75, what)
					end
				end
			end
		end
	end
	assert(casualHardFails and impossibleSeen)
end)
local EconomyZones = economy.ZONES
local EconomyStore = loadModule("src/shared/Config/GrappleStoreConfig.luau")

test("économie : entrer dans un monde rapporte plus que rester sur l'île avancée du précédent", function()
	-- Valeur moyenne d'une capture sur une île, bonus exclus
	local rewards = loadModule("src/shared/Config/EconomyConfig.luau").CAPTURE_REWARDS
	local function value(zone, tierId)
		local total, weights = 0, 0
		for rarity, weight in SpawnConfig.TIERS[tierId].rarityWeights do
			if economy.species[zone.id][rarity] then
				total += weight * rewards[rarity]
				weights += weight
			end
		end
		return total / weights * zone.coinMultiplier
	end
	for i = 2, #EconomyZones do
		local new, old = value(EconomyZones[i], "Intermediate"), value(EconomyZones[i - 1], "Advanced")
		assert(new > old, `{EconomyZones[i].id} : {new} contre {old}`)
	end
end)
test("économie : primes uniques à l'échelle des mondes", function()
	local first = EconomyZones[1]
	for _, zone in EconomyZones do
		local m = zone.coinMultiplier
		assert(zone.collectionReward == first.collectionReward * m, `{zone.id} : collection`)
		assert(zone.world.parkour.reward == first.world.parkour.reward * m, `{zone.id} : parcours`)
		assert(zone.world.secrets[1].reward == first.world.secrets[1].reward * m, `{zone.id} : secret`)
	end
end)
test("économie : partie simulée dans les objectifs (joueur moyen, 8 h)", function()
	local run = economy.play({ player = "average", hours = 8, seed = 11 })
	-- Heure d'arrivée dans chaque monde (tools/sim/economy_sim ; objectifs du plan : 1 / 2,5 / 4,25 / 6,25 / 8,25 h,
	-- pour un joueur réel, moins efficace que le joueur simulé)
	local bounds = { { 0, 0 }, { 0.4, 1.2 }, { 0.9, 2.5 }, { 1.6, 4 }, { 3, 6 }, { 5, 8 } }
	for i, bound in bounds do
		local zone = run.zones[i]
		assert(zone, `monde {i} jamais atteint`)
		assert(zone.at / 3600 >= bound[1] and zone.at / 3600 <= bound[2], `{zone.id} : {zone.at / 3600} h`)
		local bag, total = run.zoneSources[i], 0
		for _, coins in bag do
			total += coins
		end
		assert(bag.captures / total > 0.5, `{zone.id} : les captures ne sont plus la première source de pièces`)
	end
end)

test("aire de monstres : disque + rectangle tourné, bords et tirage uniforme", function()
	local angle = math.rad(30)
	local ux, uz = math.cos(angle), math.sin(angle)
	-- centre à 40 du disque dans le sens de la profondeur : les deux formes se chevauchent
	local rect = { x = -uz * 40, z = ux * 40, ux = ux, uz = uz, halfWidth = 10, halfDepth = 30 }
	local rects = { rect }
	local function point(along: number, across: number): (number, number)
		return rect.x + along * ux - across * uz, rect.z + along * uz + across * ux
	end
	local x, z = point(9, 29)
	assert(SpawnShape.contains(20, rects, x, z, 0), "coin du rectangle")
	assert(not SpawnShape.contains(20, {}, x, z, 0), "sans rectangle : hors du disque")
	x, z = point(12, 29)
	assert(not SpawnShape.contains(20, rects, x, z, 0) and SpawnShape.contains(20, rects, x, z, 3), "marge")
	-- Point dehors : ramené au bord le plus proche ; dedans : inchangé
	local cx, cz = SpawnShape.clamp(20, rects, x, z)
	local ex, ez = point(10, 29)
	near(cx, ex, 1e-6, "clamp x")
	near(cz, ez, 1e-6, "clamp z")
	cx, cz = SpawnShape.clamp(20, {}, 0, 50)
	near(cz, 20, 1e-6, "disque seul")
	cx, cz = SpawnShape.clamp(20, rects, 3, 4)
	assert(cx == 3 and cz == 4, "un point dedans ne bouge pas")
	-- Tirage : jamais dehors, même densité dans le disque et dans le rectangle seul
	local state = 12345
	local function nextNumber(): number
		state = state * 16807 % 2147483647
		return state / 2147483647
	end
	local core, tip, draws = 0, 0, 100000
	for _ = 1, draws do
		local px, pz = SpawnShape.random(20, rects, nextNumber)
		assert(SpawnShape.contains(20, rects, px, pz, 1e-6), "point tiré dehors")
		if px * px + pz * pz <= 400 then
			core += 1
		else
			local across = (pz - rect.z) * ux - (px - rect.x) * uz
			tip += if across > 0 then 1 else 0 -- moitié extérieure, sans chevauchement : 20 × 30
		end
	end
	near(tip / core, 600 / (math.pi * 400), 0.02, "densité")
end)

test("extensions des îles : elles touchent le disque de l'île (à 60 studs au plus du centre)", function()
	for _, zone in ZoneConfig.getOrdered() do
		for _, area in if zone.world then zone.world.areas else {} do
			for _, extension in area.extensions or {} do
				assert(extension.width > 0 and extension.depth > 0, area.id)
				local gapX = math.max(0, math.abs(extension.x) - extension.width / 2)
				local gapZ = math.max(0, math.abs(extension.z) - extension.depth / 2)
				assert(math.sqrt(gapX ^ 2 + gapZ ^ 2) <= 60.5, `{zone.id}/{area.id} : extension détachée`)
			end
		end
	end
end)

print("Visée tactile du grappin")
test("assistance : proche du viseur seulement, le plus près d'abord", function()
	local AimAssist = loadModule("src/shared/Modules/AimAssist.luau")
	local function box(x, y, distance, current)
		return { left = x - 10, right = x + 10, top = y - 10, bottom = y + 10, distance = distance, current = current }
	end
	local function best(list)
		return AimAssist.rank(list, 100, 100, 40, 1.3)[1]
	end
	near(AimAssist.gap(box(140, 100, 1), 100, 100), 30, 1e-9, "écart au bord")
	assert(AimAssist.gap(box(105, 95, 1), 100, 100) == 0, "dans la boîte")
	assert(best({}) == nil, "aucun monstre")
	assert(best({ box(151, 100, 5) }) == nil, "hors du cercle")
	assert(best({ box(150, 100, 5) }) == 1, "au bord du cercle")
	assert(best({ box(145, 100, 5), box(120, 100, 50) }) == 2, "le plus près du viseur")
	assert(best({ box(100, 100, 50), box(104, 100, 20) }) == 2, "à égalité, le plus près du joueur")
end)
test("assistance : la cible actuelle est gardée un peu plus longtemps, pas indéfiniment", function()
	local AimAssist = loadModule("src/shared/Modules/AimAssist.luau")
	local function box(x, current)
		return { left = x, right = x + 10, top = 90, bottom = 110, distance = 10, current = current }
	end
	local function best(list)
		return AimAssist.rank(list, 100, 100, 40, 1.3)[1]
	end
	assert(best({ box(124), box(126, true) }) == 2, "pas d'hésitation entre deux monstres")
	assert(best({ box(110), box(126, true) }) == 1, "un monstre nettement plus proche l'emporte")
	assert(best({ box(150, true) }) == 1 and best({ box(150) }) == nil, "rayon élargi pour la cible actuelle")
	assert(best({ box(153, true) }) == nil, "puis relâchée")
end)

print("Ciel et musique")
test("emprise d'un monde : ses îles et tout ce qu'il y a entre elles", function()
	local WorldShape = loadModule("src/shared/Modules/WorldShape.luau")
	-- Montagnes glacées : positions relevées dans la place
	local ice = {
		{ x = -929, z = 352, radius = 78 },
		{ x = -1075, z = 536, radius = 72 },
		{ x = -1129, z = 229, radius = 72 },
		{ x = -1334, z = 424, radius = 92 },
	}
	assert(WorldShape.contains(ice, -929, 352, 0), "centre d'une île")
	assert(WorldShape.contains(ice, -1128, 388, 0), "milieu des escaliers")
	assert(WorldShape.contains(ice, -1106, 384, 0), "grotte du Cœur gelé")
	assert(not WorldShape.contains(ice, 0, 60, 80), "hub")
	assert(not WorldShape.contains(ice, -539, 284, 80), "milieu du parcours")
	-- Une seule île, puis aucune
	local one = { { x = 0, z = 0, radius = 10 } }
	assert(WorldShape.contains(one, 12, 0, 3) and not WorldShape.contains(one, 12, 0, 1), "marge")
	assert(not WorldShape.contains({}, 0, 0, 80), "monde sans île")
end)
test("une musique par zone : le hub et chaque monde ont la leur", function()
	local MUSIC = loadModule("src/shared/Config/SoundConfig.luau").MUSIC
	local expected = { Hub = true }
	for _, zone in ZoneConfig.ZONES do
		if zone.world then
			expected[zone.world.folder] = true
		end
	end
	local seen = {}
	for theme in expected do
		local def = MUSIC.THEMES[theme]
		assert(def, `zone sans musique : {theme}`)
		assert(def.id:match("^rbxassetid://%d+$"), `id invalide : {theme}`)
		assert(def.volume > 0 and def.volume <= 1, `volume : {theme}`)
		assert(not seen[def.id], `musique déjà prise : {theme}`)
		seen[def.id] = true
	end
	for theme in MUSIC.THEMES do
		assert(expected[theme], `musique sans zone : {theme}`)
	end
end)
test("musiques de combat : une par situation, différentes de celles des zones", function()
	local MUSIC = loadModule("src/shared/Config/SoundConfig.luau").MUSIC
	local seen = {}
	for _, def in MUSIC.THEMES do
		seen[def.id] = true
	end
	for theme, def in MUSIC.BATTLE do
		assert(MUSIC.THEMES[theme] == nil, `même clé qu'une zone : {theme}`)
		assert(def.id:match("^rbxassetid://%d+$") and not seen[def.id], `id : {theme}`)
		assert(def.volume > 0 and def.volume <= 1, `volume : {theme}`)
		seen[def.id] = true
	end
	assert(MUSIC.captureVolume > 0 and MUSIC.captureVolume < 1, "baisse en capture")
	for _, phase in { "Wave", "Running", "Pause" } do
		for _, boss in { true, false } do
			assert(MUSIC.BATTLE[BattleLogic.musicFor(phase, boss, 1, 1)], `phase sans musique : {phase}`)
		end
	end
	local musicFor = BattleLogic.musicFor
	assert(musicFor("Running", true, 0, 0) == "Boss" and musicFor("Running", false, 0, 0) == "Wave", "Infini")
	assert(musicFor("Wave", true, 7, 5) == "Wave" and musicFor("Wave", true, 7, 1) == "Boss", "boss resté seul")
	assert(musicFor("Wave", true, 20, 9) == "Boss" and musicFor("Wave", true, 40, 9) == "Boss", "fin de zone")
	assert(musicFor("Wave", true, 7, 4, "Boss") == "Boss", "sbires : la musique du boss reste")
	assert(musicFor("Wave", false, 7, 1, "Boss") == "Wave", "boss vaincu avant les autres")
	for _, phase in { "", "Setup", "Over", "Destroyed" } do
		assert(musicFor(phase, false, 1, 0) == nil, `musique hors combat : {phase}`)
	end
end)
test("ambiances : une par monde, réglages dans les bornes", function()
	local AMBIENCES = loadModule("src/shared/Config/SoundConfig.luau").AMBIENCES
	local worlds = {}
	for _, zone in ZoneConfig.ZONES do
		if zone.world then
			worlds[zone.world.folder] = true
			assert(AMBIENCES[zone.world.folder], `monde sans ambiance : {zone.world.folder}`)
		end
	end
	for world, def in AMBIENCES do
		assert(worlds[world], `ambiance sans monde : {world}`)
		assert(def.loop or def.calls, `ambiance vide : {world}`)
		assert((def.calls == nil) == (def.interval == nil), `bruits isolés sans rythme : {world}`)
		if def.loop then
			assert(def.loop.id:match("^rbxassetid://%d+$"), `fond : {world}`)
			assert(def.loop.volume > 0 and def.loop.volume <= 1, `volume du fond : {world}`)
		end
		for _, call in def.calls or {} do
			assert(call.id:match("^rbxassetid://%d+$") and call.volume > 0 and call.volume <= 10, `bruit : {world}`)
		end
		if def.interval then
			assert(def.interval.min >= 1 and def.interval.max > def.interval.min, `rythme : {world}`)
		end
	end
end)
test("bruits des boutiques : chaque comptoir a les siens, dans les bornes", function()
	local SHOP_CALLS = loadModule("src/shared/Config/SoundConfig.luau").SHOP_CALLS
	for _, shop in { "GrappleStore", "Upgrades", "Summoning", "Cosmetics", "Missions", "Bestiary", "Shop" } do
		assert(SHOP_CALLS[shop], `boutique sans bruit : {shop}`)
	end
	for shop, def in SHOP_CALLS do
		assert(#def.calls > 0 and def.interval.min >= 1 and def.interval.max > def.interval.min, `rythme : {shop}`)
		for _, call in def.calls do
			assert(call.id:match("^rbxassetid://%d+$") and call.volume > 0 and call.volume <= 10, `bruit : {shop}`)
		end
	end
end)
test("bruitages : id valide, volume et réglages dans les bornes", function()
	local SOUNDS = loadModule("src/shared/Config/SoundConfig.luau").SOUNDS
	for name, def in SOUNDS do
		assert(def.id:match("^rbxassetid://%d+$"), `id invalide : {name}`)
		assert(def.volume > 0 and def.volume <= 10, `volume : {name}`)
		assert(def.pitch == nil or (def.pitch > 0 and def.pitch < 0.5), `hauteur : {name}`)
		assert(def.start == nil or (def.start > 0 and def.start < 5), `début : {name}`)
		assert(def.stop == nil or def.stop > (def.start or 0), `fin : {name}`)
	end
	-- Un nom inconnu envoyé par le serveur avec un message serait ignoré sans erreur
	for _, name in { "CaptureStruggle", "CaptureEscapeGrand", "DragonRoar", "Discovery", "Defeat" } do
		assert(SOUNDS[name], `bruitage absent : {name}`)
	end
	for _, name in { "Denied", "Unlock", "Checkpoint", "ParkourDone", "Purchase" } do
		assert(SOUNDS[name], `bruitage de message absent : {name}`)
	end
end)

test("interface : aucun emoji dans src, toute icône « :nom: » existe", function()
	local ICONS = loadModule("src/shared/Config/IconConfig.luau").ICONS
	local found = {}
	local function isEmoji(code: number): boolean
		-- ★ (difficulté) et les flèches → sont de simples caractères de police
		return code >= 0x1F000
			or code == 0xFE0F
			or (code >= 0x2600 and code <= 0x27BF and code ~= 0x2605)
			or (code >= 0x2300 and code <= 0x23FF)
			or (code >= 0x2B00 and code <= 0x2BFF)
	end
	local function check(path: string)
		for number, line in fs.readFile(path):split("\n") do
			local code = line:match("^(.-)%-%-") or line -- commentaires libres
			for _, point in utf8.codes(code) do
				if isEmoji(point) then
					table.insert(found, `emoji {path}:{number}`)
				end
			end
			for name in code:gmatch(":([%l_%d]+):") do
				if ICONS[name] == nil then
					table.insert(found, `icône « {name} » inconnue {path}:{number}`)
				end
			end
		end
	end
	local function walk(folder: string)
		for _, name in fs.readDir(folder) do
			local path = `{folder}/{name}`
			if fs.isDir(path) then
				walk(path)
			elseif name:match("%.luau$") then
				check(path)
			end
		end
	end
	walk("src")
	assert(#found == 0, table.concat(found, "\n"))
end)

test("ouverture : chaque familier et chaque style a son niveau, ses bruitages existent", function()
	local Opening = loadModule("src/shared/Config/OpeningConfig.luau")
	local SOUNDS = loadModule("src/shared/Config/SoundConfig.luau").SOUNDS
	for _, pet in loadModule("src/shared/Config/PetConfig.luau").PETS do
		assert(Opening.LEVELS[pet.rarity], pet.rarity)
	end
	for _, style in loadModule("src/shared/Config/PremiumConfig.luau").STYLES do
		assert(Opening.LEVELS[style.rarity], style.rarity)
	end
	for _, name in Opening.AUDIO do
		assert(SOUNDS[name], name)
	end
	local ordered = {}
	for id, level in Opening.LEVELS do
		assert(SOUNDS[level.chime], id)
		assert(level.anticipation >= 0.5 and level.anticipation <= 1.5, id)
		table.insert(ordered, level)
	end
	table.sort(ordered, function(a, b)
		return a.order < b.order
	end)
	for index = 2, #ordered do
		for _, field in { "anticipation", "sparks", "rays", "shake", "zoom", "bloom", "flash" } do
			assert(ordered[index][field] >= ordered[index - 1][field], `{field} baisse au rang {index}`)
		end
	end
end)

test("ouverture : fausse alerte rare, toujours vers le haut, vraie rareté montrée avant l'objet", function()
	local Opening = loadModule("src/shared/Config/OpeningConfig.luau")
	local Logic = loadModule("src/shared/Modules/OpeningLogic.luau")
	assert(Logic.best({ "Rare", "Divine", "Epic" }) == "Divine")
	local state = 7
	local rng = {}
	function rng:NextNumber()
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
	for rarity, level in Opening.LEVELS do
		local fakes = 0
		for _ = 1, 4000 do
			local plan = Logic.plan(rarity, rng)
			assert(plan.announceAt < plan.openAt, "annonce avant l'ouverture")
			assert(Logic.rarityAt(plan, 0) == nil, "aucun indice au départ")
			assert(Logic.rarityAt(plan, plan.openAt) == rarity, "vraie rareté avant l'objet")
			if plan.fakeOut then
				fakes += 1
				assert(Logic.level(plan.shown).order < level.order, "fausse alerte vers le bas")
			else
				assert(plan.shown == rarity and plan.openAt <= 1.5)
			end
			for step = 0, 20 do
				local charge = Logic.charge(plan, plan.openAt * step / 20)
				assert(charge >= 0 and charge <= 1)
			end
			assert(math.abs(Logic.charge(plan, plan.openAt) - 1) < 1e-6)
		end
		if level.order < Opening.FAKE_OUT_FROM then
			assert(fakes == 0, rarity)
		else
			assert(math.abs(fakes / 4000 - Opening.FAKE_OUT_CHANCE) < 0.03, rarity)
		end
	end
end)

test("ouverture : volume conservé, éventail sans chevauchement, cartes posées à leur place", function()
	local Logic = loadModule("src/shared/Modules/OpeningLogic.luau")
	for phase = 0, 1, 0.1 do
		local width, height = Logic.pose(phase, 1)
		assert(math.abs(width * height - 1) < 1e-9)
	end
	for _, count in { 1, 3, 5, 6, 10 } do
		local slots = Logic.fan(count)
		assert(#slots == count and slots[1].row == 0 and math.abs(slots[1].x) <= 0.5, "meilleure place au centre")
		local seen = {}
		for _, slot in slots do
			local key = `{slot.row}/{slot.x}`
			assert(not seen[key], key)
			seen[key] = true
		end
	end
	local forward, arc = Logic.flight(1)
	assert(forward == 1 and math.abs(arc) < 1e-9)
end)

test("état du joueur : un menu branché en retard reçoit le dernier état de chaque partie", function()
	local feed = loadModule("src/shared/Modules/StateFeed.luau").new()
	local early, late = {}, {}
	feed.connect(function(section, payload)
		table.insert(early, `{section}:{payload.value}`)
	end)
	feed.publish("Missions", { period = "Daily", value = 1 })
	feed.publish("Missions", { period = "Weekly", value = 2 })
	feed.publish("DailyReward", { value = 3 })
	feed.publish("Missions", { period = "Daily", value = 4 })
	feed.connect(function(section, payload)
		table.insert(late, `{section}:{payload.value}`)
	end)
	assert(table.concat(late, " ") == "Missions:4 Missions:2 DailyReward:3", table.concat(late, " "))
	feed.publish("Gacha", { value = 5 })
	assert(late[4] == "Gacha:5" and #late == 4, "puis chaque message une seule fois")
	assert(#early == 5 and early[5] == "Gacha:5")
end)

test("capture : un état en retard n'efface plus la touche affichée", function()
	local order = loadModule("src/shared/Modules/MessageOrder.luau").new()
	order.mark(10) -- « Started »
	assert(order.accept(11) and order.accept(13), "états dans l'ordre")
	assert(not order.accept(12) and not order.accept(13), "état périmé ou en double")
	order.mark(20) -- touche du QTE
	assert(not order.accept(19), "état « Reel » envoyé avant la touche")
	assert(order.accept(21))
	order.mark(15) -- message fiable retardé : ne fait pas reculer
	assert(not order.accept(18) and not order.accept(nil) and not order.accept(0 / 0))
	assert(order.accept(22))
end)

test("capture : la première touche d'un QTE laisse plus de temps, les suivantes non", function()
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local CaptureConfig = loadModule("src/shared/Config/CaptureConfig.luau")
	local power = { pullPower = 1, clickPower = 1, fillSpeed = 1.2 }
	for rarity, difficulty in CaptureConfig.DIFFICULTIES do
		local normal = difficulty.qteWindow * 1.2
		local first = CaptureLogic.promptWindow(difficulty, power, 1)
		assert(math.abs(first - normal - CaptureConfig.QTE_FIRST_PROMPT_BONUS) < 1e-9, rarity)
		assert(math.abs(CaptureLogic.promptWindow(difficulty, power, 2) - normal) < 1e-9, rarity)
	end
end)

test("capture : le délai du QTE suit le ping, avec un plafond", function()
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local CaptureConfig = loadModule("src/shared/Config/CaptureConfig.luau")
	local base, cap = CaptureConfig.QTE_LATENCY_GRACE, CaptureConfig.QTE_MAX_PING_GRACE
	assert(CaptureLogic.latencyGrace(0) == base and CaptureLogic.latencyGrace(-1) == base)
	assert(math.abs(CaptureLogic.latencyGrace(0.2) - base - 0.2) < 1e-9)
	assert(CaptureLogic.latencyGrace(30) == base + cap and CaptureLogic.latencyGrace(0 / 0) == base)
end)

test("capture : le délai du QTE court à partir de l'affichage chez le joueur", function()
	local CaptureLogic = loadModule("src/shared/Modules/CaptureLogic.luau")
	local CaptureConfig = loadModule("src/shared/Config/CaptureConfig.luau")
	local grace = CaptureConfig.QTE_LATENCY_GRACE
	local sent = CaptureLogic.promptDeadline(100, 1, 0)
	assert(math.abs(sent - (101 + grace + CaptureConfig.QTE_SHOW_WAIT)) < 1e-9)
	assert(math.abs(CaptureLogic.shownDeadline(sent, 101.5, 1, 0) - (102.5 + grace)) < 1e-9, "écran figé 1,5 s")
	assert(CaptureLogic.shownDeadline(sent, 110, 1, 0) == sent, "jamais de temps en plus")
	local shown = CaptureLogic.shownDeadline(sent, 100.1, 1, 0)
	assert(CaptureLogic.shownDeadline(shown, 100.9, 1, 0) == shown, "message répété : sans effet")
end)

test("capture : le cercle du QTE ne saute pas à la fin quand l'image se fige", function()
	local PromptTimer = loadModule("src/shared/Modules/PromptTimer.luau")
	local timer = PromptTimer.new(1)
	for _, dt in { 0.9, 1.4 } do -- gel pendant l'arrivée puis le dessin de la bulle
		local progress, started = timer.step(dt)
		assert(progress == 0 and not started)
	end
	local progress, started = timer.step(0.016)
	assert(progress == 0 and started, "part à la première image fluide")
	progress, started = timer.step(0.5)
	assert(math.abs(progress - 0.5) < 1e-9 and not started, "un seul départ")
	assert(timer.step(3) == 1)

	local slow = PromptTimer.new(1)
	local frames = 0
	repeat
		frames += 1
		local _, go = slow.step(0.2)
	until go or frames > 20
	assert(frames == PromptTimer.MAX_FRAMES, "appareil lent : part quand même")
end)

test("état du joueur : ProgressUpdated n'est écouté que par ProgressFeed", function()
	for _, name in fs.readDir("src/client/Controllers") do
		local source = fs.readFile(`src/client/Controllers/{name}`)
		assert(not source:find('getEvent("ProgressUpdated")', 1, true), name)
	end
end)

test("écran de chargement : chaque asset une fois, 100 % seulement à la fin", function()
	local Preload = loadModule("src/shared/Modules/PreloadLogic.luau")
	local seen = {}
	local ids = Preload.collectIds(
		{ "rbxassetid://1", { a = { "rbxassetid://2", "rbxassetid://1" } }, "", 5, "rbxassetid://" },
		seen
	)
	assert(#ids == 2 and seen["rbxassetid://1"] and seen["rbxassetid://2"])
	assert(#Preload.collectIds({ "rbxassetid://2" }, seen) == 0, "déjà pris")
	assert(#Preload.collectIds(loadModule("src/shared/Config/SoundConfig.luau"), {}) > 100)
	assert(Preload.percent(0, 200) == 0 and Preload.percent(1999, 2000) == 99 and Preload.percent(5, 5) == 100)
end)

test("écran de chargement : un asset qui ne répond jamais ne bloque pas le jeu", function()
	local Preload = loadModule("src/shared/Modules/PreloadLogic.luau")
	assert(Preload.isSettled(5, 5, 32, 0) and not Preload.isSettled(4, 5, 32, 1) and Preload.isSettled(4, 5, 32, 6))
	assert(not Preload.isSettled(100, 500, 32, 6), "il en reste beaucoup : on attend")

	-- Vrai AssetPreloader, temps accéléré 50 fois. `answer(id)` = réponse du faux ContentProvider
	local SPEED = 50
	local realTask = require("@lune/task")
	local function run(answer: (string) -> string, count: number)
		local ids = {}
		for index = 1, count do
			ids[index] = `rbxassetid://{index}`
		end
		local PROPERTIES = { ImageLabel = "Image", Sound = "SoundId", Animation = "AnimationId" }
		local function newInstance(class: string)
			local instance = { Name = class }
			function instance:IsA(name)
				return name == class
			end
			return instance
		end
		local root = {
			GetAttribute = function()
				return true
			end,
			GetDescendants = function()
				return {}
			end,
		}
		local modules = { PreloadLogic = Preload, Constants = { MODELS_READY = "ModelsReady" } }
		modules.IconConfig = { SHEETS = ids }
		modules.CaptureSceneConfig = { ANIMATIONS = {} }
		modules.SkyConfig, modules.SoundConfig, modules.SummonArtConfig = {}, {}, {}
		local names = setmetatable({}, {
			__index = function(_, name)
				return name
			end,
		})
		root.Shared = { Config = names, Modules = names, Constants = "Constants" }
		local services = {
			ReplicatedStorage = root,
			Workspace = root,
			ContentProvider = {
				PreloadAsync = function(_, list, callback)
					local id = list[1][PROPERTIES[list[1].Name]]
					local reply = answer(id)
					if reply == "never" then
						coroutine.yield()
					elseif reply == "error" then
						error("asset illisible")
					end
					callback(id, reply)
				end,
			},
		}
		local function clock()
			return os.clock() * SPEED
		end
		local env = setmetatable({
			game = {
				GetService = function(_, name)
					return services[name]
				end,
				IsLoaded = function()
					return true
				end,
			},
			require = function(name)
				return modules[name]
			end,
			Instance = { new = newInstance },
			Enum = { AssetFetchStatus = { Success = "Success" } },
			os = { clock = clock },
			task = {
				spawn = realTask.spawn,
				wait = function(seconds)
					return realTask.wait((seconds or 0.02) / SPEED)
				end,
			},
			warn = function() end,
		}, { __index = getfenv() })
		local source = fs.readFile("src/client/AssetPreloader.luau")
		local progress = luau.load(source, { debugName = "AssetPreloader", environment = env })().start()
		local start = clock()
		while not progress.finished and clock() - start < 120 do
			realTask.wait(0.005)
		end
		return progress, clock() - start
	end

	local progress = run(function()
		return "Success"
	end, 200)
	assert(progress.finished and progress.done == 200 and progress.failed == 0)

	local stuck, seconds = run(function(id)
		return if id == "rbxassetid://150" then "never" else "Success"
	end, 200)
	assert(stuck.finished and stuck.done == 199, `{stuck.done}`)
	assert(seconds < 15, `ouverture après {seconds} s`)

	local broken = run(function(id)
		return if id == "rbxassetid://7" then "error" else "Success"
	end, 200)
	assert(broken.finished and broken.done == 200 and broken.failed == 1, "une erreur compte comme un échec")

	-- Plus d'assets muets que de téléchargements en parallèle : la file avance quand même
	local many = run(function(id)
		return if (tonumber(id:match("%d+")) :: number) <= 40 then "never" else "Success"
	end, 200)
	assert(many.finished and many.done >= 160, `{many.done}`)
end)

print("Sécurité du déplacement et fin de session")

local MoveGuard = loadModule("src/shared/Modules/MoveGuard.luau")
local SessionGate = loadModule("src/shared/Modules/SessionGate.luau")

local function at(x: number, z: number, y: number?)
	return { x = x, y = y or 0, z = z }
end

test("déplacement : après un voyage du serveur, impossible d'aller ailleurs", function()
	local track = MoveGuard.new(0)
	MoveGuard.step(track, at(0, 0), 50, 0.5)
	MoveGuard.expect(track, at(1000, 0, 7))
	assert(MoveGuard.step(track, at(5000, 0), 50, 1) == nil, "une seule mesure fautive : tolérée (latence)")
	local back = MoveGuard.step(track, at(5000, 0), 50, 1.5)
	assert(back and back.x == 1000 and back.y == 7, "ramené à la destination du voyage")
	assert(MoveGuard.step(track, at(1010, 0), 50, 2) == nil and track.strikes == 0, "arrivée normale")
end)

test("déplacement : un nouveau personnage part d'un point d'apparition", function()
	local track = MoveGuard.new(0)
	assert(MoveGuard.step(track, at(20, 10), 50, 0.5, at(0, 0)) == nil and track.valid.x == 20)
	MoveGuard.forget(track)
	assert(MoveGuard.step(track, at(3000, 0), 50, 1, at(0, 0)) == nil)
	local back = MoveGuard.step(track, at(3000, 0), 50, 1.5)
	assert(back and back.x == 0, "ramené au point d'apparition")
	MoveGuard.forget(track)
	assert(MoveGuard.step(track, at(3000, 0), 50, 2, nil) == nil and track.valid.x == 3000, "map sans apparition")
end)

test("déplacement : course, chute et pic de latence isolé jamais corrigés", function()
	local track = MoveGuard.new(0)
	for i = 0, 20 do
		assert(MoveGuard.step(track, at(i * 13, 0, -i * 100), 51.6, 0.5 * (i + 1)) == nil)
	end
	assert(MoveGuard.step(track, at(300, 0), 51.6, 11) == nil, "pic")
	assert(MoveGuard.step(track, at(270, 0), 51.6, 11.5) == nil and track.strikes == 0, "retour à la normale")
end)

test("session : un seul passage par joueur, rendu par son propriétaire seulement", function()
	local gate = SessionGate.new()
	assert(SessionGate.acquire(gate, 1, "ancien") and SessionGate.acquire(gate, 1, "ancien"))
	assert(not SessionGate.acquire(gate, 1, "nouveau") and SessionGate.acquire(gate, 2, "autre"))
	SessionGate.release(gate, 1, "nouveau")
	assert(not SessionGate.acquire(gate, 1, "nouveau"), "rendu par un autre : ignoré")
	SessionGate.release(gate, 1, "ancien")
	assert(SessionGate.acquire(gate, 1, "nouveau"))
end)

-- Vrai DataService sur un faux DataStore lent. Le temps y passe 100 fois plus vite.
local function fakeServer()
	local realTask = require("@lune/task")
	local SPEED = 100
	local server = { saved = {}, latency = 1, closing = nil }
	local listeners = { PlayerAdded = {}, PlayerRemoving = {} }
	local function event(name: string)
		return {
			Connect = function(_, callback)
				table.insert(listeners[name], callback)
			end,
		}
	end
	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local result = {}
		for key, item in value do
			result[key] = copy(item)
		end
		return result
	end
	local fakeTask = {
		-- Comme dans Roblox : une erreur arrête ce fil seulement
		spawn = function(callback, ...)
			realTask.spawn(pcall, callback, ...)
		end,
		wait = function(seconds: number)
			if seconds >= 100 then
				coroutine.yield() -- sauvegarde régulière : jamais pendant le test
			end
			return realTask.wait(seconds / SPEED)
		end,
	}
	local store = {}
	function store.UpdateAsync(_, key: string, transform)
		fakeTask.wait(server.latency)
		local result = transform(copy(server.saved[key]))
		if result ~= nil then
			server.saved[key] = copy(result)
		end
		return result
	end
	local services = {
		DataStoreService = {
			GetDataStore = function()
				return store
			end,
			GetRequestBudgetForRequestType = function()
				return 10
			end,
		},
		HttpService = {
			GenerateGUID = function()
				return "serveur"
			end,
		},
		Players = {
			PlayerAdded = event("PlayerAdded"),
			PlayerRemoving = event("PlayerRemoving"),
			GetPlayers = function()
				return {}
			end,
		},
		ReplicatedStorage = {
			Shared = {
				Constants = { ATTRIBUTES = {} },
				Types = {},
				Config = {
					GrappleConfig = { DEFAULT_GRAPPLE = "Starter" },
					SettingsConfig = SettingsConfig,
					ZoneConfig = { DEFAULT_ZONE = "Forest" },
				},
				Modules = {
					SaveLogic = SaveLogic,
					SessionGate = SessionGate,
					Signal = {
						new = function()
							return { Fire = function() end, Connect = function() end }
						end,
					},
				},
			},
		},
		RunService = {
			IsStudio = function()
				return false
			end,
		},
	}
	local env = setmetatable({
		task = fakeTask,
		os = {
			clock = function()
				return os.clock() * SPEED
			end,
			time = os.time,
		},
		Enum = anything,
		warn = function() end,
		require = function(module)
			return module
		end,
		game = {
			PlaceId = 1,
			GetService = function(_, name)
				return services[name]
			end,
			BindToClose = function(_, callback)
				server.closing = callback
			end,
		},
	}, { __index = getfenv and getfenv() or _G })
	local source = fs.readFile("src/server/Services/DataService.luau")
	server.data = luau.load(source, { debugName = "DataService", environment = env })()
	server.data.init()
	server.data.start()
	function server.join(): any
		local player = { UserId = 7, Name = "Test", Parent = true, kicked = nil }
		function player.SetAttribute() end
		function player.Kick(_, message)
			player.kicked = message
		end
		for _, callback in listeners.PlayerAdded do
			realTask.spawn(callback, player)
		end
		return player
	end
	function server.leave(player)
		player.Parent = nil
		for _, callback in listeners.PlayerRemoving do
			realTask.spawn(callback, player)
		end
	end
	function server.waitFor(condition: () -> boolean)
		local deadline = os.clock() + 3
		while not condition() and os.clock() < deadline do
			realTask.wait(0.005)
		end
		return condition()
	end
	return server, realTask
end

test("sauvegarde : revenir aussitôt sur le même serveur garde tout et n'expulse pas", function()
	local server, realTask = fakeServer()
	local first = server.join()
	assert(server.waitFor(function()
		return server.data.get(first) ~= nil
	end))
	realTask.spawn(server.data.saveNow, first) -- une sauvegarde est en cours au moment du départ
	server.data.get(first).coins = 500
	server.leave(first)
	local second = server.join()
	assert(server.waitFor(function()
		return server.data.get(second) ~= nil
	end))
	assert(server.data.get(second).coins == 500, `pièces perdues : {server.data.get(second).coins}`)
	realTask.wait(0.1) -- l'ancien départ a largement fini
	assert(server.data.saveNow(second) and second.kicked == nil, "le verrou est resté au joueur revenu")
end)

test("sauvegarde : remise à zéro enregistrée, partie en cours comprise, reçus Robux gardés", function()
	local server, realTask = fakeServer()
	server.data.beforeRelease(function(player)
		server.data.get(player).coins += 50 -- gains d'une partie terminée au dernier moment
	end)
	local first = server.join()
	assert(not server.data.reset(first), "profil pas encore chargé")
	assert(server.waitFor(function()
		return server.data.get(first) ~= nil
	end))
	local data = server.data.get(first)
	data.coins, data.stars, data.pets.Sprig = 500, 80, 1
	data.processedReceipts.achat = 1
	realTask.spawn(server.data.saveNow, first) -- une sauvegarde de l'ancien profil est en vol
	assert(server.data.reset(first))
	assert(server.data.get(first) == data and data.coins == 0, "même table, vidée après la partie en cours")
	server.leave(first)
	local second = server.join()
	assert(server.waitFor(function()
		return server.data.get(second) ~= nil
	end))
	local after = server.data.get(second)
	assert(after.stars == 0 and next(after.pets) == nil and after.coins <= 50, "progression effacée")
	assert(after.processedReceipts.achat == 1, "un achat déjà livré ne doit pas l'être deux fois")
end)

test("sauvegarde : parti pendant son chargement, le joueur peut revenir", function()
	local server = fakeServer()
	local first = server.join()
	server.leave(first)
	local second = server.join()
	assert(server.waitFor(function()
		return server.data.get(second) ~= nil
	end))
	assert(server.data.saveNow(second) and second.kicked == nil)
end)

test("sauvegarde : arrêt du serveur et départ terminent la partie avant la dernière écriture", function()
	for _, shutdown in { true, false } do
		local server = fakeServer()
		server.data.beforeRelease(function()
			error("un service en panne ne bloque pas les autres")
		end)
		server.data.beforeRelease(function(player)
			server.data.get(player).infinite.bestLevel = 42
		end)
		local player = server.join()
		assert(server.waitFor(function()
			return server.data.get(player) ~= nil
		end))
		if shutdown then
			server.closing()
		else
			server.leave(player)
		end
		assert(server.waitFor(function()
			return server.saved.u_7.session == nil
		end))
		assert(server.saved.u_7.data.infinite.bestLevel == 42, `arrêt : {shutdown}`)
	end
end)

local AnalyticsConfig = loadModule("src/shared/Config/AnalyticsConfig.luau")
test("statistiques : entonnoirs dans les limites de Roblox et alignés sur le guide et les mondes", function()
	local steps, worlds = AnalyticsConfig.ONBOARDING, AnalyticsConfig.WORLDS
	assert(#steps == 14 and #steps <= 100, `{#steps} étapes de tutoriel`)
	assert(steps[1] == "Joined" and steps[2] == "FirstCapture" and steps[14] == "Wave20")
	assert(
		table.concat(worlds, " ")
			== "FirstCapture Unlock_DesertMystery Unlock_FrozenMountains Unlock_Volcano "
				.. "Unlock_SkyIslands Unlock_MysteryDimension CampaignComplete",
		table.concat(worlds, " ")
	)
	assert(AnalyticsConfig.worldStep("DesertMystery") == 2 and AnalyticsConfig.worldStep("MysteryDimension") == 6)
	assert(AnalyticsConfig.worldStep(ZoneConfig.DEFAULT_ZONE) == nil and AnalyticsConfig.WORLD_CAMPAIGN_COMPLETE == 7)
end)

test("statistiques : premières minutes dans l'ordre, un événement par quête annexe", function()
	local minutes, nextMinute = AnalyticsConfig.MINUTES, AnalyticsConfig.nextMinute
	assert(
		table.concat(minutes, " ") == "Joined Moved ParkourStarted ParkourDone FirstThrow FirstHook FirstCapture",
		table.concat(minutes, " ")
	)
	assert(minutes[AnalyticsConfig.MINUTE_PARKOUR_DONE] == "ParkourDone")
	for index, minute in minutes do
		assert(nextMinute(index - 1, minute) == index, minute)
		assert(nextMinute(index, minute) == nil, `{minute} répété`)
	end
	-- Tir dans le vide avant la fin du parcours : ignoré ; monstre vraiment accroché : compté
	assert(nextMinute(1, "FirstThrow") == nil and nextMinute(3, "FirstThrow") == nil)
	assert(nextMinute(3, "FirstHook") == 6 and nextMinute(1, "ParkourStarted") == 3)

	local count = 0
	for _, name in AnalyticsConfig.SIDE_EVENTS do
		count += 1
		assert(#name <= 50, name)
	end
	assert(count == #GuideConfig.SIDE_QUESTS and count == 3, `{count} événements`)
	assert(AnalyticsConfig.SIDE_EVENTS.UpgradeGrapple == "SideQuest_UpgradeGrapple")
end)

test("statistiques : type de transaction et monde d'une vague", function()
	local kind, zone = AnalyticsConfig.transactionType, AnalyticsConfig.zoneOfWave
	assert(kind("Source", "StarPack_Stars100") == "IAP" and kind("Source", "Login") == "TimedReward")
	assert(kind("Source", "Capture_Rare") == "Gameplay" and kind("Source", "Admin") == "Admin")
	assert(kind("Sink", "World_DesertMystery") == "Shop" and kind("Sink", "RopeChest") == "Shop")
	assert(zone(1) == ZoneConfig.DEFAULT_ZONE and zone(20) == ZoneConfig.DEFAULT_ZONE)
	assert(zone(21) == "DesertMystery" and zone(40) == "DesertMystery" and zone(120) == "MysteryDimension")
end)

test("statistiques : premières minutes envoyées par le vrai TelemetryService", function()
	local sent, loaded, loops = {}, nil, {}
	local function key(name)
		return { Name = name }
	end
	local services = {
		AnalyticsService = {
			LogFunnelStepEvent = function(_, _, funnel, session, step, name)
				table.insert(sent, `{funnel}/{session}/{step}/{name}`)
			end,
			LogOnboardingFunnelStepEvent = function(_, _, step, name)
				table.insert(sent, `Tuto/{step}/{name}`)
			end,
			LogCustomEvent = function(_, _, name, value)
				table.insert(sent, `{name}/{value}`)
			end,
		},
		Players = {
			PlayerRemoving = { Connect = function() end },
			GetPlayers = function()
				return {}
			end,
		},
		ReplicatedStorage = { Shared = { Config = { AnalyticsConfig = AnalyticsConfig, ZoneConfig = ZoneConfig } } },
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		Workspace = {},
	}
	local dataService = {
		get = function() end,
		beforeRelease = function() end,
		onLoaded = function(callback)
			loaded = callback
		end,
	}
	local env = setmetatable({
		Enum = {
			AnalyticsCustomFieldKeys = {
				CustomField01 = key("CustomField01"),
				CustomField02 = key("CustomField02"),
				CustomField03 = key("CustomField03"),
			},
		},
		Vector3 = {
			new = function(x, y, z)
				return { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }
			end,
		},
		-- Boucles sans fin : avancées à la main, un tour par reprise
		task = {
			spawn = function(callback)
				local loop = coroutine.create(callback)
				table.insert(loops, loop)
				coroutine.resume(loop)
			end,
			wait = coroutine.yield,
		},
		script = { Parent = { DataService = dataService } },
		require = function(module)
			return module
		end,
		game = {
			GetService = function(_, name)
				return services[name]
			end,
		},
	}, { __index = getfenv and getfenv() or _G })
	local source = fs.readFile("src/server/Services/TelemetryService.luau")
	local telemetry = luau.load(source, { debugName = "TelemetryService", environment = env })()
	coroutine.resume(coroutine.create(telemetry.start))
	assert(loaded and #loops == 1)

	local function newPlayer(id: number)
		local root = { AssemblyLinearVelocity = { X = 0, Y = -40, Z = 0 } }
		function root.IsA()
			return true
		end
		local character = {}
		function character.FindFirstChild()
			return root
		end
		return { UserId = id, Character = character, root = root }
	end
	local function expect(...)
		local wanted = { ... }
		assert(table.concat(sent, " ") == table.concat(wanted, " "), table.concat(sent, " "))
		table.clear(sent)
	end
	local function profile(captures: number, parkours)
		return { guideStep = math.min(captures, 1), totalCaptures = captures, parkoursDone = parkours }
	end

	local player = newPlayer(7)
	loaded(player, profile(0, {}))
	expect("Tuto/1/Joined", "FirstMinutes/7/1/Joined")
	assert(coroutine.resume(loops[1]))
	expect() -- il tombe sur le spawn : pas encore un premier pas
	player.root.AssemblyLinearVelocity = { X = 12, Y = 0, Z = 10 }
	assert(coroutine.resume(loops[1]))
	assert(coroutine.resume(loops[1]))
	expect("FirstMinutes/7/2/Moved")
	telemetry.minute(player, "ParkourStarted")
	telemetry.minute(player, "FirstThrow") -- dans le vide, pendant le parcours
	telemetry.minute(player, "ParkourStarted")
	telemetry.minute(player, "ParkourDone")
	expect("FirstMinutes/7/3/ParkourStarted", "FirstMinutes/7/4/ParkourDone")
	for _ = 1, 2 do
		telemetry.minute(player, "FirstThrow")
		telemetry.minute(player, "FirstHook")
	end
	telemetry.minute(player, "FirstCapture")
	telemetry.minute(player, "FirstThrow")
	expect("FirstMinutes/7/5/FirstThrow", "FirstMinutes/7/6/FirstHook", "FirstMinutes/7/7/FirstCapture")

	-- Revenu sans capture, parcours déjà fini : reprend au premier tir
	local back = newPlayer(8)
	loaded(back, profile(0, { [ZoneConfig.DEFAULT_ZONE] = 1 }))
	telemetry.minute(back, "FirstThrow")
	expect("Tuto/1/Joined", "FirstMinutes/8/1/Joined", "FirstMinutes/8/5/FirstThrow")

	-- Ancien joueur : rien
	local veteran = newPlayer(9)
	loaded(veteran, profile(3, {}))
	telemetry.minute(veteran, "FirstThrow")
	expect()

	telemetry.sideQuest(veteran, "UsePortal")
	telemetry.sideQuest(veteran, "Inconnu")
	expect("SideQuest_UsePortal/1")
end)

test("statistiques : AnalyticsService n'est appelé que par TelemetryService", function()
	local function scan(folder)
		for _, name in fs.readDir(folder) do
			local path = `{folder}/{name}`
			if fs.isDir(path) then
				scan(path)
			elseif name ~= "TelemetryService.luau" and name:match("%.luau$") then
				assert(not fs.readFile(path):find('GetService("AnalyticsService")', 1, true), path)
			end
		end
	end
	scan("src")
end)

print(`\n{passed} réussis, {failures} échoués`)
if failures > 0 then
	process.exit(1)
end
