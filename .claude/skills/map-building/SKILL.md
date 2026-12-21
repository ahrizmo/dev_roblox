---
name: map-building
description: Règles et procédure du chantier « Map » de Hook Hunters pour construire, déplacer ou corriger des décors dans Workspace.Map via le MCP Roblox Studio (hub, bâtiments, ponts, îles des mondes, quartiers). Couvre l'avatar de référence, les marches, la hauteur libre, l'écart de 0,05 stud entre faces, les fenêtres, les tags, les copies de secours, le relevé des superpositions, le test à pied et la mise à jour du journal docs/map-log.md. À utiliser quand l'utilisateur dit « construis », « pose », « ajoute un bâtiment / un pont / un quartier », « refais le décor », « agrandis l'île », « corrige le z-fighting », « vérifie qu'on passe », ou pour toute étape du chantier Map.
---

# map-building

La nouvelle map vit **dans le fichier de place**, pas dans Rojo. Le plan et les décisions sont dans le journal
`docs/map-log.md` (résumé dans `CLAUDE.md`, section « Nouvelle map ») : ce skill donne la **façon de travailler**, le journal
dit **quoi** construire et où. En cas de conflit, `CLAUDE.md`, le journal et le porteur du projet priment (puis ce skill, puis `roblox-building`, qui est tiers).

## 0. Avant de toucher la map

1. Charger en un seul appel ToolSearch les outils `Roblox_Studio` utiles (`list_roblox_studios`, `get_studio_state`,
   `execute_luau`, `multi_edit`, `search_game_tree`, `inspect_instance`, `start_stop_play`, `character_navigation`,
   `get_console_output`, `screen_capture`, `save_place`). Si les écritures en Edit échouent avec « No recording in
   progress » : voir la mémoire `studio-mcp-edit-bug` (redémarrer Studio, tuer le StudioMCP resté ouvert).
2. `list_roblox_studios` → place **Hook Hunters** (placeId 124772770831059), mode **Edit**. En cas de doute : demander.
3. Relire dans `docs/map-log.md` la partie du plan concernée (coordonnées, hauteurs, ce qui est en réserve dans
   `ServerStorage.HubChantier`). Une étape du chantier n'est commencée qu'après validation de la précédente.
4. Proposer d'abord un plan court (emplacement, dimensions, nombre de pièces estimé) avec **des suggestions**
   (`CLAUDE.md` section 15). Le porteur choisit, puis on construit.
5. **Copie de secours** avant tout gros changement (déplacement, agrandissement, suppression) : exporter le modèle en
   `.rbxm` dans `assets/map-backups/` (dossier non mappé par Rojo). **Ne plus garder de copie dans la place**
   (`MapBackups` a été retiré : il pesait plus que la map). Une copie de secours n'a **aucun tag** (les mettre dans
   l'attribut `_BackupTags`), sinon `GetTagged` compterait ses comptoirs ou portails en double.
