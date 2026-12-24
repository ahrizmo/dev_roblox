---
name: add-game-content
description: Procédure pour ajouter ou modifier du contenu de jeu dans Hook Hunters — un monstre, un grappin ou une zone — en touchant tous les fichiers liés (configs, bannière du gacha, portail du camp, modèles Blender, tests). À utiliser quand l'utilisateur dit « ajoute un monstre », « nouveau grappin », « nouvelle zone », « crée le monstre Secret », « fais les modèles Blender du désert ».
---

# add-game-content

Le contenu est **piloté par les configs** (`src/shared/Config/`) : on n'écrit pas de code spécial par monstre,
grappin ou zone. Ce skill liste tous les fichiers à toucher pour ne rien oublier.

Règles communes (voir `CLAUDE.md`, section 1) :
- Noms, apparences et sons **originaux uniquement** ; aucun élément d'une autre franchise.
- Identifiants en anglais PascalCase (`id`), nom affiché en français (`displayName`).
- Avant d'écrire : proposer à l'utilisateur nom, rareté et valeurs, et attendre son choix (il fixe le gameplay).
- Après : lancer `roblox-preflight`, puis mettre à jour `CLAUDE.md` (liste des monstres / grappins / zones de l'étape
  concernée). Ne jamais dire « testé » sans test dans Studio (`studio-smoke-test`, puis le porteur du projet).

## Ajouter un monstre

1. **`MonsterConfig.luau`** : ajouter une entrée `MonsterDef` dans `MONSTERS` (copier un monstre de la même rareté
   comme base) :
   - `rarity` parmi `RarityConfig` (Common … Secret) ; `zone` = une clé existante de `ZoneConfig`.
   - `spawnWeight` : poids relatif **dans sa zone** (probabilité = poids / somme des poids de la zone). Annoncer à
     l'utilisateur les nouvelles chances de **tous** les monstres de la zone (elles changent toutes).
   - `behavior` selon la rareté : Commun / Peu commun = `Wander`, Rare / Épique = `Flee`, Légendaire+ = `Blink`.
   - **fuite** : ajouter son entrée dans `EscapeConfig.ESCAPES` (obligatoire, vérifié par les tests Lune).
   - **attaque au champ de bataille** : ajouter son entrée dans `AttackConfig` (triplet mouvement / frappe / impact unique, vérifié par les tests Lune).
   - `hitbox` plus grande que le corps (visée au doigt), `anim` (Hop / Bob / Float), `parts` (modèle en Parts de repli,
     rôles `body`, `head`, `wingL`, `wingR`, `legA`, `legB`, `orbit`, `glow`).
2. **Difficulté et récompense** viennent de la rareté : `CaptureConfig.DIFFICULTIES[rarity]` (repli silencieux sur
   Common si absente) et la récompense par rareté dans `EconomyConfig`. Les 7 raretés y sont déjà (Secret compris) ;
   n'y toucher que si l'utilisateur veut rééquilibrer.
3. **Modèle** : le style retenu est le **voxel** (19/12/2026). Deux façons :
   - blocs écrits dans `MonsterConfig` avec `vox` / `voxPair` / `voxLegs` / `voxEyes` (positions depuis le sol,
     `grounded(rootHeight, ...)`), un `pivot` pour les pattes, bras et tête ;
   - modèle voxel fait dans Blender (blocs enfants de groupes `<Nom>_Grp`) : exporter avec
     `tools/blender/export_voxel_model.py` vers `Config/VoxelModels/<Id>.luau`, puis `voxelModel(...)` (voir Lycanforge).
   L'ancien pipeline lisse (`generate_monsters.py`, import FBX) ne sert plus aux nouveaux monstres.
   Ne **jamais** éditer `src/server/World/MonsterModelStyle.luau` à la main : il est généré. Vérifier le rendu dans
   `assets/monsters/previews/`. L'import dans Studio et le `.rbxm` sont faits par le porteur du projet.
4. **Bestiaire** : rien à coder (lu depuis `MonsterConfig`). La récompense de collection de la zone se déclenche quand
   tous ses monstres sont découverts : prévenir que l'ajout d'un monstre la rend à nouveau atteignable seulement si
   `BestiaryService` le permet (vérifier, ne pas supposer).

## Ajouter un grappin

1. **`GrappleConfig.luau`** : ajouter une entrée dans `GRAPPLES` avec `grapple(displayName, rarity, range,
   projectileSpeed, cooldown, ropeStrength, pullPower, clickPower, fillSpeed, ropeColor, projectileColor)`.
   Rester cohérent avec la progression des grappins voisins ; les améliorations passent par
   `GrappleConfig.getStats(id, niveau)` (seule formule, ne pas la dupliquer).
2. **Bannière** : pour qu'il soit obtenable, l'ajouter dans `GachaConfig.BANNERS.<bannière>.items` avec `rarity`
   identique à `GrappleConfig` (sinon le garde-fou de démarrage de `GachaService` refuse). Changer les poids =
   suivre le skill **`rng-odds-change`** (probabilités, pity, tests).
3. **Fragments** (`GachaConfig`) : `DUPLICATE_FRAGMENTS` est indexé par **rareté** (déjà rempli) ;
   `FRAGMENT_PRICES` est indexé par **id de grappin** : y ajouter le nouveau grappin pour qu'il soit échangeable
   (alternative sans hasard).
4. Les **styles de corde Premium** (`PremiumConfig`) sont cosmétiques : ne jamais leur donner d'effet sur les stats.

## Ajouter une zone

1. **`ZoneConfig.luau`** : nouvelle entrée `ZoneDef` (`center` sans chevauchement avec les zones existantes ni le camp
   centré en `(0, 0.2, 48)`, `size`, `maxMonsters`, `spawnInterval`, `minSpawnDistance`, `order`,
   `unlock = { cost, requiredCaptures }`, `collectionReward`, `decor`).
2. **Décor** : `decor.style` est `"Forest" | "Desert"`. Un nouveau style demande du code dans
   `src/server/World/ZoneBuilder.luau` (et les obstacles relevés par `MonsterService` pour le contournement).
3. **Camp** : ajouter un portail `{ zoneId, angle }` dans `LobbyConfig` (angle libre, sans chevaucher les autres) ;
   `LobbyBuilder` pose aussi le portail « Retour au camp ».
4. **Monstres** : au moins un monstre par rareté prévue, avec `zone = "<nouvel id>"` (section ci-dessus).
5. Déblocage, barrière et contrôle d'accès sont génériques (`ZoneService`) : rien à coder sauf besoin nouveau.

## Champ de sauvegarde nouveau

Si le contenu demande une donnée de profil nouvelle, suivre `new-service-or-remote` (section « Sauvegarde »).
