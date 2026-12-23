# Animation de capture : intégration dans Roblox Studio

**Branché au jeu depuis le 23/12/2026, pour les 20 monstres du jeu** (`CaptureSceneController`, voir le point 5). Le mini-jeu reste le
seul à décider d'une capture : la scène ne fait qu'afficher. Rojo ne synchronise pas ce dossier-ci.

## 1. Voir le résultat tout de suite

Ouvrir `CaptureDemo.rbxl`, puis **Play**. Les 8 duos s'enchaînent avec un Spore-Fox (environ 30 s de chargement).
Dans `ServerScriptService.CaptureDemo` : `MONSTER` change le monstre, `STANDARD_AVATAR = false` garde ton avatar.
La démo ne contient pas les effets manga (voir le point 6).

## 2. Les fichiers

| Fichier | Contenu |
|---|---|
| `CapturePlayerAnimations.rbxmx` | 8 animations R15 du **joueur** (`KeyframeSequence`), à publier |
| `CaptureMotion.rbxm` | module de lecture + 8 clips du **monstre**, du grappin, du câble, de la caméra et des dates d'effets |
| `src/client/Effects/CaptureMotion/` | le même module, en fichiers `.luau` : la seule source, utilisée par le jeu |
| `demo/` | exemple complet d'utilisation |
| `reference.json` | positions attendues, relevées dans Blender (contrôle) |

| Clip | Joueur | Monstre | Durée | Boucle |
|---|---|---|---|---|
| Launch | `Player_Launch` | `Monster_Hooked` | 1,73 s | non |
| Pull_1 / 2 / 3 | `Player_Pull_1/2/3` | `Monster_Resist_1/2/3` | 2 / 1,73 / 1,47 s | oui |
| Flee | `Player_OffBalance` | `Monster_Flee` | 2,8 s | non |
| Struggle | `Player_Hold` | `Monster_Struggle` | 2,4 s | oui |
| Power | `Player_PowerPull` | `Monster_Dragged` | 2,6 s | non |
| Exhausted | `Player_Finish` | `Monster_Exhausted` | 3 s | oui |

Le monstre n'a rien à publier : ses pièces sont rigides, le module écrit directement leurs `Motor6D`, comme le jeu le fait déjà.

## 3. Publier les 8 animations du joueur (à faire une fois)

1. Dans la place du jeu : clic droit sur `ServerStorage` > **Insert from File** > `CapturePlayerAnimations.rbxmx`.
2. Clic droit sur chaque `Player_*` > **Save to Roblox**, sur le compte propriétaire du jeu, puis noter son id.
3. Supprimer le dossier de `ServerStorage`.

Ces ids iront dans un fichier de configuration (`CaptureAnimationConfig`). Dans la démo, les animations passent par
`RegisterKeyframeSequence`, qui ne marche que dans Studio.

## 4. Points d'attache

| Point | Valeur |
|---|---|
| Grappin dans la main droite | `RIGHT_HAND_GRIP`, depuis `RightWristRigAttachment` (constant dans tous les clips) |
| Sortie du câble | `MOUTH` = (0, 0, −0,98) dans le repère de `Handle` |
| Accroche sur le monstre | `CaptureMotion.collar(rig, sample)` : base du cou, suit le torse, mise à l'échelle |
| Griffes en vol et anneau du câble | `CaptureMotion.hook(handle, collar, sample)` |
| Creux et vibration du câble | `CaptureMotion.cable(...)`, sans aucune physique |

## 5. Le branchement

Aucun changement côté serveur, aucun nouveau remote.

| Message existant | Clip joué (`Modules/CaptureSceneLogic`, testé) |
|---|---|
| `CaptureEvent` « Started » | Launch à partir de 0,7 s (le tir a déjà touché), puis tirage |
| `CaptureSnapshot`, phase Reel | selon la jauge : moins de 0,3 Pull_3 ; 0,3 à 0,6 Pull_2 ; 0,6 à 0,85 Pull_1 ; au-delà Exhausted |
| « QtePrompt » | Struggle |
| « QteResult » raté, « FinalFailed » | Flee |
| « QtePrompt » final | Power, puis Exhausted |
| « Ended » | tout est remis en place ; après une capture, l'attraction habituelle du monstre se joue d'abord |

- **Réglages** : `Config/CaptureSceneConfig` (monstres autorisés, ids des animations, seuils, caméra).
- **Affichage habituel gardé** si le monstre n'est pas prévu, l'avatar est R6, le joueur est en l'air, une animation manque ou
  la place manque (sol plat, volume libre, caméra dégagée ; 10 orientations essayées).
- **Publier les animations** : importer `CapturePlayerAnimations.rbxmx` dans Studio, enregistrer chaque `Player_*` sur Roblox
  (compte propriétaire du jeu, priorité Action), coller les 8 ids dans `CaptureSceneConfig.ANIMATIONS`, puis supprimer
  `src/shared/CapturePlayerAnimations.rbxmx` (copie temporaire, lue dans Studio seulement).
- **Ajouter un monstre** : une ligne dans `CaptureSceneConfig.MONSTERS` s'il a quatre pattes, ou deux ailes et des pattes d'un seul bloc (sinon : clips à lui, point 6), puis une vraie capture dans Studio.
  `CaptureMotion.settle` relève la tête et le corps d'un monstre court sur pattes ; la caméra recule au-delà de 9 studs de haut.

## 6. Ce qui n'est pas dans les fichiers

- **Effets manga** : Roblox ne peut pas importer les dessins de Blender. Leurs dates, points d'ancrage et forces sont exportés
  (`clip.fx`) ; leur dessin est refait en Luau dans `src/client/Effects/CaptureFx.luau`.
- **Monstres Secret** : `Clips/PrimordialWyrm` et `Clips/PyramidWyrm` (mêmes animations du joueur, monstre à taille réelle,
  caméra propre à chaque clip). Source : `tools/blender/capture/secret.py`, contrôles et planches : `build_secret.py`.
- **Autres formes de monstres** (Falotin, SandPuff, Grimopaille, DuneScarab, SunScarab, SandstormScorpion, MirageCobra,
  SarcophagusCobra, DuneSphinx) : clips à chacun dans `Clips/<Id>`, caméra commune, mêmes animations du joueur. Source :
  `tools/blender/capture/creature_poses.py`, contrôles et planches : `build_creature.py`. Pour une forme encore inconnue,
  `CaptureMotion.rig` renvoie `nil` : l'affichage habituel est gardé.
- **Avatars très petits ou aux bras courts** : l'animation se joue, mais la main gauche n'atteint pas le grappin.
- **Avatars R6** : non pris en charge (garder l'affichage actuel).

## 7. Refaire l'export

Après une retouche de `tools/blender/capture/clips.py` ou `flyer.py` (quelques secondes, aucun rendu) :

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background assets\capture_anim\capture_prototype.blend --python tools\blender\capture\export_roblox.py
stylua src
rojo build assets\capture_anim\roblox\package.project.json -o assets\capture_anim\roblox\CaptureMotion.rbxm
rojo build assets\capture_anim\roblox\demo.project.json -o assets\capture_anim\roblox\CaptureDemo.rbxl
```

Après une retouche de `clips.py`, les animations du joueur déjà publiées sont à republier ; `flyer.py` ne les change pas.
