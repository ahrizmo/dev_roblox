---
name: roblox-vfx
description: Procédure et recettes pour créer, régler ou corriger des effets visuels (VFX) dans Hook Hunters — ParticleEmitter, Beam, Trail, Attachment, PointLight / SpotLight, Highlight, Parts Neon animées, flipbooks — côté client, compatibles avec les effets réduits (QualityManager) et le mobile, aux couleurs des raretés et du style voxel / arcade. À utiliser dès que l'utilisateur parle d'effet, de VFX, de particules, d'éclat, d'explosion, d'aura, de lueur, de traînée, d'impact, d'étincelles, de fumée, de spores, de pétales, d'ondes, de « rendre ça plus juicy / plus vivant », d'effet de capture, de téléportation, de rareté, de gacha ou de pièces, ou veut reproduire en jeu les effets d'une planche Blender (collection _FX), même s'il ne dit pas « VFX ».
---

# roblox-vfx

Les effets de Hook Hunters sont **purement visuels et locaux** : le serveur décide (capture, rareté, tirage, téléportation),
le client montre. Ce skill dit **comment** faire un effet dans ce projet ; `CLAUDE.md` prime en cas de conflit, puis ce
skill, puis `roblox-dev:roblox-ui` (pièges généraux d'interface) et `roblox-building` (éclairage, post-effets du décor).

## 0. Avant de coder

1. Lire le code d'effets existant qui ressemble le plus à la demande, pour réutiliser son style et ses helpers :
   - `src/client/Effects/GrappleVisual.luau` : projectile, corde (`Beam`), traînée des styles rares (`Trail`), éclat
     d'impact (`createBurst`, émetteur `Enabled = false` + `Emit`), surbrillance (`Highlight`), dossier `GrappleEffects`.
   - `src/client/Controllers/MonsterVisualsController.luau` : `emitBurst` (éclat à la couleur de rareté), lumières des
     monstres, animations `Motor6D.Transform`, distance d'animation.
   - `src/client/Controllers/HubDecorController.luau` : décor animé par tags (cercle d'invocation, confettis, feux
     d'artifice, étincelles, `Beam` / `Trail` de vitrine).
   - `src/client/Effects/QualityManager.luau` : effets réduits (voir § 2).
2. Proposer un plan court (où l'effet apparaît, déclencheur, objets Roblox utilisés, coût sur mobile) avec des
   suggestions (`CLAUDE.md` § 15). Pour un effet tiré d'une planche Blender, regarder le rendu dans
   `assets/monsters/<monstre>/` : la collection `<Nom>_FX` n'est **jamais exportée**, l'effet est à refaire en Roblox.
3. Avant d'utiliser une propriété dont tu n'es pas sûr, la vérifier dans la doc à jour (MCP `http_get`, page de
   référence avec `query`) : `https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter.md`, `Beam.md`,
   `Trail.md`, `Highlight.md` ; guides `https://create.roblox.com/docs/en-us/effects/particle-emitters.md` (et `beams`,
   `trails`, `highlighting`, `light-sources`).

## 1. Règles d'architecture

- **Client uniquement.** Un effet se crée dans `src/client` (module de `Effects/` ou fonction d'un contrôleur). Une
  instance créée par un LocalScript reste locale : aucun coût réseau, aucun effet sur les autres joueurs.
- **Déclencheur fiable venant du serveur**, jamais une décision du client :
  - un **attribut** écrit par le serveur (`IsHooked`, `EquippedStyle`, `InLobby`…) que le client écoute
    (`GetAttributeChangedSignal`) ;
  - ou un remote déjà existant (`CaptureSnapshot`, `GachaResult`, `ProgressEvent`, `PurchaseGranted`…). Un nouveau
    remote passe par le skill `new-service-or-remote` (déclaration dans `Remotes.luau`). Pour un effet fréquent et
    sans importance : `UnreliableRemoteEvent`.
  - Prédiction locale autorisée pour le joueur qui agit (ex. tir du grappin), comme `GrappleController` le fait déjà.
- **Effets des autres joueurs** : même effet, déclenché par l'annonce du serveur ; les limiter par la distance à la
  caméra (pas d'effet au-delà de ~`QualityManager.getAnimationDistance()`).
- **Un dossier par famille** dans `Workspace` (ex. `GrappleEffects`), recréé s'il a disparu, pour ne pas polluer la map.
- **Nettoyage** : toute instance temporaire est détruite (`Debris:AddItem(obj, durée)` ou `Destroy` à la fin) ; toute
  connexion (`RenderStepped`, `Heartbeat`, signal d'attribut) est coupée quand l'effet ou le modèle disparaît.
- **Réutilisation** : pour un effet répété souvent (impact, éclat de pièce), garder un émetteur sur un `Attachment`
  qu'on déplace et qu'on fait `Emit(n)`, plutôt que `Instance.new` + `Destroy` à chaque fois.
- **Valeurs en config** : nombres réglables (taille, durée, nombre de particules) en constantes `UPPER_SNAKE_CASE` en
  tête du module, ou dans le module de config concerné s'il existe (`GrappleConfig`, `MonsterConfig`…).
- Toujours `--!strict`, `task.*`, `game:GetService` (voir `CLAUDE.md` § 7).

## 2. Effets réduits et mobile (le point le plus souvent oublié)

`QualityManager` coupe, en effets réduits, les `ParticleEmitter`, `Fire`, `Smoke`, `Sparkles`, `Light` et `Trail` en
mettant `Enabled = false` (aussi pour ceux ajoutés ensuite, un `task.defer` plus tard). Les `Beam` restent visibles.
Conséquences :

- **`Emit(n)` ignore `Enabled`** : un éclat ponctuel s'affiche même en effets réduits. Toujours passer par
  `emitter:Emit(QualityManager.burstCount(n))` (tiers des particules en effets réduits) pour un retour de jeu, ou ne
  rien émettre (`if QualityManager.isLow() then return end`) pour un effet décoratif, comme `HubDecorController`.
- Un émetteur continu doit être créé avec son `Enabled` final **avant** d'être parenté, sinon le `task.defer` du
  QualityManager peut lire une valeur intermédiaire.
- Ne jamais rallumer soi-même un effet que le QualityManager a coupé ; vérifier `QualityManager.isLow()` avant
  d'allumer un effet continu.
- Ce qui ne doit pas disparaître en effets réduits (lisibilité du jeu : corde, cible, QTE) passe par `Beam`, `Highlight`
  ou Parts Neon, pas par des particules.

Budgets (doc Roblox, 12/2026) :
- un émetteur : 400 particules / s au plus (100 / s sur mobile) ; durée de vie plafonnée à 20 s ;
- 255 `Highlight` affichés au plus en même temps (les suivants sont ignorés sans erreur) ;
- le coût GPU vient surtout de la **surface à l'écran** (grosses particules, superpositions transparentes) : préférer
  peu de particules plus nettes que beaucoup de grosses ;
- flipbooks et textures uniques coûtent de la mémoire et sont désactivés automatiquement sur les téléphones en manque
  de mémoire : réutiliser les mêmes textures ; un effet doit rester lisible sans son flipbook.
- `PointLight` : peu nombreuses, `Range` courte (≤ 12), `Shadows = false`.

## 3. Style « voxel / arcade »

- **Couleurs** : rareté → `RarityConfig.get(def.rarity).color` ; interface → `UI/Theme` ; style de corde →
  `stats.ropeColor` / `stats.projectileColor`. Ne pas inventer de palette.
- Effets **francs et courts** : couleurs saturées, `LightEmission = 1` (mélange additif = lueur), fondu en
  `Transparency` au début et à la fin (évite l'apparition / disparition sèche), taille qui décroît vers 0.
- Pour coller au voxel : texture carrée (pixel) ou petites Parts `Neon` en cubes animés (`TweenService`) plutôt que
  des fumées réalistes. La texture d'étincelle par défaut convient pour les éclats.
- Intensité selon la rareté : plus la rareté est haute, plus l'effet dure et a de particules (le Secret peut avoir un
  effet unique), sans jamais gêner la lisibilité du mini-jeu de capture.
- Pas d'éclairs plein écran ni de flashs rapides répétés (confort et accessibilité).

## 4. Recettes

Chaque recette = point de départ à ajuster ; tester puis reporter les valeurs.

| Effet | Objets | Réglages clés |
|---|---|---|
| Éclat / impact | `ParticleEmitter` sur `Attachment`, `Rate = 0`, `Emit(20–30)` | `Speed 6–16`, `SpreadAngle (180,180)`, `Lifetime 0.3–0.8`, `Size` → 0, `Drag 4` |
| Aura de rareté (monstre) | émetteur sur la part `Root` (forme du part), `Shape = Box`, `ShapeStyle = Surface` | `Rate 4–12`, `Speed 0.5–1.5`, `Acceleration (0,2,0)`, `LockedToPart = false` |
| Spores / pétales qui flottent | émetteur sur Part invisible | `Rate 3–6`, `Acceleration (0,-0.5,0)`, `RotSpeed (-90,90)`, `Rotation (0,360)`, `Drag 1` |
| Onde au sol | Part cylindre `Neon` couchée, `Transparency` → 1 + taille ×4 par `TweenService` | durée 0.4–0.7 s, `CanCollide/CanQuery/CanTouch = false`, `CastShadow = false` |
| Téléportation (Blink) | éclat au départ + éclat à l'arrivée + `PointLight` brève | lumière tweenée de `Brightness 3` à 0 en 0.3 s |
| Traînée | `Trail` entre deux `Attachment` | `Lifetime 0.2–0.4`, `FaceCamera = true`, `Transparency` 0.1 → 1, `MinLength 0.1` |
| Rayon / lien | `Beam` (`Segments = 1` si droit) | `FaceCamera = true`, `LightEmission`, `CurveSize0/1` pour une courbe |
| Révélation gacha | éclat + rayons (`Beam` tournants) + `UIGradient` animé dans l'interface | durée selon la rareté ; synchroniser avec l'écran de résultat |
| Pluie de pièces | émetteur avec texture de pièce, `Acceleration (0,-30,0)`, `Rotation`/`RotSpeed` | 10–20 particules, `Emit` unique |
| Surbrillance | `Highlight` | `DepthMode = Occluded` sauf besoin de voir à travers les murs, ≤ quelques-uns à la fois |

Modèle d'éclat réutilisable (reprend `emitBurst` / `createBurst`) :

```luau
local function makeBurstEmitter(parent: Attachment, color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false -- n'émet que par Emit()
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

local function burst(emitter: ParticleEmitter, count: number)
	emitter:Emit(QualityManager.burstCount(count))
end
```

Part d'ancrage d'un effet : `Anchored = true`, `CanCollide = false`, `CanQuery = false` (sinon elle bloque la visée
du grappin et la ligne de vue), `CanTouch = false`, `CastShadow = false`, `Transparency = 1`.

## 5. Textures et assets

- Assets autorisés seulement (`CLAUDE.md`, « Assets ») : créés par nous et publiés par le compte du porteur, ou
  gratuits dans le Creator Store.
- Texture personnalisée : générer un PNG à fond transparent par script (`tools/`, Python bibliothèque standard, comme
  `generate_sounds.py`) dans `assets/vfx/`, puis **le porteur l'importe** (Asset Manager) et colle l'id dans la config.
  Id vide = texture par défaut, l'effet doit marcher quand même.
- **Pas d'images 2D collées dans le monde** (essai pixelfx refusé par le porteur) : s'inspirer du minutage de pixelfx et le
  refaire en blocs avec les aides d'`Effects/AttackFx` (`flash`, `wave`, `debris`, `puffs`).
- Flipbook : grille 2×2, 4×4, 8×8 ou personnalisée, **marge transparente entre les images**, taille de l'image =
  multiple exact de la grille ; `FlipbookFramerate` ≤ 30.

## 6. Vérifier

1. `roblox-preflight` (StyLua, Selene, luau-lsp) sur les fichiers modifiés.
2. Dans Studio via le MCP (`studio-smoke-test` pour la procédure) : Play, déclencher l'effet (menu « 🧪 Test » :
   faire apparaître le monstre voulu, pièces, tirage), `screen_capture` pendant l'effet, `get_console_output` sans
   erreur. Refaire avec **Options > Effets : Réduits** pour vérifier le comportement mobile.
3. Vérifier qu'aucune instance ne s'accumule : compter les enfants du dossier d'effets avant / après quelques
   déclenchements (`execute_luau` côté client).
4. Ne jamais dire qu'un effet est validé sans test du porteur du projet dans Studio ; noter dans la réponse ce qui a
   été vu à l'écran et ce qui ne l'a pas été.
5. Mettre à jour `CLAUDE.md` si l'effet introduit une convention, un module ou un dossier d'assets nouveau.