6. Noter la **version de place** actuelle (pour l'écrire dans `docs/map-log.md` : « état avant = version N »).

## 1. Repères

- Nord = **−Z** (regard du joueur à l'apparition). Angles : 0° = +X, 90° = +Z.
- Hub : sol du plateau **8.2** (dessus de l'herbe), pavés / chemins **8.6**, place **8.65**, terrasse **12.2**
  (chemins 12.6 à 12.8). Les autres hauteurs sont dans `docs/map-log.md`.
- Arborescence : `Workspace.Map` → `Hub` (quartiers), `Shops`, `Portals`, `BattleArena`, `BossArena`, `Worlds/<Id>`
  (`Island`, `Bridge`). Un nouvel ensemble = un `Model` nommé clairement, avec des sous-modèles (`Decor`, `Stairs`…).
- Style **voxel cartoon** : blocs, couleurs nettes, aucun mesh à publier (sauf grappins exposés de `GrappleModelData`).

## 2. Règles de construction (non négociables)

### Avatar de référence
Jamais l'avatar du porteur du projet (trop petit). Référence = **R15 standard à l'échelle maximale** :
3.82 × 6.34, **HipHeight 2.77**.
- Hauteur libre **≥ 7.5** sur tout passage (jamais < 6.8) ; largeur **≥ 5**.
- Enseignes, linteaux, guirlandes, auvents au-dessus d'un passage : **≥ 7.5** du sol.
- Marches : **0.6 de haut au plus, 1.5 de profondeur** (1 × 1 bloque le personnage). Escalier = marches suspendues
  ou pleines, murets de chaque côté si dénivelé.
- Une marche de 2 studs doit se sauter : à éviter sur un trajet normal (dire quand il en reste une).

### Faces et z-fighting
- **Jamais moins de 0,05 stud entre deux faces parallèles qui se recouvrent** (dessus, dessous et côtés), si elles
  sont de couleur ou de matériau différents et restent visibles. La plus petite pièce dépasse de 0,05.
- Deux pavages voisins : 0,05 d'écart de hauteur (ex. 8.6 / 8.65 / 8.7).
- Un parvis ne déborde pas sur une avenue au même niveau.
- **Jamais de poutre, montant ou nervure au milieu d'une fenêtre.**

### Collisions et ancrage
- Tout est **`Anchored`**. Décor fin au-dessus de la tête (feuillages hauts, guirlandes, spores, lianes, légumes) :
  `CanCollide = false` ; ajouter `CanQuery = false` / `CanTouch = false` quand rien ne doit le viser.
- Voiles traversables (porte magique, tableau secret) : `CanCollide = false`, `CanQuery = false`.
- Battants de porte : **plaqués contre le mur**, jamais au milieu du passage (ils coincent le personnage).
- Bancs = `Seat`, placés hors des trajets principaux (spawn → sorties).

### Budget
- Indicatif : grand bâtiment ~400 pièces, boutique ≤ 200, portail ≤ 150, hub ≤ 2 500 (dépassé, accepté),
  monde ≤ 7 000. Lumières : **une sur deux ou une sur quatre éclaire** ; portée raisonnable (≤ 60).
- Donner à la fin le nombre de pièces, de lumières, de `Fire` et d'émetteurs ajoutés.

### Systèmes et tags
- Les repères des systèmes futurs se posent avec `CollectionService` + attributs (voir la liste dans `CLAUDE.md`, section « Nouvelle map », et `docs/map-log.md` :
  `ShopCounter` + `ShopId`, `PortalMembrane` + `WorldId`, `WorldEntry`, `WorldReturnPortal`, `LaneSlot`,
  `BossSpawnPoint`, `SecretZone`, `LeaderboardPanel` + `Stat`…). **Ne jamais renommer ni dé-taguer** un repère
  utilisé par le code sans vérifier dans `src/` (`grep` du tag / du nom).
- Décor animé côté client : tags lus par `HubDecorController` (`DecorSpin` + `SpinSpeed` / `BobHeight` / `BobSpeed`,
  `DecorPulseLight`, `WavingNpc` + `NpcName` / `Greeting`, `MarqueeLights`, `ConfettiZone`, `FireworkLauncher`…).
  Aucun `Script` dans la map : un nouveau comportement = un tag + du code dans le repo.
- Fonction « pas encore disponible » : `ProximityPrompt` avec l'attribut `LobbyAction` = `Soon` (nom = `ObjectText`).
- Textes affichés : français, aucun texte libre de joueur ; nom du jeu = **Hook Hunters**.
- Contenu **original uniquement** (aucun nom, logo ou décor d'une autre franchise).

## 3. Construire via le MCP

- Écrire les pièces par `execute_luau` (Edit) en petits lots cohérents (un sous-modèle par appel), avec une petite
  fonction d'aide `part(props)` dans le script ; tailles et positions **calculées** à partir des repères, pas à l'œil.
- Pour un ensemble tourné vers un point : construire en repère local puis `PivotTo(CFrame.lookAt(...))`.
- Après chaque lot : relire (`inspect_instance` / compte des pièces) avant d'enchaîner.
- Sauvegarder (`save_place`) aux étapes importantes et noter la version obtenue.

## 4. Vérifier (obligatoire avant de dire « fait »)

1. **Relevé des superpositions** (script `execute_luau` sur le modèle construit et ses voisins) : pour chaque paire de
   pièces proches, faces horizontales (dessus et dessous, y compris pièces tournées et cylindres debout) et faces
   verticales des pièces non tournées ; signaler les faces de couleur / matériau différents, à moins de 0,045 l'une de
   l'autre, qui se recouvrent et restent visibles. Corriger (+0,05) puis relancer jusqu'à **0 cas**.
2. **Hauteur libre** : raycasts verticaux en grille de 2 studs sur les sols de l'ensemble ; rien sous 6.8, viser 7.5.
3. **Test à pied en Play** avec l'avatar max :
   - côté serveur, `Humanoid:ApplyDescription` avec HeightScale 1.05, BodyTypeScale 1, ProportionScale 1, **et les
     parties du corps par défaut** (`Head`, `Torso`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg` = 0) ;
     **vérifier HipHeight = 2.77** avant de marcher ;
   - parcourir à pied chaque trajet : spawn → entrée → intérieur → comptoir / point d'intérêt → sortie, escaliers dans
     les deux sens. `character_navigation` ou `Humanoid:MoveTo` (si le pathfinding échoue sur portes et marches justes,
     marcher en ligne droite par les portes et le dire) ;
   - pour enchaîner : `Player:LoadCharacter()` puis réappliquer la description (une téléportation est annulée par
     `SecurityService`) ;
   - `get_console_output` : aucune erreur ; tester les invites (`ProximityPrompt`) concernées.
4. Arrêter Play, revenir en Edit. Une capture d'écran peut être noire : le rendu visuel reste **à valider par le
   porteur du projet**.

## 5. Terminer

1. Mettre à jour `docs/map-log.md` dans le même style que les entrées existantes : version de place,
   « testé via le MCP, à valider », emplacement (centre, façade, emprise), sous-modèles et tags, nombre de pièces /
   lumières, trajets testés, ce qui reste en réserve, et toute nouvelle règle apprise. Dans `CLAUDE.md`, ne toucher
   qu'au **résumé** de la section « Nouvelle map » (ligne « État », nouvelle règle, nouveau tag ou code lié à la map).
   Si `LobbyConfig.HUB_AREA` ou un repère lu par le code change, mettre à jour la config **et** le dire.
2. Exporter une copie `.rbxm` à jour si l'ensemble est terminé.
3. Rapport au porteur du projet : ce qui est posé, ce qui a été vérifié (relevé, hauteur libre, trajets), ce qui reste
   à regarder à l'œil, et **des suggestions** pour l'étape suivante. Ne jamais écrire « validé » sans son accord.
