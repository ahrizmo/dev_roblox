# CLAUDE.md — dev_roblox

Document de référence pour toutes les sessions de développement de ce jeu Roblox.
**À tenir à jour** dès que l'architecture, les outils ou les conventions changent.

Langue de travail : **français** (code et identifiants en anglais, commentaires en français).

---

## 1. Présentation du jeu — **Hook Hunters**

> Nom choisi le 19/12/2026 (« Monster Grab », le nom initial, était déjà pris sur Roblox).
> Le nom affiché vient de `Constants.GAME_NAME`. Vérifier sa disponibilité sur Roblox avant publication.

Jeu de collection : le joueur **capture des monstres à distance avec un grappin magique**, puis
réussit un **mini-jeu de capture façon pêche** (jauge à remplir en cliquant pendant que le monstre résiste).

Boucle principale : explorer une zone → viser et accrocher un monstre → mini-jeu → récompense en
monnaie + entrée au bestiaire → améliorer / obtenir de meilleurs grappins (gacha gratuit) → débloquer
des zones plus difficiles avec des monstres plus rares.

- **Raretés des monstres** : Commun, Peu commun, Rare, Épique, Légendaire, Mythique, Secret.
- **Raretés des grappins** : Commun, Peu commun, Rare, Épique, Légendaire, Mythique, Divin.
- **Stats de grappin** : portée, vitesse du projectile, puissance d'attraction, efficacité au mini-jeu
  (puissance des clics, vitesse de remplissage), résistance de la corde, temps de recharge.
- **Zones** (exemples) : Forêt enchantée, Désert mystérieux, Montagnes glacées, Volcan, Monde céleste, Dimension mystérieuse.
- **Économie** : monnaie gagnée par les captures ; gacha gratuit de grappins (doublons → fragments, pity transparent) ;
  gacha Premium en Robux distinct, surtout cosmétique, **sans avantage décisif** sur les joueurs gratuits.
- **Plateformes** : PC, mobile, tablette (commandes adaptées à chacun). Avatars R6 et R15.
- **Multijoueur** : serveurs publics classiques (taille à fixer).
- Monstres, noms, modèles, sons : **originaux uniquement**, aucun élément d'une autre franchise.

### Exigences non négociables
- **Serveur autoritaire** sur captures, récompenses, monnaie, gacha, stats, zones, achats, sauvegarde.
- **Conformité Roblox** des objets aléatoires payants : probabilités exactes par objet affichées avant achat,
  `PolicyService:GetPolicyInfoForPlayerAsync` (`ArePaidRandomItemsRestricted`, `IsPaidItemTradingAllowed`),
  alternative non aléatoire pour les joueurs restreints, achats via `ProcessReceipt` idempotent (jamais
  `PromptProductPurchaseFinished` comme preuve). **Revérifier la documentation officielle à jour avant l'étape 8.**
- Pas de fausse urgence, de faux comptes à rebours, ni d'incitation agressive à l'achat.
- Toutes les valeurs (prix, probabilités, stats, récompenses) dans des modules de config.

### Feuille de route (une étape n'est commencée qu'après validation de la précédente)
| # | Étape | État |
|---|---|---|
| 1 | Fondations : architecture, remotes, sprint + endurance | **Validée** (testée dans Studio par le porteur du projet) |
| 2 | Grappin : projectile, corde, détection, effets | **Validée** (testée dans Studio) |
| 3 | Mini-jeu de capture | **Validée** (testée dans Studio) |
| 4 | Monstres : raretés, spawn configurable, comportements | **Validée** (testée dans Studio, 19/12/2026) |
| 5 | Monnaie et récompenses **+ base de la sauvegarde** (DataService minimal : chargement, sauvegarde régulière / à la déconnexion / `BindToClose`) | **Validée** (testée dans Studio, 19/12/2026) |
| 6 | Progression : améliorations, inventaire, bestiaire, zones | **Validée** (testée dans Studio, 19/12/2026) |
| 7 | Gacha gratuit : tirages, doublons, fragments, pity **+ tests automatiques des probabilités dans la CI** | **Validée** (testée dans Studio, 19/12/2026 ; tests Lune OK) |
| 8 | Gacha Premium : Developer Products, ProcessReceipt, probabilités, PolicyService **+ tests des probabilités affichées = réelles** | **Validée** (testée dans Studio, 19/12/2026 ; ids de produits à créer avant publication) |
| 9 | Sauvegarde complète (verrou de session, migration, reçus) et sécurité | **Validée** (testée dans Studio, 19/12/2026 ; tests Lune OK) |
| 10 | Interface, finitions, sons, optimisation mobile | **En cours** : options, effets réduits, interface mobile, écran de chargement, menu Test, contournement des obstacles, traînées validés (19/12/2026) ; sons à importer |
| 11 | Tests et publication | À faire |

> **19/12/2026 : à la demande explicite du porteur du projet (« continue les autres étapes »), les étapes 5 à 7 ont été
> codées à la suite sans attendre la validation de l'étape 4.** Elles restent toutes à tester dans Studio, dans l'ordre.

### Fonctionnalités validées
Une fonctionnalité passe ici une fois testée dans Studio et validée par le porteur du projet.

- **Sprint + endurance** (étape 1) — validé. Choix confirmés :
  - Shift Lock désactivé (Shift = sprint).
  - Vitesse décidée par le serveur (léger délai réseau au démarrage de la course, accepté).
  - Animation de course et sons spécifiques reportés à l'étape 10 (animation par défaut de Roblox en attendant).
- **Grappin** (étape 2) — validé : tir, corde, accroche, raté, portée, ligne de vue, multijoueur.
- **Mini-jeu de capture** (étape 3) — validé : clics, QTE de résistance (pause), QTE final immédiat à jauge pleine,
  combo, série, tutoriel, panneau de réglage Studio, sons générés (ids à renseigner après import).
- **Étapes 4 à 9, lobby et première partie de l'étape 10** — validés le 19/12/2026 par le porteur du projet
  (« tous les tests sont bons ») après un smoke test automatique via le MCP Studio : monstres et IA, pièces et
  récompenses, grappins / améliorations / bestiaire / zones, gacha gratuit, boutique Premium, sauvegarde et sécurité,
  camp des chasseurs, options, effets réduits, interface mobile, écran de chargement, menu Test, obstacles, traînées.

Nom de l'expérience / place Roblox actuelle : **Hook Hunters** (placeId 124772770831059) (le jeu s'appelle Hook Hunters dans le code et la doc).

