---
name: terrain-hills
description: Recette des collines « comme au hub » de Hook Hunters, en Smooth Terrain avec herbe animée, roche sur les pentes et les sommets, et végétation clonée de Workspace.Map.Hub.HillVegetation (arbres, sapins, buissons, fleurs, rochers). Outil de référence : tools/studio/build_base_hills.luau (collines autour des bases). À utiliser quand l'utilisateur dit « mets des collines », « les mêmes collines que le hub », « du relief autour de… », « des montagnes au bord », « décor naturel », « verdure », « arbres autour », ou pour habiller les abords d'une zone de la nouvelle map. À combiner avec le skill map-building (copie de secours, journal, test à pied).
---

# terrain-hills

Collines validées par le porteur du projet (hub, version de place 165 ; bases, version 199). Ce skill dit **comment** les
refaire ailleurs ; `map-building` reste la procédure générale (sauvegarde, journal `docs/map-log.md`, test à pied).

## 1. Le style à reproduire
- **Smooth Terrain** (jamais des paliers en Parts : refusés le 22/12/2026, « les mêmes collines que le hub »).
- Couleurs du terrain de la place (déjà réglées, ne pas changer) : Grass `6fae4b`, Rock `857c70`, Ground `8a6a45` ;
  `Terrain.Decoration = true` (herbe animée).
- Matériaux par colonne : **Grass** en surface, **Ground** juste dessous (quelques studs), **Rock** dans les pentes raides
  (écart de hauteur entre voisins > 1.1 par stud) et au-dessus de ~+32 ; l'intérieur en Rock. Viser **~80 % d'herbe** en
  surface (relevé par rayons) : trop de roche = pentes trop raides.
- Relief : plat (0) contre ce qu'on borde (muret, route, bâtiment : **rien à moins de 4 studs**), puis grandes collines
  en `smoothstep` jusqu'aux « montagnes du bord » près du vide (+25 à +40), bruit `math.noise` à deux échelles
  (≈ 38 et 95 studs, amplitudes 9 et 8) multiplié par le profil pour garder le pied plat.
- Dessous : masse en **cône renversé** (fond à ~−40 côté intérieur, ~−12 au bord du vide), comme les îles en roche.
- Végétation : **clones** des modèles de `Workspace.Map.Hub.HillVegetation` (sortes `Tree`, `Pine`, `Bush`, `Flowers`,
  `Boulder`, nom = sorte + numéro), posés au point touché par un rayon vertical sur le terrain, rotation aléatoire,
  enfoncés de 0.6 (arbres) / 0.2 (le reste). Sur Grass : ~16 % arbres, ~44 % buissons, ~40 % fleurs ; sur Rock : rochers,
  sapins au-dessus de +26. Arbres espacés d'au moins 16 studs. Rien à moins de 6 à 8 studs du bord de la zone voisine.
  Ordre de grandeur : 34 arbres, 95 buissons, 75 fleurs, 24 rochers ≈ 600 pièces pour ~45 000 studs².

## 2. Pièges connus
- **Le terrain s'affiche ~2 studs au-dessus de l'occupation écrite** (`WriteVoxels`, résolution 4) : écrire hauteur − 2.
- **Juste après `WriteVoxels`, les rayons ne voient pas encore le terrain** : `task.wait(1)` avant de poser la végétation
  (sinon 0 objet posé).
- `ReadVoxels` → modifier → `WriteVoxels` sur la même région : ce qui existe ailleurs dans la région est gardé ; tout ce
  qui est mis à 0 dans la région est effacé. Vérifier d'abord le terrain déjà présent (compte des voxels occupés).
- Aligner la région sur la grille de 4 (`ExpandToGrid(4)`) et les bords des zones voisines sur des multiples de 4.
- Graine fixe (`Random.new(seed)`) : relancer donne le même résultat ; `replace = true` refait terrain + végétation.
- Studio refuse `HttpService` vers 127.0.0.1 : pour lancer un outil de `tools/studio/`, l'ajouter **temporairement**
  dans `default.project.json` sous `ServerStorage` (Rojo le synchronise), `require` un clone, puis retirer l'entrée et
  détruire le module de la place avant `save_place`.
- Enregistrer la place (`save_place`) **avant** un Play qui suit une grosse modification du terrain (Team Create).

## 3. Procédure
1. `map-building` §0 : version de place notée, `save_place` avant (état de retour).
2. Copier `tools/studio/build_base_hills.luau` en un nouvel outil pour la zone (ou l'étendre) : adapter seulement les
   bornes (bords intérieurs, bord du vide, bout côté hub), la fonction `column(x, z)` (hauteur, fond) et le dossier de
   la végétation. Garder les seuils de matériaux, les gabarits clonés et le `task.wait(1)`.
3. StyLua + Selene sur l'outil, puis lancement via le MCP (`execute_luau`, Edit) dans une `ChangeHistoryService`
   recording.
4. Contrôles : répartition des matériaux en surface (rayons sur une grille de 8 × 10 : viser ≥ 75 % Grass), coupe de
   hauteurs, aucun objet ni terrain sur un passage ou dans une zone voisine, `get_console_output` propre.
5. Test à pied (avatar max) le long du bord des collines ; puis `save_place`, journal `docs/map-log.md` (version, zone,
   nombre de voxels et d'objets) et `CLAUDE.md` si c'est un nouvel ensemble.
