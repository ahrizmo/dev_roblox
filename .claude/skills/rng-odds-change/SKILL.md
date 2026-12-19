---
name: rng-odds-change
description: Procédure pour modifier le hasard de Hook Hunters — poids et pity des bannières de gacha gratuit ou Premium, nouvelle bannière, prix des tirages, poids d'apparition des monstres — en gardant « probabilités affichées = probabilités réelles », les tests Lune et la conformité Roblox des objets aléatoires payants. À utiliser quand l'utilisateur dit « change les taux », « équilibre le gacha », « nouvelle bannière », « modifie le pity », « rends ce monstre plus rare ».
---

# rng-odds-change

Exigence non négociable (`CLAUDE.md`, section 1, étapes 7 et 8) : **les probabilités affichées sont exactement
celles utilisées par le serveur**. Cela tient parce que serveur et interface appellent le **même code pur** :

| Hasard | Config | Logique (pure, testée) | Tirage serveur | Affichage |
|---|---|---|---|---|
| Gacha gratuit | `GachaConfig.BANNERS` | `GachaLogic` (`poolFor`, `odds`, `draw`, `nextPity`) | `GachaService` | `UI/GachaPanel` (via `odds`) |
| Gacha Premium | `PremiumConfig.BANNERS` | `GachaLogic` | `PremiumGachaService` | `UI/ShopPanel` (via `odds`) |
| Apparition des monstres | `MonsterConfig` (`spawnWeight`) | `WeightedRandom` (`pick`, `odds`) | `MonsterService` | `UI/BestiaryPanel` (`getZoneOdds`) |

## Règles

- Ne modifier **que la config** pour changer des taux. Ne jamais recalculer des probabilités à la main dans l'UI,
  ni coder un tirage à côté de `GachaLogic.draw` / `WeightedRandom.pick`.
- Toute modification de `GachaLogic` ou `WeightedRandom` = changement de règle : la justifier et ajouter un test.
- Le RNG reste côté serveur (`Random.new()`), jamais côté client.
- Avant d'écrire : montrer à l'utilisateur un tableau **avant / après** des probabilités de chaque objet
  (poids / somme), y compris pendant le pity (tirage parmi `pity.rarities` uniquement). Attendre sa validation.

## Bannière (gratuite ou Premium)

1. Chaque `items[i]` : `id` existant (`GrappleConfig.GRAPPLES` pour le gratuit, `PremiumConfig.STYLES` pour le
   Premium) et `rarity` **identique** à celle de l'objet (sinon les `assert` de démarrage des services échouent).
2. `weight` > 0 (un poids nul ne sort jamais : retirer l'objet plutôt). Utiliser des totaux ronds (1 000) pour que
   les pourcentages soient lisibles.
3. `pity = { threshold, rarities }` : au moins un objet de la bannière doit avoir une rareté de `pity.rarities`.
   Le compteur de pity est sauvegardé par bannière (`gachaPity`) : changer l'`id` d'une bannière remet les compteurs
   à zéro pour tout le monde. Le dire à l'utilisateur.
4. Gratuit : chaque objet a un prix dans `FRAGMENT_PRICES` (alternative sans hasard) et sa rareté dans
   `DUPLICATE_FRAGMENTS`.
5. Premium : chaque rareté a un remboursement de doublon > 0 (`DUPLICATE_REFUND`) et chaque style reste achetable
   directement (alternative pour les joueurs `ArePaidRandomItemsRestricted`). Coût en Étoiles (`costStars`) dans
   la config, jamais dans le code.

## Conformité Roblox (Premium et tout ce qui se paie, même indirectement, en Robux)

- Probabilités exactes de **tous** les résultats affichées avant l'achat, total 100 % (sinon mention d'arrondi).
- Pity annoncé (nombre de tirages) et compteur visible.
- `PolicyService:GetPolicyInfoForPlayerAsync` : joueur restreint (ou politique illisible) = aucun accès au tirage,
  alternative non aléatoire proposée.
- Pas de fausse urgence, pas de faux compte à rebours, aucun avantage décisif payant.
- Si la règle change (nouvelle bannière Premium, nouveau type d'objet payant) : **revérifier la documentation
  officielle Roblox à jour** (skill Roblox `rbx-docs-search`) avant de coder, et noter la date dans `CLAUDE.md`.

## Monstres

`spawnWeight` est relatif **à la zone** : changer un poids change les chances de tous les monstres de la zone.
Donner le tableau complet de la zone. Les chances exactes s'affichent aussi dans l'Output au démarrage du serveur.

## Tests et fin

1. `lune run tests/run` (ou `roblox-preflight`). Les tests vérifient pour **chaque** bannière, sans rien ajouter :
   probabilités = poids / somme, fréquences sur 200 000 tirages à 5 écarts-types, pity garanti au seuil,
   remise à zéro du compteur, fragments / remboursements présents.
2. Nouvelle règle (ex. pity progressif, bannière limitée) : ajouter son test dans `tests/run.luau` avant de coder.
   Ne jamais assouplir une tolérance pour faire passer un test.
3. Mettre à jour les pourcentages, seuils et prix cités dans `CLAUDE.md` (étapes 7 et 8).
4. Studio : ouvrir la fenêtre Invocation / Boutique et comparer les pourcentages affichés au tableau validé.