### Choix de conception de l'étape 2 (grappin)
- Le grappin est un **Tool** Roblox classique (barre d'inventaire), donné par `GrappleService` à chaque apparition.
- Visée : **clic sur la cible** (PC), **toucher la cible** (mobile / tablette), R2 = centre de l'écran (manette).
- Trajectoire **en ligne droite**.
- Le client affiche le tir immédiatement (prédiction) ; le serveur valide et annonce accroche / raté à tous.
- Cibles : tout `Model` tagué `Grabbable` avec un `PrimaryPart` (mannequins de `TestTargetService` en attendant l'étape 4).
- Une cible ne peut être accrochée que par **un seul joueur à la fois**.
- Retour visuel (PC) : cible survolée entourée en vert si à portée, en rouge + « Hors de portée » sinon.
  Barre de recharge près du curseur (au-dessus de la barre d'endurance en tactile). Code : `UI/GrappleHud`.

### Choix de conception de l'étape 3 (mini-jeu de capture)
- Accroche -> `CaptureService.begin()`. Le joueur est **immobilisé** (`IsCapturing`, vitesse 0 via SprintService)
  et la cible **s'immobilise** (attribut `IsHooked` écrit par le serveur).
- **Simulation 100 % serveur** : le client n'envoie que ses intentions (`CaptureInput` : `"Click"` ou
  `"Qte", promptId, keyIndex`) ; le serveur calcule la jauge, tire les touches, vérifie les délais et décide
  capture / fuite. État envoyé au joueur 15×/s (`CaptureSnapshot`, non fiable).
- Phase **Reel** : chaque clic remplit la jauge (`CLICK_GAIN × clickPower`), le monstre la vide en continu.
  Clics comptés plafonnés à 10/s (anti auto-clicker).
- Phase **QTE** (résistance, toutes les `reelDuration` s) : **la jauge et le chrono sont en pause**. Une série de
  touches apparaît une par une (bulle + cercle qui se referme) : Q/E/R/F au clavier, X/Y/B/R1 à la manette,
  toucher la bulle en tactile. Bonne touche à temps = petit bonus ; trop lent ou mauvaise touche = pénalité.
  Le serveur accorde `QTE_LATENCY_GRACE` (0,25 s) de plus pour la latence. Grappin : fenêtre × `fillSpeed`,
  pénalité ÷ `pullPower`. Nombre de touches différentes selon la rareté (`keyCount` : 2 pour Commun, 4 pour Légendaire+).
  **Combo** : QTE sans aucune erreur = bonus `PERFECT_BONUS` + « PARFAIT ! ». Touche ratée = vibration manette.
- **QTE final** : à l'instant où la jauge est pleine (clic, touche réussie ou combo), un dernier QTE (`finalPrompts`
  touches) démarre **immédiatement**, première touche sans pause, quitte à interrompre un QTE de résistance. Au plus `finalAllowedMisses` erreurs = capturé ; sinon la jauge retombe à `FINAL_FAIL_GAUGE` (0,75).
  La capture n'est **jamais** validée sans ce QTE final.
- Fuite : jauge vide ou temps écoulé (le chrono ne tourne qu'en phase Reel). Difficulté par rareté : `CaptureConfig.DIFFICULTIES`
  (adoucie le 19/12/2026 à la demande du porteur du projet).
- **Série** : captures réussies d'affilée comptées par le serveur (remise à zéro sur une fuite, pas sur une annulation),
  affichées dans le panneau et le bandeau. Le bonus de monnaie viendra à l'étape 5.
- **Tutoriel** : bulles d'aide à la première capture et au premier QTE de chaque session (à mémoriser dans la
  sauvegarde à l'étape 5).
- **Réglage en direct (Studio uniquement)** : bouton « ⚙ Réglages » en haut à gauche ; `DebugTuningService` ignore
  tout hors de Studio (`RunService:IsStudio()`). Rien n'est sauvegardé : reporter les valeurs dans `CaptureConfig`.
- **Sons** : `tools/generate_sounds.py` (Python, bibliothèque standard) génère `assets/sounds/*.wav` ;
  le porteur du projet les importe (Asset Manager) et colle les ids dans `SoundConfig`. Id vide = muet.
  Musique d'ambiance : `SoundConfig.MUSIC.id`, à choisir dans le Creator Store (vide = pas de musique).
- **Après une capture réussie seulement**, le monstre est attiré : une copie locale rétrécit et file le long de la
  corde jusqu'au grappin (`Reeled`), puis la cible disparaît. Les mannequins réapparaissent après 4 s.
- Commandes (phase Reel) : clic gauche (PC), bouton **TIRER** (mobile / tablette), R2 (manette). Pas d'Espace (saut).
- `CaptureService.Captured` (Signal serveur : joueur, cible, série) : point d'accroche pour la réapparition (étape 4) et les récompenses (étape 5).

### Choix de conception de l'étape 4 (monstres)
- **6 monstres originaux** dans la Forêt enchantée (un par rareté, Commun à Mythique ; le Secret viendra plus tard) :
  Mousselin, Glandouille, Lucioline, Champignard, Cerfeuillu, Sylvaure. Tout est dans `MonsterConfig`.
- **Modèles** (`World/MonsterBuilder`) : un `Root` invisible (hitbox plus grande que le corps pour faciliter la visée,
  `PrimaryPart`, ancré, déplacé par le serveur) + des parts reliées par des `Motor6D` (attribut `Role`).
  - **Modèles Blender (prioritaires)** : générés par `tools/blender/generate_monsters.py` (lisses et détaillés ; environ 2 000 triangles max par morceau ; un objet par
    morceau, marqueurs `MarkerOrigin/Front/Up` pour retrouver repère et échelle après import). Le script écrit aussi
    `World/MonsterModelStyle.luau` (couleur, matériau, rôle d'animation par morceau : ne pas éditer à la main).
  - **Repli** : tant que `ServerStorage.MonsterModels.<Id>` n'existe pas, le modèle en Parts de `MonsterConfig` est utilisé.
- **Animations procédurales côté client** (`MonsterVisualsController`) : le client écrit `Motor6D.Transform` en local
  (rebond, flottement, ailes, pattes, éclats en orbite, lumière qui pulse). Rien au-delà de 160 studs (mobile).
- **Comportement selon la rareté** : Commun / Peu commun = promenade (`Wander`) ; Rare / Épique = fuient le joueur
  proche (`Flee`) ; Légendaire / Mythique = se téléportent plus loin (`Blink`, avec recharge). Accroché = immobile ;
  échappé du mini-jeu = panique (fuite rapide 3 s).
- **Apparition pondérée** (`Modules/WeightedRandom`, réutilisé pour les gachas) : poids par monstre, 8 monstres max,
  un nouveau toutes les 2,5 s, jamais à moins de 18 studs d'un joueur. Probabilités exactes affichées dans l'Output
  au démarrage (`MonsterService.getZoneOdds` pour le bestiaire).
- **Zone** (`ZoneConfig`) : sol + décor généré (`World/ZoneBuilder`, graine fixe) : arbres (bloquent la ligne de vue),
  champignons lumineux, rochers. Provisoire, une vraie map Studio pourra le remplacer.
- Les mannequins de test sont désactivés (`TestTargetService` : `ENABLED = false`).
- Mouvement : le serveur fait `PivotTo` chaque frame pour les monstres qui bougent (simple, OK pour ~8 monstres par
  zone). Si la charge réseau devient un problème : envoyer des cibles de déplacement et interpoler côté client.

### Choix de conception de l'étape 5 (monnaie, récompenses, sauvegarde)
- **Monnaie** : « Pièces » (`EconomyConfig`). Gain par capture selon la rareté (10 à 3 000) + **bonus de série** (+5 % par
  capture d'affilée, plafonné à +50 %). `CurrencyService.add / spend` : appelés uniquement par des services serveur
  (aucun remote client), montants entiers bornés. Solde répliqué : attribut `Coins` + `leaderstats` (liste des joueurs).
- `RewardService` : écoute `CaptureService.Captured` -> pièces, captures totales, meilleure série, tutoriel terminé.
- **Sauvegarde** (`DataService`, DataStore `PlayerData_v1`, clé `u_<UserId>`) : chargement en 3 essais, champs manquants
  complétés (`reconcile`), sauvegarde toutes les 120 s si modifié, à la déconnexion et à l'arrêt (`BindToClose`, 25 s max).
  Échec de chargement en jeu publié -> expulsion avec message (jamais d'écrasement par un profil vide). Studio sans accès
  aux API -> données temporaires non sauvegardées (activer *Game Settings > Security > Studio Access to API Services*).
  Le profil contient déjà les champs des étapes 6 et 7 (`Types.PlayerData`) pour éviter une migration.
- Tutoriel de capture : affiché tant que `tutorialDone` est faux (sauvegardé, attribut `TutorialDone`).
- Interface : compteur de pièces en haut à droite (`UI/CoinsHud`), gain qui s'envole après une capture.

### Choix de conception de l'étape 6 (progression)
- **7 grappins originaux** (`GrappleConfig`, un par rareté de grappin : Grappin d'apprenti, Crochet de liane, Harpon d'ambre,
  Grappin de givre, Croc de braise, Ancre astrale, Fil du destin). Seul celui de départ est donné ; les autres viennent
  du gacha (étape 7).
- **Améliorations** : niveaux 1 à 10, payés en pièces (coût par rareté × 1,6 par niveau), bonus par niveau (portée,
  vitesse, recharge, puissance, fenêtre QTE). `GrappleConfig.getStats(id, niveau)` est la seule formule (serveur et client).
- `InventoryService` : équiper / améliorer sur demande (`RequestEquipGrapple`, `RequestUpgradeGrapple`, débit limité),
  vérifie possession et solde. Grappin équipé répliqué en attributs `EquippedGrapple` / `GrappleLevel`, lus par
  `GrappleService` (attributs écrits par le serveur = fiables). `addGrapple` (doublon -> fragments) pour le gacha.
- `BestiaryService` : découverte + compteur par monstre ; **récompense de collection** (tous les monstres d'une zone)
  une seule fois par zone. Le bestiaire affiche les chances d'apparition exactes (même fonction que le serveur).
- **Zones** : `DesertMystery` (4 monstres originaux en Parts : Sablotin, Cactouille, Scarabelle, Mirajou ; modèles Blender
  à faire), déblocage définitif pour 500 pièces + 15 captures via un panneau (ProximityPrompt, traité côté serveur).
  Zone verrouillée : barrière ForceField (`CanQuery = false`), rendue traversable localement une fois débloquée ;
  le serveur renvoie dehors toute personne entrée sans droit et refuse d'accrocher un monstre d'une zone verrouillée.
- Interface : colonne de menus à gauche, centrée en hauteur (`MenuController`), fenêtres construites en code (`UI/Window`,
  `UI/GrapplesPanel`, `UI/BestiaryPanel`), notifications (`Window.toast`). Remotes : `ProgressUpdated` (état complet
  par section), `ProgressEvent` (notifications).

### Choix de conception de l'étape 7 (gacha gratuit)
- **Payé uniquement en pièces gagnées en jeu** (300 le tirage, 2 700 les 10) + **1 tirage gratuit par jour** (vrai délai
  de 24 h, aucun faux compte à rebours). Aucun Robux : le gacha Premium sera séparé (étape 8).
- Bannière `Standard` (`GachaConfig`) : 6 grappins, poids sur 1 000 (Peu commun 45 %, Rare 30 %, Épique 15 %,
  Légendaire 7 %, Mythique 2,5 %, Divin 0,5 %). Le grappin de départ n'est pas dans la bannière.
- **Pity transparent** : après 59 tirages sans Légendaire ou mieux, le 60e est garanti dans ces raretés (tirage pondéré
  parmi elles, probabilités affichées). Compteur par bannière sauvegardé (`gachaPity`) et affiché.
- **Doublon** -> fragments selon la rareté ; **échange de fragments** contre le grappin de son choix (sans hasard).
- `Modules/GachaLogic` (pur, sans API Roblox) : `poolFor`, `odds`, `draw`, `nextPity`. Le serveur tire avec `draw`
  (RNG serveur `Random.new()`), la fenêtre affiche `odds` : **même code = probabilités affichées exactes**.
- `GachaService` : paiement vérifié AVANT le tirage, débit limité, garde-fous au démarrage (objets et raretés cohérents
  avec `GrappleConfig`). Remotes : `RequestGachaPull`, `RequestFragmentExchange`, `GachaResult`.
- Interface : menu « ✨ Invocation » (`GachaController`, `UI/GachaPanel`) : probabilités exactes par objet, compteur de
  pity, boutons ×1 / ×10 / gratuit, échange de fragments, écran de résultats.
- **Tests automatiques** (`tests/run.luau`, Lune) : probabilités affichées = poids / somme, fréquences réelles sur
  200 000 tirages = probabilités affichées (5 écarts-types), garantie du pity au 60e tirage, probabilités pendant le pity,
  remise à zéro du compteur. Lancés par la CI (étape « Tests (Lune) ») et en local : `lune run tests/run`.

### Choix de conception de l'étape 8 (Premium)
- **Documentation Roblox revérifiée le 19/12/2026** (MarketplaceService, Developer Products, PolicyService, politique
  des objets aléatoires payants). Points retenus : `ProcessReceipt` défini une seule fois côté serveur, idempotent sur
  `PurchaseId` ; jamais `PromptProductPurchaseFinished` ; un objet payé avec une monnaie achetée en Robux est un objet
  aléatoire payant ; probabilités exactes de **tous** les résultats affichées avant l'achat (total 100 %, sinon mention
  d'arrondi) ; pity annoncé (nombre de tirages) ; joueur `ArePaidRandomItemsRestricted` = aucun accès au générateur,
  avec une alternative (ici : achat direct à prix fixe) ; un tirage doit toujours apporter un bénéfice non nul.
- **Étoiles** (monnaie Premium) : 3 Developer Products à quantité fixe (`PremiumConfig.PRODUCTS`, ids à 0 = désactivés
  tant que le porteur du projet ne les a pas créés ; prix en Robux réglé dans le Creator Dashboard, affiché via
  `GetProductInfoAsync`).
- **Cosmétique uniquement** : 6 styles de corde originaux (couleur de corde et de projectile, attribut `EquippedStyle`
  lu par `GrappleController`). Aucun effet sur les stats.
- `PurchaseService` : reçu accordé -> `PurchaseId` enregistré dans `processedReceipts` -> **sauvegarde immédiate**
  (`DataService.saveNow`) -> `PurchaseGranted`. Échec de sauvegarde : annulation en mémoire et `NotProcessedYet`.
  Studio sans accès aux API : accordé sans sauvegarde (achats de test). Un reçu représenté pendant sa propre
  sauvegarde répond `NotProcessedYet` (`Modules/ReceiptLedger`, testé) ; les dépenses d'Étoiles attendent la fin de
  l'enregistrement d'un achat (`PurchaseService.isPending`).
- `PremiumGachaService` : politique lue par joueur (`GetPolicyInfoForPlayerAsync`, 3 essais, pcall). Politique
  illisible ou champ absent = **restreint** par prudence. Bannière « Invocation étoilée » (100 Étoiles, 900 les 10,
  pity au 40e tirage), vérifiée côté serveur à chaque tirage ; doublon remboursé en Étoiles ; achat direct de chaque
  style ; `IsPaidItemTradingAllowed` lu et gardé (aucun échange entre joueurs dans le jeu).
- Interface : menu « ⭐ Boutique » (`ShopController`, `UI/ShopPanel`). Bannière masquée pour un joueur restreint.
- Tests Lune étendus : mêmes contrôles de probabilités et de pity pour la bannière Premium + règles des produits
  et des styles (ids uniques, achat direct, remboursement non nul).

### Choix de conception de l'étape 9 (sauvegarde complète, sécurité)
- **Format** : `{ schema = 2, data = PlayerData, session = { id, placeId, lockedAt } }` dans le même DataStore
  (`PlayerData_v1`, clé `u_<UserId>`). L'ancien format (PlayerData brut) est converti au chargement, sans perte.
- **Verrou de session** : le chargement prend le verrou dans la même `UpdateAsync` (identifiant unique par serveur,
  `HttpService:GenerateGUID`). Profil tenu par un autre serveur : 6 essais espacés de 5 s (le temps qu'il le libère),
  puis expulsion avec message. Verrou non renouvelé depuis 5 min (serveur planté, dernière sauvegarde ratée) : repris. Chaque écriture vérifie
  qu'on détient le verrou, sinon **rien n'est écrit** et le joueur est expulsé. Sauvegarde toutes les 120 s même sans
  changement (renouvelle le verrou) ; départ et `BindToClose` libèrent le verrou.
- **Migrations** : `DATA_VERSION` + table `MIGRATIONS` (v -> v + 1, ne jamais modifier une migration publiée). Donnée
  plus récente que le serveur (ancien serveur après une mise à jour) : jamais écrasée, joueur invité à changer de serveur.
  Champs manquants ou de type corrompu : complétés / réparés avec la valeur par défaut (`SaveLogic.reconcile`).
- **Quota DataStore** : attente courte de budget (`GetRequestBudgetForRequestType`) avant chaque `UpdateAsync`.
- **Reçus** : un serveur sans verrou valide ne peut pas sauvegarder, donc répond `NotProcessedYet` : le reçu est traité
  par le serveur qui détient le profil, une seule fois.
- Règles pures dans `Modules/SaveLogic` (format, verrou, migrations, complétion), **testées par la CI** (8 tests).
- **Sécurité** : `SecurityService` (garde-fou de déplacement : vitesse horizontale mesurée toutes les 0,5 s, au-delà de
  `max(WalkSpeed, sprint) × 1,6 + 10` deux fois d'affilée = retour à la dernière position valide ; les téléportations du
  serveur appellent `allowTeleport`). Panneau de déblocage : distance revérifiée côté serveur. Identifiants reçus des
  clients bornés à 32 caractères. Audit de tous les handlers : types, valeurs, droits, débit.

### Choix de conception de l'étape 10 (finitions, mobile) — première partie
- **Options** (menu « ⚙ Options », `SettingsController`, `UI/SettingsPanel`) : volume musique et effets (pas de 10 %),
  effets visuels Auto / Complets / Réduits, noms des monstres. Appliquées tout de suite côté client, validées et
  sauvegardées par `SettingsService` (champ `settings` du profil, `SettingsConfig` pur et testé).
- **Effets réduits** (`Effects/QualityManager`, local au client) : particules, feux et lumières coupés, monstres animés
  jusqu'à 80 studs au lieu de 160 ; les cordes restent visibles. « Auto » = réduits sur écran tactile sans clavier.
- **Interface mobile** : tout le menu (`Window`, barre, notifications) est mis à l'échelle selon la taille de l'écran
  (`UIScale`, entre 70 % et 100 %) ; colonne de menus à hauteur automatique, hors du bas de l'écran (barre d'objets, joystick).
- **Écran de chargement** (`UI/LoadingScreen`) jusqu'à l'attribut `DataLoaded` (20 s maximum).
- **Menu « 🧪 Test » (Studio uniquement)** : `DebugCheatsService` + `DebugController` : +1 000 pièces, +1 000 Étoiles,
  +10 captures, débloquer les zones, tirage gratuit disponible, **faire apparaître le monstre de son choix** (devant
  le joueur s'il est dans la zone du monstre, sinon au bord de cette zone ; `MonsterService.debugSpawn`). Ignoré hors de Studio. Attention : avec l'accès aux API,
  Studio utilise le vrai DataStore de l'expérience (les bonus sont sauvegardés).
- **Monstres et décor** : `MonsterService` relève les obstacles du décor (troncs, rochers, cactus, dunes) en cercles au sol ;
  les monstres les contournent (déviation de ±40° à ±120°), n'apparaissent pas et ne se téléportent pas dedans.
- **Styles Premium rares** (Or royal, Nébuleuse) : traînée lumineuse derrière le projectile (`trail`), purement visuelle.
- **Refonte visuelle « voxel / arcade »** (choix du porteur du projet le 19/12/2026, à tester) : `UI/Theme` centralise
  couleurs, polices (`Arcade` = pixel pour titres / nombres / bandeaux, `BuilderSans` grasse pour le texte et les boutons)
  et aides (`outline`, `bevel` = reflet + rebord en enfants, `paintBlock` = relief par dégradé pour les Frames à liste,
  `pressEffect`, `shadowFor`). Appliquée à `Window` (fenêtres, cartes à bandeau de rareté, boutons, notifications), barre
  de menus, pièces, endurance et jauge de capture graduées, QTE carrés, écran de chargement, noms des monstres.
  `bevel` est incompatible avec un `UIPadding` sur le même objet (les bandes seraient décalées). Le panneau Studio
  « ⚙ Réglages » garde l'ancien style. Toute nouvelle interface prend ses couleurs et polices dans `Theme`.
- Reste à faire (étape 10) : importer les sons et renseigner leurs ids (`SoundConfig`), musique, animations du joueur,
  retours visuels après tests dans Studio.

### Modèles 3D des grappins (19/12/2026, d'après la planche « grappins par zone » du porteur du projet) — à tester
- 3 modèles **arrondis low-poly** (style de la planche, différent du voxel des monstres) : Désert → `Amber`, Forêt → `Vine`,
  Industriel → `Ember`. Les 4 autres reprennent un de ces modèles recoloré (`World/GrappleModelVariants`, à la main,
  vérifié au démarrage) : `Starter` et `Frost` = désert (acier, glace), `Astral` = industriel (violet), `Destiny` = forêt (or).
- Source : `tools/blender/build_grapples.py` (re-exécutable ; rendus, `.blend`, FBX + `grapples.json` dans `assets/grapples/`) :
  `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python tools\blender\build_grapples.py -- assets\grapples render export save`
- Un objet par couleur (un matériau par MeshPart), griffes séparées avec origine sur la charnière. Uploadés par Open Cloud sur
  le compte du porteur (assets Model 135366892088772 / 114553390645097 / 98889755546134) ; ids de mesh dans
  `assets/grapples/mesh_ids.json`. `tools/blender/make_grapple_model_data.py` génère `World/GrappleModelData.luau`
  (ne pas éditer ; l'importeur de Studio tourne le FBX de 180° : (x, y, z) -> (-x, y, -z)).
- `World/GrappleModelBuilder` : `AssetService:CreateMeshPartAsync` (en cache, préchargé au démarrage, quelques secondes),
  pièces soudées à une poignée invisible, griffes en `Motor6D` (attribut `ClawSide`). `GrappleService` reconstruit l'outil
  quand `EquippedGrapple` change. Mesh indisponible -> outil par défaut (poignée + boule).
- Animation client (`Effects/GrappleToolAnimator`, tous les joueurs jusqu'à 120 studs) : respiration des griffes au repos,
  ouverture au tir, fermeture à l'accroche / au raté, pulsation des pièces Neon.
- Contour noir des rendus Blender non exporté vers Roblox.

### La Forêt enchantée devient une île flottante (19/12/2026, d'après une image du porteur du projet) — à tester
- `World/IslandBuilder` (style de décor `Island`, voxel, ~1 350 parts) : colonnes d'herbe / terre / pierre en cône renversé,
  arbre géant (tronc tordu, racines, porte, branches, feuillages turquoise et violets au dessous lumineux, lanternes
  suspendues), arches en ruine (dont une lumineuse), piliers, petits arbres, autels-lanternes, champignons lumineux,
  chemin de dalles, **pont de pierre** vers le camp, trois îlots et deux nappes de brume verte dans le vide.
- Zone recentrée en `(0, 0.2, -115)`, 130 × 120 (plus de vide autour). **Vide** : le sol de base est découpé en trois
  dalles dans `default.project.json` (`Baseplate`, `BaseplateWest`, `BaseplateEast`) ; `ZoneConfig.VOID` doit rester
  identique. `Workspace.FallenPartsDestroyHeight = -80` : tomber dans le vide fait réapparaître au camp.
- Les anciens arbres et champignons ronds de la forêt sont retirés de `ZoneBuilder` ; les 6 monstres restent (à refaire en voxel).

### Zone industrielle : la Fonderie abandonnée (`RustFoundry`, branche `feature/industrial-zone`) — **retirée pour l'instant** (19/12/2026, nouvelle map) : zone, portail, chemin et 7 monstres supprimés de la config, ainsi que les aides voxel de `MonsterConfig` devenues inutilisées (`vox`, `voxPair`, `voxelModel`… : à récupérer dans l'historique Git, commit 94945c0). Restent dans le repo : `VoxelModels/Lycanforge.luau`, le décor `Industrial` de `ZoneBuilder`, `wolf-golem/`. La section ci-dessous décrit l'état avant retrait.
- Validée sur proposition le 19/12/2026. Ouest de la forêt, centre `(-175, 0.2, -100)`, 130 × 120 ; déblocage
  2 000 pièces + 60 captures ; collection 6 000 pièces ; portail du camp à -60° (ouverture de palissade et chemin).
- Décor `Industrial` (`ZoneBuilder`, voxel) : machines, cheminées (fumée une sur deux), lampadaires, grilles lumineuses,
  caisses, voie ferrée ; `Machine` / `Chimney` / `Crate` sont des obstacles pour les monstres.
- **7 monstres voxel en Parts** (premiers du nouveau style) : Boulonnet (Commun), Rouillard (Peu commun), Vapoteur (Rare),
  Engrenox (Épique), Cheminor (Légendaire), Fulgurouage (Mythique), **Lycanforge (Secret, 0,5 %, compte pour la collection)**.
- **Lycanforge** = golem-loup de `wolf-golem/wolf_golem.blend` (165 blocs, ~6 studs), exporté par
  `tools/blender/export_voxel_model.py` vers `src/shared/Config/VoxelModels/Lycanforge.luau` (généré, ne pas éditer) ;
  converti par `voxelModel()` dans `MonsterConfig` (tête, pattes, bras animés). Régénérer (racine du repo) :
  `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup wolf-golem\wolf_golem.blend --python tools\blender\export_voxel_model.py -- src\shared\Config\VoxelModels\Lycanforge.luau Lycanforge WolfGolem 1.2`
  (le `.blend` lui-même se reconstruit avec `wolf-golem/build_wolf_golem.py`, qui fait aussi les rendus).
- **Articulations** : `PartDef.pivot` (attribut `Pivot` du Motor6D) = point autour duquel tourne la part pour son rôle ;
  indispensable en voxel (tous les blocs d'une patte tournent autour de la hanche). Sans pivot : centre de la part.
- Aperçu `Workspace.WolfGolem_Preview` (posé dans Studio pendant les essais, hors repo) : supprimé de la place le 19/12/2026.

### Falotin, premier monstre voxel de la forêt (19/12/2026, d'après une image « champignon-lanterne » du porteur du projet) — à tester
- **Falotin** (Commun, Forêt enchantée, poids 40, `Wander`, `Hop`) : champignon violet à taches cyan lumineuses, pied crème
  moussu, yeux carrés, lanterne pendue dans le dos. ~4 studs, 92 blocs.
- Source : `tools/blender/build_falotin.py` (re-exécutable ; `--anim` rend aussi l'animation Blender, `--norender` pour aller vite) ->
  `assets/monsters/falotin/` (`.blend`, rendus, planche d'animation). Export :
  `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup assets\monsters\falotin\falotin.blend --python tools\blender\export_voxel_model.py -- src\shared\Config\VoxelModels\Falotin.luau Falotin Falotin 1.8`
  puis `stylua src` (le fichier généré n'est pas formaté).
- `MonsterConfig.voxelModel(blocs, rootHeight, matériauLumineux, couleur)` (version simplifiée de l'ancienne aide de la Fonderie) :
  groupe Blender `Head` -> rôle `head` (pivot en bas), `Extras` -> `swing` (pivot en haut), `Eyes` -> `blink`, matériau lumineux -> `glow`.
  Matériaux `spot` / `eye` / `lamp` en Neon, `iron*` en Metal.
- Nouveaux rôles d'animation (`MonsterVisualsController`) : `swing` (balancement autour du pivot, plus ample en marchant) et
  `blink` (les yeux rentrent 0,15 s toutes les 4 s : un Motor6D ne peut pas écraser une part).
- L'animation Blender (saut écrasé, rebond du chapeau, lanterne, clignement) sert d'aperçu ; en jeu, c'est l'animation en code.
- Vérifié dans Studio (19/12/2026, via le MCP, en Play) : modèle construit (93 pièces), posé au sol, lanterne et yeux animés côté
  client, aucune erreur. Capture d'écran impossible (vue noire) : **rendu visuel à valider par le porteur du projet**.
  Nouvelle map : aucun monstre ne s'y promène encore (`MapMode`), il n'apparaît que dans l'ancienne forêt.

### Lobby de spawn : le camp des chasseurs (hors feuille de route, demandé le 19/12/2026)
- Choix du porteur du projet : style **camp de chasseurs** ; portails vers les zones, autel d'invocation, tableau des
  meilleurs, zone sûre ; branche `feature/spawn-lobby` (partie de `feature/step7-gacha`).
- Place ronde (`LobbyConfig` : centre `(0, 0.2, 48)`, rayon 34) au sud de la forêt, construite en Parts par
  `World/LobbyBuilder` : palissade avec deux ouvertures (chemins vers la forêt et le désert), tentes, lanternes, feu de
  camp, caisses, **statue du grappin** au centre, `SpawnLocation` « CampSpawn » (seul point d'apparition : tout autre
  SpawnLocation de la place est désactivé au démarrage, sans être supprimé).
- **Portails** (`ProximityPrompt`, traités côté serveur par `LobbyService`, aucun remote) : un par zone. Zone verrouillée :
  le portail propose « Débloquer » (mêmes conditions que le panneau, via `ZoneService.tryUnlock`), puis fait voyager.
  Arrivée juste à l'intérieur du bord de la zone le plus proche du camp ; un portail **« Retour au camp »** y est posé.
  Le panneau de déblocage du désert est maintenant placé du côté du camp.
- **Zone sûre** : les monstres restent dans leur zone ; dans le camp, attribut `InLobby` (serveur), grappin rangé
  (`UnequipTools`) et tirs refusés par `GrappleService`. Notification côté client à l'entrée.
- **Autel d'invocation** : ouvre la fenêtre Invocation (client) ; le tirage reste décidé par `GachaService`.
- **Tableau des meilleurs du serveur** (`SurfaceGui`) : captures totales et meilleure série, top 5, mis à jour toutes
  les 10 s (noms affichés = `DisplayName`, aucun texte libre).

### Nouvelle map : chantier « Map » (plan général validé le 19/12/2026)
Remplace à terme le camp, l'île flottante et les zones actuelles. Hors des 11 étapes : seuls les **décors** sont construits
(aucun système de combat, de boss, de boutique ou de mission pendant ce chantier).
- **Décisions du porteur du projet** : style **voxel** ; construction **à la main dans Studio, guidée** (l'assistant donne
  dimensions, positions, propriétés, emplacements dans l'Explorer) ; **Fonderie abandonnée retirée pour l'instant** ;
  monstres de la Forêt et du Désert **remplacés** par les nouvelles listes (noms originaux à trouver).
- **Hub, parties 1 et 2 posées dans Studio via le MCP le 19/12/2026** (à la demande du porteur du projet, valeurs du guide) :
  sol, plateaux, falaises, place, spawn, statue, chemins, 12 lampadaires (lumière un sur deux), 8 bancs (`Seat`),
  3 panneaux, 4 arbres, repères `_Guides` ; 158 Parts. Vérifié : tout ancré, aucune face visible superposée, apparition au
  spawn du hub, escalier des portails monté et descendu à pied, bancs utilisables. À valider par le porteur du projet.
- **Grandes structures de toute la map posées via le MCP le 19/12/2026** (demande : « toutes les grandes structures sans les
  détails ») : 464 Parts, toutes ancrées, aucune face visible superposée ; trajets testés en Play (spawn → balcon → voie 4 →
  retour, arène des boss, esplanade d'un portail). À valider par le porteur du projet.
  - `BattleArena` : balcon, murs et séparateurs, falaise d'apparition avec une bouche de grotte par voie ; par voie (`Lane1`…
    `Lane6`, attribut `Lane`) : sol, base colorée, ligne de défense, 6 emplacements, route, zone d'apparition, escalier de
    13 marches (8/14 de haut, 1.4 de profondeur) côté gauche de la voie, de Z −78 à −96.
  - `Portals` : 6 arches (piliers, linteau, membrane Neon translucide, enseigne au nom du monde, esplanade 16 × 16 devant,
    attribut `WorldId`). La terrasse a deux **ailes** (X ±60 à ±110, Z 50 à 60) sous les esplanades latérales ; deux arbres
    du hub reculés en Z ±44.
  - `Shops` : 8 bâtiments 24 (X) × 18 (Z) avec toit, porte, enseigne et comptoir 10 studs devant (attribut `ShopId`).
  - `BossArena` : remblai de chaussée au niveau de l'avenue + 6 marches, mesa, entrée (piliers + linteau), plateforme Ø 90
    en bandes, gradins nord / sud, scène du boss et point d'apparition.
  - `Surroundings` : collines en 3 paliers à l'ouest / à l'est du champ de bataille et au sud des portails.
  - `Worlds/<Id>` : **îles flottantes reliées au hub par des ponts** (choix du porteur du projet le 19/12/2026 : « Mondes ↔
    hub ») : île 300 × 300 (dessus 6 studs + 4 paliers de roche en cône renversé), tournée vers son pont ; pont droit
    (tablier 12 de large, garde-corps) depuis un bord marchable du hub ; esplanade d'entrée et emplacement du portail de retour
    côté pont ; volume semi-transparent réservé au lieu remarquable (attribut `Center`). Les portails restent un raccourci.
    Départ du pont, cap (0° = +X, 90° = +Z), longueur : Forêt terrasse est (110, 12.2, 95) 10° 300 ; Désert terrasse sud
    (50, 12.2, 130) 70° 300 ; Volcan (−50, 12.2, 130) 110° 300 ; Glace terrasse ouest (−110, 12.2, 95) 170° 300 ;
    Îles célestes bout de l'avenue ouest (−110, 8.6, 0) 215° 300 ; Dimension bord est de la mesa (290, 12.2, −30) −30° 250.
    Collines du sud découpées pour les ponts du Désert et du Volcan. Dessous rocheux du hub : `Hub.Ground.HubUnderside`.
  - **Vide** : en nouvelle map, `MapMode.removeLegacyGround()` (appelé par `LobbyService`) supprime au démarrage les dalles
    `Baseplate*` de Rojo ; tomber fait réapparaître au hub (`FallenPartsDestroyHeight = -80`). Testé en Play : hub → Désert et
    hub → Îles célestes à pied, aller-retour.
  - **Tags posés** (`CollectionService`) pour les systèmes futurs : `LaneBase`, `LaneDefenseLine`, `LaneSlot` (attributs
    `Lane`, `Slot`), `LaneEnemySpawn`, `PortalMembrane`, `PortalPad`, `ShopCounter`, `BossSpawnPoint`, `WorldEntry`,
    `WorldReturnPortal`.
- **Reconception visuelle (plan validé le 19/12/2026)** : style voxel cartoon ; les arches de la terrasse restent un raccourci
  de téléportation (à réassigner d'est en ouest : Dimension, Forêt, Désert, Volcan, Glace, Îles célestes, sans les déplacer) ;
  bâtiments : ouest Atelier (−40), Magasin de grappins (−18), Salle d'invocation (deux lots fusionnés, porte Z 26) ;
  est Missions (−40), Événements (−18), Cosmétique (18), Bestiaire (40) ; Classements = grand tableau dans le coin nord-ouest
  du plateau (X −62 à −26, Z −61 à −45, réservé). Ordre : hub → bâtiments → ponts → entrées des îles → défense → éclairage.
  - **Hub fait** (version de place 67) : motifs de la place (`Hub.Plaza.Inlays`), spawn en marbre avec rosace et bornes
    (`Hub.Spawn.Emblem`) et **4 passages** dans sa bordure (seuil + marche de 0.5 ; avant, on ne pouvait pas remonter sur le
    spawn), monument-fontaine en (0, 8.6, 31) avec les 6 emblèmes des mondes tournés vers leur pont (`Hub.Monument.HookMonument`,
    remplace `HookStatue`), allées et parvis des bâtiments (`Hub.Paths.ShopWalks`), 7 jardins + haies + bancs (`Hub.Gardens`),
    4 poteaux à flèches (`Hub.Props.Signposts`, remplacent `Hub.Props.Signs`). Hub : 630 parts, 7 lumières.
  - **Bâtiments faits** (version de place 70) : `Map.Shops` = `Shop_Upgrades`, `Shop_GrappleStore`, `Shop_Summoning`
    (24 × 40, ailes `Free` / `Premium`), `Shop_Missions`, `Shop_Events`, `Shop_Cosmetics`, `Shop_Bestiary` (attribut `ShopId`)
    + `Board_Leaderboards` (coin nord-ouest, panneaux `PanelCoins` / `PanelCaptures` à 5 lignes `Row1`…`Row5`, encore vides).
    Coques 24 × 18, murs 11 de haut, toit à deux pans en `WedgePart` (la pente d'une WedgePart monte vers son +Z local),
    porte ouverte de 6, intérieur visitable, comptoir tagué `ShopCounter` (+ `ShopId`, `Wing` pour l'invocation) et PNJ
    en blocs sans script derrière (attribut `NpcName`). Missions et Événements affichent « bientôt » (aucun système).
    Une boutique ≤ 200 parts ; Map : 2 075 parts, 16 lumières, 1 émetteur de particules.
  - **Silhouette et relief** (version de place 73, demande du porteur du projet : « moins carré, du relief ») :
    - Chaque bâtiment a un sous-modèle `Silhouette` : socle en pierre, pignon de façade qui dépasse du toit (à gradins :
      Atelier, Missions, Bestiaire ; arrondi : Magasin, Événements, Cosmétique ; à gradins larges : Invocation), tourelle
      d'angle à l'arrière posée sur les murs (deux pour l'Invocation) et lucarne. Invocation 228 parts, Bestiaire 218
      (au-dessus du budget indicatif de 200, accepté).
    - Les 6 îles (`Worlds/<Id>/Island`) ne sont plus des dalles carrées : `Top` = bandes de 12 suivant un contour arrondi
      bruité (rayon ~146, bord droit côté pont et entrée), `Underside` = paliers de roche dentelés + pics suspendus, `Relief`
      = collines en terrasses (crêtes sur les flancs, hauteurs à l'intérieur), rochers, mares (eau, lave, glace, vide) et
      décor du thème (arbres et champignons, colonnes et palmiers, fissures de lave et obsidienne, sapins enneigés et pics
      de glace, nuages et obélisques, éclats flottants). Allée entrée → lieu remarquable et esplanade d'entrée laissées libres.
      Repère de l'île et couches d'origine gardés en attributs de `Island` (`Frame`, `TopY`, `Layers`). 226 à 311 parts par île.
    - Map : 3 812 parts, 18 lumières. Ponts → entrées testés à pied (Forêt, Îles célestes) ; les 7 portes testées.
  - La copie `ServerStorage.MapBackups` n'a plus de tags (gardés dans l'attribut `_BackupTags`) : sinon les futurs
    systèmes qui lisent `GetTagged` compteraient ses comptoirs, voies et portails en double.
  - Sauvegardes : version de place 60 (avant), copie `ServerStorage.MapBackups.Map_v60_avant_reconception`, et
    `assets/map-backups/map_v60.json` (toutes les pièces : classe, CFrame, taille, couleur, matériau, attributs, tags).
- Étapes du chantier : 1 plan (validé) → 2 hub → 3 champ de bataille → 4 portails → 5 mondes (Forêt d'abord) →
  6 boutiques + arène des boss → 7 optimisation. Une étape n'est commencée qu'après validation de la précédente.
- **Repères** : avant = nord = −Z (le joueur regarde vers −Z à l'apparition), sol à Y = 0.2.
- **Relief (ajouté le 19/12/2026 à la demande du porteur du projet, en blocs voxel)** : les X / Z du plan ne changent pas,
  seules les hauteurs (dessus du sol) changent. On **monte** des plateaux au lieu de creuser (les anciennes dalles du sol,
  gérées par Rojo, ont leur dessus à Y = 0 : creuser les ferait apparaître dans le champ de bataille).
  - Prairie basse et champ de bataille : Y 0.2 (`HubGround` 420 × 2 × 480 en (90, −0.8, −100)).
  - Falaise d'apparition des ennemis au fond du champ de bataille (Z −330 à −345) : jusqu'à Y 24, une grotte par voie.
  - **Plateau du hub** (X −110 à 110, Z −62 à 60) : Y 8.2 ; corps en roche (Slate) 220 × 7 × 122 en (0, 3.7, −1) +
    couche d'herbe 220 × 1 × 122 en (0, 7.7, −1). La place est posée dessus (dessus à 8.6), le spawn à Y 9.1.
  - **Balcon** (ancienne terrasse, Z −62 à −78) : même hauteur que le plateau (Y 8.2), domine les voies de 8 studs ;
    un escalier de 8 marches (1 stud de haut, 1 de profondeur) descend vers chaque base, de Z −78 à −86.
  - **Terrasse des portails** (X −110 à 110, Z 60 à 130) : Y 12.2 ; roche 220 × 11 × 70 en (0, 5.7, 95) + herbe
    220 × 1 × 70 en (0, 11.7, 95) ; grand escalier depuis la place : 6 marches de 32 de large, 0.6 de haut et 1.5 de
    profondeur, de Z 51 à 60 (des marches de 1 × 1 bloquaient le personnage, testé dans Studio).
  - **Mesa de l'arène des boss** (X 160 à 290, Z −65 à 65) : Y 12.2 ; plateforme à 14.2, scène du boss à 18.2 ;
    la chaussée monte de 8.2 à 12.2 par 4 marches avant l'entrée.
  - **Collines de bordure** en marches de blocs : de part et d'autre du champ de bataille (X ±110 à ±150) jusqu'à Y 16,
    derrière les portails (Z 130 à 160) jusqu'à Y 20. L'avenue ouest et son extension restent au niveau du plateau.
  - Marches franchissables : **0.6 stud de haut au plus, 1.5 de profondeur** (1 × 1 bloque le personnage) ; les bords des plateaux sont des falaises en blocs (2 à 4 studs
    de retrait par palier) pour le style voxel.
- **Hub** : place Ø 110 centrée en (0, 8.6, 0) sur le plateau, `SpawnLocation` au centre (tournée vers −Z), statue Hook Hunters en (0, 8.6, 20),
  12 lampadaires sur un cercle de rayon 50, avenues est / ouest (X ±55 à ±108, Z −9 à 9 ; l'ouest est réservé).
- **Champ de bataille** (nord) : X −105 à 105, Z −330 à −62 ; terrasse spectateurs Z −62 à −78 (+3 studs) ; 6 voies de
  28 × 240, centres X = −85, −51, −17, 17, 51, 85, séparateurs de 6. Par voie (Z) : base −80 à −100 (ligne d'arrivée −100),
  6 emplacements de monstres −100 à −140 (Z −112 / −128, X centre −8 / 0 / +8), route −140 à −300, apparition −300 à −320.
  Ennemis en continu (pas de vagues), monstres placés immortels.
- **Portails** (sud, arc de rayon 110, tournés vers le spawn) : Forêt (84, 71) 50°, Désert des anciens (55, 95) 30°,
  Montagnes glacées (19, 108) 10°, Volcan maudit (−19, 108) −10°, Îles célestes (−55, 95) −30°, Dimension oubliée (−84, 71) −50°.
- **Boutiques** 24 × 18, X = ±96, Z = −40 / −18 / 18 / 40, façade vers la place. Ouest : améliorations, cosmétiques, gacha
  gratuit, gacha Premium. Est : classements, missions, événements, inventaire + bestiaire.
- **Arène des boss** (est) : chaussée X 108 à 165 ; entrée monumentale X 165 ; plateforme Ø 90 en (225, 2.2, 0) ;
  gradins rayon 45 à 60 ; scène d'apparition du boss en (262, 6, 0).
- **Mondes** : îles 300 × 300 autour du hub, reliées par des ponts (voir plus haut ; remplace « 400 × 400 à X ±5 000 ») ;
  entrée + portail de retour, zones débutante / intermédiaire / avancée, zone secrète, lieu remarquable ; forme propre à chaque monde.
- Explorer : `Workspace.Map` → `Hub`, `BattleArena` (`Lane1`…`Lane6`), `BossArena`, `Portals`, `Shops`, `Worlds`.
  Repères utiles aux systèmes futurs (emplacements, apparitions, lignes de défense) à taguer (`CollectionService`).
- **La map construite à la main vit dans le fichier de place** (pas dans Rojo) : sauvegarder la place souvent et exporter
  `Workspace.Map` en `.rbxm` de secours dans `assets/map-backups/` (dossier **non** mappé par Rojo).
- **Bascule automatique** (`World/MapMode`, testée dans Studio le 19/12/2026) : si la place contient `Workspace.Map` au
  démarrage du serveur, l'ancien camp, les anciennes zones (décor, barrières, contrôle d'accès) et les monstres ne sont
  **pas** construits ; seuls les `SpawnLocation` rangés dans `Workspace.Map` restent actifs ; la zone sûre devient toute
  l'emprise du hub (`LobbyConfig.HUB_AREA`, X −120 à 300, Z −340 à 140). Sans `Workspace.Map` : ancien jeu inchangé.
  Pendant le chantier, il n'y a donc aucun monstre dans la nouvelle map : ils reviendront avec les mondes (étape 5).
- StreamingEnabled à activer ; budgets indicatifs : hub ≤ 2 500 parts, champ de bataille ≤ 2 000, portail ≤ 150,
  boutique ≤ 200, arène ≤ 1 500, monde ≤ 7 000.

### Import des modèles Blender dans Studio (porteur du projet)
1. Régénérer si besoin (racine du repo) :
   `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python tools\blender\generate_monsters.py -- assets\monsters src\server\World\MonsterModelStyle.luau`
   (rendus de contrôle dans `assets/monsters/previews/`).
2. Studio : Avatar / Home > **Import 3D** > `assets/monsters/fbx/<Id>.fbx` (les meshes sont publiés sur le compte du porteur).
3. Vérifier que le Model importé contient bien les MeshParts nommées (Body, WingL…, MarkerOrigin, MarkerFront, MarkerUp).
4. Clic droit sur le Model > **Save to File** > `assets/monsters/models/<Id>.rbxm` (nom exact de l'Id), puis supprimer
   le Model du Workspace. Rojo le place dans `ServerStorage.MonsterModels` ; `MonsterBuilder` l'utilise automatiquement.

### Assets
Assets autorisés uniquement : créés par nous et publiés par le compte du porteur du projet, ou gratuits
dans le Creator Store de Roblox. Pipeline prévu :
- **Animations de monstres** : procédurales en code (pas d'upload nécessaire).
- **Animations du joueur** : KeyframeSequence générée, puis publiée par le porteur du projet via l'Animation Editor.
- **Modèles 3D** : **style voxel** (blocs), choisi par le porteur du projet le 19/12/2026 après comparaison entre les
  modèles lisses (`tools/blender/`) et le voxel (`wolf-golem/`). Construits en Parts (couleurs nettes, aucun mesh à
  publier) ; les 6 monstres lisses de la forêt sont à refaire en voxel. Générés par script (Blender en Python) ou assemblés en Parts, exportés en `.rbxm` / `.fbx`.
- **Effets sonores** : synthétisés par script, puis importés via l'Asset Manager. Musique : Creator Store (licence Roblox).
- **Images d'interface** : SVG -> PNG générés, importés en Decal / Image.

---

## 2. État actuel du repository

- Remote : `https://github.com/ahrizmo/dev_roblox` (branche par défaut `main`).
- PR #2 (fusionnée) : structure Rojo, outils, ce fichier.
- PR #3 (fusionnée) : étape 1 (fondations, sprint) et CI GitHub Actions.
- `feature/step2-grapple` : étape 2 (validée) + retour de visée et indicateur de recharge.
- `feature/step3-capture` (part de `feature/step2-grapple`) : mini-jeu de capture, raretés, effet d'attraction.
- `feature/step4-monsters` (part de `feature/step3-capture`) : monstres, spawn pondéré, IA, décor de la forêt, modèles Blender.
- `feature/step5-economy` (part de `feature/step4-monsters`) : pièces, récompenses, sauvegarde minimale.
- `feature/step6-progression` (part de `feature/step5-economy`) : grappins, améliorations, bestiaire, zones.
- `feature/step7-gacha` (part de `feature/step6-progression`) : gacha gratuit, fragments, pity, tests Lune dans la CI. PR #4.
- `feature/spawn-lobby` (part de `feature/step7-gacha`) : camp des chasseurs (lobby de spawn). PR #5.
- PR #4 et #5 fusionnées dans `main` le 19/12/2026.
- `feature/step8-premium` (part de `main`) : Étoiles, styles cosmétiques, bannière Premium, ProcessReceipt. PR #6 (fusionnée).
- `feature/step9-save` (part de `main`) : verrou de session, migrations, sécurité du déplacement. PR #7.
- `feature/step10-polish` (part de `feature/step9-save`) : options, effets réduits, interface mobile, écran de chargement. PR #8.
- `feature/improvements` (part de `feature/step10-polish`) : menu Test Studio, contournement des obstacles, traînées des styles rares.
- Protection de `main` : ruleset « main » créé par `ahrizmo` (pas de suppression, pas de force-push,
  PR obligatoire, check `StyLua, Selene, Rojo build` obligatoire) mais **désactivé** au 19/12/2026 : à passer
  en « Active » par `ahrizmo` (le compte `Lunarusss` n'a pas les droits d'administration).

### Mode de travail avec Studio
Le code vit dans ce repo et est synchronisé dans Studio par **Rojo** : pas de copier-coller de scripts.
Chaque étape indique quand même dans quel service Roblox atterrit chaque script (voir section 4).
Ce qui se construit à la main dans Studio (maps, modèles 3D de monstres) devra être exporté en `.rbxm`
dans un dossier `assets/` mappé par Rojo (à décider à l'étape 4).

---

## 3. Outils et technologies

| Outil | Version figée | Rôle |
|---|---|---|
| Roblox Studio | dernière version | Exécution, test, édition des maps et assets |
| Rokit | 1.2.0 (installé via winget) | Installe et fige les versions des outils ci-dessous |
| Rojo | 7.8.0 | Synchronise `src/` vers Studio |
| StyLua | 2.7.0 | Formatage |
| Selene | 0.33.0 | Analyse statique (lint) |
| luau-lsp | 1.71.0 | Autocomplétion, vérification des types |
| Wally | 0.3.2 | Dépendances Luau (pas encore utilisé) |
| Lune | 0.11.2 | Exécute les tests de la logique pure hors de Roblox (`lune run tests/run`), en local et dans la CI |
| VS Code | — | Éditeur (extensions recommandées dans `.vscode/extensions.json`) |
| Git + GitHub CLI | — | Versionnement |
| Blender | 5.3.1 (winget `BlenderFoundation.Blender`) | Modèles 3D des monstres générés par script (`tools/blender/`) |
| Python | 3.10+ (déjà installé, lanceur `py`) | Scripts de génération d'assets dans `tools/` (bibliothèque standard uniquement) |

Les versions sont figées dans [`rokit.toml`](rokit.toml). Pour installer exactement les mêmes : `rokit install`.

---

## 4. Structure du projet

```
dev_roblox/
├── CLAUDE.md               # Ce document
├── README.md
├── default.project.json    # Arbre Rojo : fichiers -> instances Roblox
├── rokit.toml              # Versions des outils
├── stylua.toml             # Règles de formatage
├── selene.toml             # Règles de lint (std = roblox)
├── .luaurc                 # Mode strict de Luau pour tout le projet
├── .vscode/                # Réglages + extensions recommandées (versionnés)
├── .mcp.json               # Serveur MCP Roblox Studio (pilotage de Studio par Claude Code)
├── .claude/skills/         # Skills Claude Code du projet (voir « Skills Claude Code » ci-dessous)
├── wolf-golem/             # Modèle voxel de Lycanforge : script Blender, .blend, rendus de contrôle
├── assets/sounds/          # Effets sonores générés (.wav), à importer dans Roblox
├── assets/monsters/
│   ├── fbx/                # Modèles générés par Blender, à importer dans Studio
│   ├── previews/           # Rendus de contrôle (un par monstre + _lineup.png)
│   └── models/             # .rbxm sauvés depuis Studio -> ServerStorage.MonsterModels (Rojo)
├── tools/
│   ├── generate_sounds.py  # Synthèse des effets sonores : py tools/generate_sounds.py assets/sounds
│   └── blender/
│       ├── generate_monsters.py   # Modèles lisses des monstres (ancien style, Blender en ligne de commande)
│       ├── build_falotin.py       # Falotin (monstre voxel) : modèle, rendus, animation Blender
│       └── export_voxel_model.py  # Modèle voxel .blend -> module Luau de blocs (Config/VoxelModels)
├── tests/run.luau          # Tests de la logique pure (Lune) : probabilités du gacha, pity, tirage pondéré
└── src/
    ├── server/                         # -> ServerScriptService.Server
    │   ├── init.server.luau            # Crée les remotes, init()/start() des services
    │   ├── World/
    │   │   ├── LobbyBuilder.luau       # Camp des chasseurs (lobby de spawn) et portails de retour
│   │   ├── MapMode.luau            # Bascule ancienne map (code) / nouvelle map (Workspace.Map faite à la main)
    │   │   ├── GrappleModelBuilder.luau # Modèle 3D du grappin équipé dans l'outil (griffes en Motor6D)
    │   │   ├── GrappleModelData.luau   # GÉNÉRÉ : meshes, couleurs, positions et charnières des grappins
    │   │   ├── GrappleModelVariants.luau # Grappins sans modèle propre : modèle de base + couleurs
    │   │   ├── MonsterBuilder.luau     # Construit le Model d'un monstre (modèle Blender importé ou Parts)
    │   │   ├── MonsterModelStyle.luau  # GÉNÉRÉ par le script Blender : couleurs / rôles des morceaux
    │   │   ├── IslandBuilder.luau      # Île flottante voxel de la Forêt enchantée (sol, arbre géant, ruines, pont)
    │   │   └── ZoneBuilder.luau        # Sol et décor généré d'une zone
    │   └── Services/
    │       ├── SprintService.luau      # Endurance + WalkSpeed (autorité)
    │       ├── SecurityService.luau    # Garde-fou de déplacement (anti-téléportation / vitesse)
    │       ├── DataService.luau        # Profils DataStore : verrou de session, migrations, sauvegardes
    │       ├── CurrencyService.luau    # Solde de pièces (add / spend, serveur uniquement)
    │       ├── RewardService.luau      # Récompense des captures + statistiques
    │       ├── InventoryService.luau   # Grappins possédés / équipé, améliorations, fragments
    │       ├── BestiaryService.luau    # Bestiaire, récompenses de collection
    │       ├── ZoneService.luau        # Déblocage des zones, barrières, contrôle d'accès
    │       ├── GachaService.luau       # Gacha gratuit : tirages, pity, doublons -> fragments, échange
    │       ├── LobbyService.luau       # Camp : portails, zone sûre, tableau des meilleurs
    │       ├── PurchaseService.luau    # ProcessReceipt idempotent (achats Robux)
    │       ├── PremiumGachaService.luau # Étoiles, styles cosmétiques, bannière Premium, PolicyService
    │       ├── SettingsService.luau    # Options du joueur (validées, sauvegardées)
    │       ├── CaptureService.luau     # Simulation serveur du mini-jeu de capture (clics + QTE)
    │       ├── DebugTuningService.luau # Réglage de la difficulté en direct (Studio uniquement)
    │       ├── DebugCheatsService.luau # Menu Test : pièces, Étoiles, captures, zones (Studio uniquement)
    │       ├── GrappleService.luau     # Outil Grappin + validation des tirs
    │       ├── MonsterService.luau     # Apparition pondérée, IA (promenade / fuite / téléportation)
    │       └── TestTargetService.luau  # Mannequins de test (désactivables)
    ├── client/                         # -> StarterPlayer.StarterPlayerScripts.Client
    │   ├── init.client.luau            # init()/start() des contrôleurs
    │   ├── Controllers/
    │   │   ├── HudController.luau      # Compteur de pièces, gains / dépenses
    │   │   ├── MenuController.luau     # Barre de menus, fenêtres, notifications, barrières locales
    │   │   ├── GachaController.luau    # Menu Invocation, demandes de tirage, révélation
    │   │   ├── LobbyController.luau    # Panneaux des portails, autel, indicateur de zone sûre
    │   │   ├── ShopController.luau     # Menu Boutique (Premium)
    │   │   ├── SettingsController.luau # Menu Options (volumes, effets, noms)
    │   │   ├── SprintController.luau   # Entrées (Shift / bouton tactile / L3), FOV
    │   │   ├── GrappleController.luau  # Visée (clic / toucher / R2), prédiction, tirs des autres
    │   │   ├── CaptureController.luau  # Entrées du mini-jeu (clics, touches QTE), tutoriel, sons
    │   │   ├── DebugController.luau    # Panneau « Réglages » (Studio uniquement)
    │   │   └── MonsterVisualsController.luau # Animations procédurales, noms, effet de téléportation
    │   ├── Effects/
    │   │   ├── GrappleVisual.luau      # Projectile, corde, impact, surbrillance, attraction
    │   │   ├── GrappleToolAnimator.luau # Animation locale des grappins en main (griffes, lueur)
    │   │   ├── SoundPlayer.luau        # Lecture des effets sonores de SoundConfig (volumes du joueur)
    │   │   └── QualityManager.luau     # Effets réduits (mobile), noms des monstres
    │   └── UI/
    │       ├── CoinsHud.luau           # Compteur de pièces + gains animés
    │       ├── Theme.luau              # Style « voxel / arcade » : couleurs, polices, relief, contours, ombres
    │       ├── Window.luau             # Boîte à outils : fenêtre modale, cartes, boutons, notifications
    │       ├── GrapplesPanel.luau      # Fenêtre Grappins (équiper, améliorer)
    │       ├── BestiaryPanel.luau      # Fenêtre Bestiaire (découvertes, chances d'apparition)
    │       ├── GachaPanel.luau         # Fenêtre Invocation (probabilités exactes, pity, résultats)
    │       ├── ShopPanel.luau          # Fenêtre Boutique (Étoiles, bannière Premium, achat direct)
    │       ├── SettingsPanel.luau      # Fenêtre Options
    │       ├── LoadingScreen.luau      # Écran de chargement (jusqu'au chargement du profil)
    │       ├── StaminaBar.luau         # Barre d'endurance (construite en code)
    │       ├── GrappleHud.luau         # Surbrillance de visée + barre de recharge
    │       └── CaptureGui.luau         # Interface du mini-jeu + bouton TIRER + bandeau de résultat
    └── shared/                         # -> ReplicatedStorage.Shared
        ├── Constants.luau              # Nom du jeu, noms d'attributs
        ├── Remotes.luau                # Déclaration centralisée des RemoteEvents
        ├── Types.luau                  # Types partagés (PlayerData…)
        ├── Config/
        │   ├── SprintConfig.luau       # Toutes les valeurs du sprint
        │   ├── EconomyConfig.luau      # Monnaie, récompenses de capture, bonus de série
        │   ├── GachaConfig.luau        # Bannières, poids, pity, fragments (module pur, testé)
        │   ├── LobbyConfig.luau        # Camp : position, portails, autel, tableau, zone sûre
        │   ├── PremiumConfig.luau      # Produits Robux, styles cosmétiques, bannière Premium (module pur, testé)
        │   ├── SettingsConfig.luau     # Options du joueur : défauts et validation (module pur, testé)
        │   ├── GrappleConfig.luau      # Stats des grappins, portée, recharge, visuel
        │   ├── CaptureConfig.luau      # Difficulté par rareté, touches du QTE, réseau du mini-jeu
        │   ├── MonsterConfig.luau      # Monstres : rareté, poids, comportement, modèle en Parts / voxel
        │   ├── VoxelModels/            # GÉNÉRÉS par export_voxel_model.py (ex. Lycanforge.luau)
        │   ├── ZoneConfig.luau         # Zones : emplacement, taille, monstres max, décor
        │   ├── RarityConfig.luau       # Raretés : noms, couleurs, ordre
        │   └── SoundConfig.luau        # Ids des effets sonores (à remplir après import)
        └── Modules/
            ├── RateLimiter.luau        # Anti-spam par joueur (seau à jetons)
            ├── Signal.luau             # Événements entre modules d'un même côté
            ├── GachaLogic.luau         # Règles du tirage : pool, probabilités exactes, pity (pur, testé)
            ├── SaveLogic.luau          # Règles de sauvegarde : format, verrou, migrations (pur, testé)
            ├── ReceiptLedger.luau      # Reçus Robux en cours de traitement (pur, testé)
            └── WeightedRandom.luau     # Tirage pondéré + probabilités exactes (spawn, gachas)
```

### Skills Claude Code (`.claude/skills/`)
| Skill | Quand |
|---|---|
| `roblox-preflight` | Avant chaque commit / PR : StyLua, Selene, Lune, sourcemap, luau-lsp (`scripts/preflight.sh`) |
| `add-game-content` | Ajouter un monstre, un grappin ou une zone (tous les fichiers liés) |
| `new-service-or-remote` | Nouveau Service / Controller / remote / champ de sauvegarde (modèles + checklist sécurité) |
| `rng-odds-change` | Modifier poids, pity, bannières, poids d'apparition (probabilités affichées = réelles) |
| `studio-smoke-test` | Test rapide dans Studio via le MCP (ne remplace pas la validation du porteur du projet) |
| `repo-skill-advisor` | Analyser le projet et proposer de nouveaux skills (rien n'est créé sans validation) |
| `roblox-audit` | Audit sécurité / monétisation / sauvegarde / API avant publication (rapport d'abord) — tiers, MIT |
| `roblox-gamepasses` | Developer Products, `ProcessReceipt`, `PolicyService` — tiers, MIT |
| `roblox-mcp` | Installation et usage du MCP Roblox Studio — tiers, MIT |
| `roblox-building` | Construire / corriger la map via le MCP : z-fighting, interstices, collisions, assets du Store, éclairage — tiers, MIT |

Skills tiers : source et version dans `.claude/skills/THIRD_PARTY.md` ; en cas de conflit, ce fichier prévaut.

`StarterPlayer.EnableMouseLockOption` est à `false` (dans `default.project.json`) : Shift sert au sprint,
il ne doit pas aussi basculer le Shift Lock.

### Flux du sprint (modèle à suivre pour les systèmes suivants)
Client (`SprintController`) → `RequestSprint(boolean)` → serveur (`SprintService`) valide le type, limite le débit,
décide s'il court (mouvement réel, endurance, épuisement), règle `Humanoid.WalkSpeed` → réplique l'état via
les attributs du `Player` (`Stamina`, `IsSprinting`, `IsExhausted`) → le client affiche (barre, FOV).

### Correspondance Rojo
| Dossier | Instance Roblox | Visible par le client ? |
|---|---|---|
| `src/server` | `ServerScriptService.Server` | **Non** |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | Oui |
| `src/shared` | `ReplicatedStorage.Shared` | **Oui** (lisible par les exploiteurs) |

Règles de nommage des fichiers pour Rojo :
- `*.server.luau` → `Script`, `*.client.luau` → `LocalScript`, `*.luau` → `ModuleScript`.
- `init.server.luau` / `init.client.luau` / `init.luau` : le dossier devient lui-même le script ; ses fichiers en sont les enfants.
- Le `Baseplate` de `Workspace` est défini dans `default.project.json`. Les maps et assets créés dans Studio restent dans Studio (ou en `.rbxm` versionné si besoin, à décider).

### Architecture cible complète (créée étape par étape)
```
src/server/Services/
  SprintService        (1)  endurance, vitesse
  GrappleService       (2)  validation des tirs : recharge, portée, ligne de vue, cible existante
  CaptureService       (3)  état des captures en cours, simulation de la résistance, issue décidée serveur
  MonsterService       (4)  spawn pondéré par zone, IA simple, réapparition
  CurrencyService      (5)  solde, gains (uniquement appelé par d'autres services)
  InventoryService     (6)  grappins possédés / équipé, améliorations, fragments
  BestiaryService      (6)  monstres découverts, compteurs, récompenses de collection
  ZoneService          (6)  conditions de déblocage, accès aux zones
  GachaService         (7)  tirages gratuits, doublons, pity (RNG serveur)
  PremiumGachaService  (8)  tirages Robux, vérif PolicyService
  PurchaseService      (8)  ProcessReceipt idempotent
  DataService          (9)  profils DataStore : chargement, sauvegarde, verrou de session, migration
src/client/Controllers/     SprintController, GrappleController, CaptureController, MonsterVisualsController,
                            HudController, MenuController, GachaController, SettingsController
src/client/UI/              composants d'interface construits en code (barres, fenêtres, cartes de résultat)
src/shared/Config/          SprintConfig, GrappleConfig, MonsterConfig, RarityConfig, ZoneConfig,
                            GachaConfig, PremiumConfig (IDs de produits à renseigner), EconomyConfig
src/shared/Modules/         utilitaires purs (RateLimiter, WeightedRandom, Signal…)
src/shared/Types.luau       types partagés (PlayerData, MonsterDef, GrappleDef…)
ServerStorage (assets/)     modèles de monstres et de grappins (.rbxm), clonés par le serveur
```
Chaque point d'entrée (`init.server.luau`, `init.client.luau`) enregistre ses modules **explicitement**
(pas de `require` dynamique, pour garder le typage strict) puis appelle `init()` sur tous, puis `start()`.
Un seul `Script` serveur et un seul `LocalScript` client : tout le reste est en ModuleScripts.

---

## 5. Lancer et tester

### Première installation (nouvelle machine)
```powershell
winget install --id Rojo.Rokit -e
rokit install
```
Dans Roblox Studio : installer le plugin Rojo (`rojo plugin install`, ou via le Creator Store) en **version 7.8.x**, identique au CLI.

### Session de développement
1. `rojo serve` à la racine du projet (ou « Rojo: Open menu » dans VS Code).
2. Studio : ouvrir une place (vide ou la place du jeu), plugin Rojo → **Connect**.
3. Éditer dans VS Code ; Rojo synchronise en direct. Tester avec **Play** / **Play Here** / **Start (serveur + N clients)**.

### Construire un fichier de place
```powershell
rojo build -o dev_roblox.rbxl
```
(les fichiers `.rbxl` / `.rbxlx` sont ignorés par Git).

### Vérifications avant chaque commit
```powershell
stylua src tests
selene src
lune run tests/run
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --platform=roblox --definitions=<globalTypes.d.luau> --sourcemap=sourcemap.json src
```
- `luau-lsp analyze` ne télécharge pas seul les types de l'API Roblox : lui passer le fichier
  `globalTypes.None.d.luau` publié dans le repo luau-lsp (`scripts/`). Sans ce fichier, il ne vérifie que
  la syntaxe et le mode strict. L'extension VS Code charge ces types automatiquement (onglet « Problèmes »).
- Ne jamais affirmer qu'une fonctionnalité est testée sans l'avoir réellement lancée dans Studio.

---

## 6. Conventions de nommage

| Élément | Convention | Exemple |
|---|---|---|
| ModuleScript / fichier | PascalCase | `InventoryService.luau` |
| Services serveur | `<Nom>Service` | `DataService` |
| Contrôleurs client | `<Nom>Controller` | `CameraController` |
| Variables, fonctions | camelCase | `local playerData`, `function getCoins()` |
| Constantes | UPPER_SNAKE_CASE | `MAX_HEALTH` |
| Types | PascalCase | `type PlayerData = {...}` |
| Membres privés d'un module | préfixe `_` | `self._connections` |
| RemoteEvents | Verbe + nom, PascalCase | `RequestPurchase`, `InventoryUpdated` |
| Services Roblox | nom exact du service | `local Players = game:GetService("Players")` |

---

## 7. Standards Luau

- `--!strict` en tête de chaque fichier (le mode strict est aussi le défaut via `.luaurc`).
- Typer les paramètres et valeurs de retour publics ; définir les types partagés dans `src/shared/Types.luau`.
- Toujours `game:GetService("X")`, jamais `game.X`.
- Utiliser `task.spawn`, `task.delay`, `task.wait` (jamais `spawn`, `delay`, `wait`).
- Pas de variables globales ; tout est `local`.
- Un module retourne une seule table ; figer les tables de constantes avec `table.freeze`.
- Vérifier `nil` avec `FindFirstChild` / `WaitForChild` (avec délai côté client) plutôt que d'indexer directement des instances incertaines.
- Utiliser `pcall` autour de tout appel qui peut échouer (DataStore, MarketplaceService, HTTP…).
- Formatage : StyLua (tabulations, colonnes de 120, guillemets doubles), appliqué à l'enregistrement dans VS Code.
- Commentaires : expliquer le *pourquoi*, pas le *quoi*.

---

## 8. Bonnes pratiques Roblox

- **Serveur = autorité.** Tout état de jeu important (monnaie, inventaire, vie, progression) est calculé et stocké sur le serveur.
- Le client ne fait que : afficher, capter les entrées, prédire visuellement, et *demander* au serveur.
- Déconnecter les connexions (`:Disconnect()`) et détruire les instances qui ne servent plus ; nettoyer à `Players.PlayerRemoving`.
- Ne pas mettre de logique serveur ou de secrets dans `ReplicatedStorage` ni `Workspace`.
- Assets serveur uniquement (modèles à cloner, etc.) : `ServerStorage`.
- Préférer `CollectionService` (tags) aux scripts dupliqués dans chaque objet.
- Utiliser `Attributes` pour les petites données répliquées sur les instances.

---

## 9. Gestion des dépendances

- Aucune dépendance externe pour le moment.
- Si besoin, utiliser **Wally** : créer `wally.toml`, lancer `wally install`, puis ajouter `Packages` dans `default.project.json` (sous `ReplicatedStorage`) et, si des packages serveur sont utilisés, `ServerPackages` (sous `ServerScriptService`).
- Les dossiers `Packages/`, `ServerPackages/`, `DevPackages/` sont ignorés par Git ; `wally.lock` doit être versionné.
- Toute nouvelle dépendance doit être validée par le porteur du projet et notée ici (nom, version, raison).

---

## 10. RemoteEvents et RemoteFunctions

- Tous les remotes sont **déclarés à un seul endroit** (`src/shared/Remotes.luau`) et **créés par le serveur** au démarrage dans un dossier `ReplicatedStorage.Remotes`. Le client les récupère avec `WaitForChild`.
- `RemoteEvent` par défaut. `RemoteFunction` seulement pour une question client → serveur qui attend une réponse.
- **Jamais de `RemoteFunction:InvokeClient`** : un client malveillant peut ne jamais répondre et bloquer le serveur.
- `UnreliableRemoteEvent` pour les données fréquentes et non critiques (effets visuels, positions cosmétiques).
- Nommer les remotes par l'intention (`RequestEquipItem`), pas par l'effet (`SetItem`).

---

## 11. Sécurité (anti-exploit)

Un exploiteur contrôle entièrement son client : il peut lire tout ce qui est répliqué, appeler n'importe quel remote avec n'importe quels arguments, à n'importe quelle fréquence.

Pour **chaque** handler `OnServerEvent` / `OnServerInvoke` :
1. **Valider les types** de chaque argument (`typeof(x) == "string"`, nombres finis et non `NaN`, instances du bon `ClassName`…).
2. **Valider les valeurs** : bornes, longueur des chaînes, appartenance à une liste blanche d'identifiants connus.
3. **Vérifier les droits** : le joueur possède-t-il l'objet ? est-il assez proche ? l'action est-elle possible dans son état actuel ?
4. **Limiter le débit** (rate limit par joueur et par remote).
5. Ne jamais accepter du client un résultat (« j'ai gagné 100 pièces », « j'ai infligé 50 dégâts ») : le client envoie une *intention*, le serveur calcule le résultat.
6. Ne jamais utiliser `loadstring` ni exécuter du texte venant d'un joueur. Filtrer tout texte affiché à d'autres joueurs avec `TextService:FilterStringAsync`.
7. Ne pas faire confiance à la physique possédée par le client (position, vitesse) pour des décisions importantes sans vérification de cohérence.

---

## 12. Performances

- Éviter le travail par frame (`RunService.Heartbeat` / `RenderStepped`) quand un événement suffit.
- Limiter la fréquence et la taille des messages réseau ; regrouper les mises à jour.
- Réutiliser les instances fréquemment créées (pooling) plutôt que `Instance.new` / `Destroy` en boucle.
- Activer le `StreamingEnabled` si la map devient grande (décision à prendre avec le porteur du projet).
- DataStores : sauvegarder à intervalles et à la déconnexion / `game:BindToClose`, jamais à chaque changement ; respecter les quotas.
- Profiler avec le **MicroProfiler** (Ctrl+F6) et la **Developer Console** (F9) avant d'optimiser.

---

## 13. Workflow Git

- `main` = état stable. Pas de commit direct sur `main`.
- Une branche par sujet : `feature/<nom>`, `fix/<nom>`, `chore/<nom>`, `docs/<nom>`.
- Messages de commit courts, à l'impératif (anglais ou français, mais cohérent).
- Avant chaque commit : StyLua, Selene, vérification des types (section 5).
- Fusion dans `main` via Pull Request sur GitHub.
- **CI** ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)), sur chaque PR et chaque push sur `main` :
  installe Rokit 1.2.0 (release officielle) puis les outils de `rokit.toml`, et lance
  `stylua --check src tests`, `selene src`, `rojo build -o build.rbxlx`, `luau-lsp analyze` (mode strict, types de l'API Roblox
  pris au tag de la version de `rokit.toml`), `lune run tests/run`. Aucune publication sur Roblox.
  Changer une version d'outil = modifier `rokit.toml` (la CI suit automatiquement).
- Ne pas versionner : fichiers de place générés, `sourcemap.json`, dossiers Wally, secrets.

---

## 14. Débogage et tests

- **Output** de Studio : les messages sont préfixés par leur contexte (`[Server]`, `[Client]`, `[NomDuService]`).
- **Start** avec 2+ joueurs pour tester tout ce qui est réseau / réplication.
- Tester côté serveur les cas abusifs : arguments invalides, appels répétés, joueur qui quitte en pleine action.
- Developer Console (F9) pour les erreurs côté client en jeu publié.
- Tests automatisés : `lune run tests/run` (logique pure : gacha gratuit et Premium, tirage pondéré, sauvegarde), aussi lancés par la CI. Les modules
  testés ne doivent utiliser aucune API Roblox (le chargeur de `tests/run.luau` ne simule que `script.Parent`).
- Toujours signaler une erreur avec sa cause ; ne jamais déclarer une fonctionnalité testée sans l'avoir réellement exécutée.

---

## 15. Méthodologie de collaboration

- Analyser le code existant avant de le modifier ; modifications minimales et ciblées.
- Le porteur du projet définit les besoins ; l'assistant propose et réalise la partie technique.
- En cas d'ambiguïté ou de choix technique important : poser la question, présenter les options avec leurs avantages et inconvénients.
- Valider chaque fonctionnalité avant de passer à la suivante.
- **Toujours proposer des suggestions** d'amélioration (gameplay, technique, organisation) quand c'est possible,
  à chaque réponse ; le porteur du projet choisit lesquelles retenir.
- Mettre à jour ce fichier quand l'architecture ou les conventions évoluent.
