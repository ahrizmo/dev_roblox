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
  identique. `Workspace.FallenPartsDestroyHeight = -300` (−80 avant le 20/12/2026) : tomber dans le vide fait réapparaître au camp.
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
    `Baseplate*` de Rojo ; tomber renvoie à l'entrée du dernier monde ou au hub (voir « Étape 6, chute dans le vide »). Testé en Play : hub → Désert et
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
  - **Ponts faits** (version de place 76) : `Worlds/<Id>/Bridge` reconstruit (extrémités gardées en attributs `HubEnd` /
    `IslandEnd`) : tablier de 16 (14 + bordures relevées) **0.14 au-dessus du sol** des deux bouts (avant : 0.02 dessous,
    faces qui scintillaient), poteaux tous les 10, lanternes tous les 40 (une sur quatre éclaire), `Belvedere` à mi-chemin
    (30 × 24 : bancs, colonne-lanterne avec panneaux « → monde » / « → Hub », pyramide renversée dessous), `Gate` côté hub
    (portique au nom du monde, « Hub » au dos). Matériaux par monde : bois (Forêt), grès (Désert), basalte et métal
    (Volcan), pierre bleutée et glace (Glace), marbre et or (Îles célestes), ardoise et néon violet (Dimension).
    Îles célestes : garde-corps à partir de 6 studs et portique sur le tablier (le départ frôle le Magasin de grappins).
    Les portiques du Désert et du Volcan sont en partie pris dans les collines taillées. ~150 parts par pont ;
    Map : 4 676 parts, 47 lumières. Testé en Play : aller-retour hub → entrée de chaque île à pied.
  - **Refonte « style de la planche de référence »** (plan validé le 20/12/2026 ; planche du porteur du projet : bâtiments
    cartoon imposants, socle en pierre, escalier, colonnes, enseigne 3D au sommet, bannières, braseros, intérieur complet).
    Disposition : 4 grands bâtiments sur les côtés du plateau (ouest : Magasin de grappins au nord, Salle d'invocation au
    sud ; est : Atelier au nord, Boutique cosmétique au sud), bord nord : Classements (ouest), arche « CHAMP DE BATAILLE »
    (centre), Missions (est) ; terrasse : Bestiaire (sud-ouest), Événements (sud-est), cercle des 6 portails au centre.
    Budget indicatif relevé à ~400 parts par grand bâtiment. Ordre : invocation → magasin, atelier, cosmétique →
    classements, missions, événements, bestiaire → arche → portails → statue et décor.
    - **Plateau agrandi** (version de place 79) : X −140 à 140 (280 × 122), falaises `Ledge_PlateauE/W` déplacées +
      `Ledge_PlateauExt*` ; avenues jusqu'à ±140 ; remblai de la chaussée de l'arène réduit à X 140–151 ; **Îles célestes
      reculées de 30 vers l'ouest** (pont identique, départ (−140, 8.6, 0)) ; `LobbyConfig.HUB_AREA.minX` = −150.
    - **Salle d'invocation faite** (`Shops.Hall_Summoning`, remplace `Shop_Summoning`, 295 parts, 2 lumières) : façade vers
      +X en (−104, 8.6, 32), socle 35 × 34 et 3 marches, porte en arc 8 × 10 avec voile `ForceField` traversable, tours
      avant à fenêtres lumineuses, porche à colonnes de marbre, enseigne, dôme et cristal géant à deux anneaux ; intérieur :
      cercle d'invocation, autel au cristal flottant, obélisques, 6 colonnes, comptoirs `SummoningFree` / `SummoningPremium`
      (tag `ShopCounter`, `ShopId`, `Wing`) avec Sage Lumen et Astra ; parvis dallé jusqu'à l'avenue, braseros (`Fire`),
      lanternes. Couleur lumineuse `6a4dff` (un violet plus rose devient magenta sous le néon). Testé à pied : parvis, porte,
      deux comptoirs, fond de la salle, sortie (en contournant l'autel).
    - **Magasin de grappins fait** (version de place 81, `Shops.Hall_GrappleStore`, `ShopId` = GrappleStore, 266 parts,
      2 lumières) : façade vers +X en (−104, 8.6, −33) ; remplace `Shop_GrappleStore` **et** `Shop_Upgrades` (l'Atelier sera
      reconstruit à l'est). Rez-de-chaussée en pierre, vitrines, auvent rayé bleu et blanc, étage à colombages, toit bleu avec
      avant-corps à enseigne, médaillon et **vrai grappin du jeu géant** au sommet ; intérieur parquet : les 7 grappins sur
      présentoirs (socle lumineux à la couleur de la rareté, plaque au nom), Fil du destin sous vitre au centre, comptoir
      `GrappleStoreCounter` avec Corda, écrans, cordes, caisses ; parvis, tonneaux, lanternes. Les grappins exposés sont les
      MeshParts de `GrappleModelData` (ancrées, sans collision, attribut `DisplayGrapple`). Testé à pied : entrée, comptoir,
      allée des présentoirs, sortie.
    - **Atelier d'améliorations fait** (version de place 86, `Shops.Hall_Upgrades`, `ShopId` = Upgrades, 227 parts,
      1 lumière) : façade vers −X en (104, 8.6, −33) ; remplace `Shop_Missions` et `Shop_Events` (sans système, à
      reconstruire au bord nord et sur la terrasse) et `ForecourtE_N`. Brique, porte de garage à moitié levée et bandes de
      sécurité, hublots, étage en tôle, toit en dents de scie, cheminées (fumée), tuyaux de cuivre, **deux engrenages
      géants qui tournent** au-dessus de l'enseigne ; intérieur : enclume, établis et panneaux d'outils, presse au cœur
      lumineux, comptoir `UpgradesCounter` avec Maître Boulon ; parvis à engrenage incrusté, bornes, lanternes.
      Testé à pied : entrée, comptoir, établis (en contournant l'enclume), sortie vers l'avenue.
    - **Boutique cosmétique faite** (version de place 88, `Shops.Hall_Cosmetics`, `ShopId` = Cosmetics, 205 parts,
      3 lumières) : façade vers −X en (104, 8.6, 32) ; remplace `Shop_Cosmetics` **et** `Shop_Bestiary` (le Bestiaire sera
      reconstruit sur la terrasse, PNJ Archiviste Plume) et `ForecourtE_S`. Crème et rose, pilastres, deux vitrines à
      mannequins habillés aux couleurs des styles de corde (`PremiumConfig`), auvents festonnés, porte en arc, étage lilas à
      hublots, toit turquoise à gradins, fronton, enseigne à ampoules, **diamant géant qui tourne et flotte** ; intérieur :
      podium central avec mannequin tournant (style Nébuleuse) sous un projecteur, portants, miroirs, bobines des 6 styles,
      cabine d'essayage, comptoir `CosmeticsCounter` avec Paillette ; parvis en marbre rose, tapis rouge, pots de fleurs.
      Testé à pied : entrée, comptoir, portants et miroirs, sortie vers l'avenue. Un parvis ne doit pas déborder sur une
      avenue (faces au même niveau = scintillement) : celui-ci s'arrête à Z 9.
    - **Monument des Classements fait** (version de place 90, `Shops.Monument_Leaderboards`, `ShopId` = Leaderboards,
      146 parts, 1 lumière) : remplace `Board_Leaderboards` (copie dans `ServerStorage.MapBackups.Board_Leaderboards_v88`),
      même emplacement (centre X −44, bord nord, face au sud). Socle à 3 gradins (8.8 / 9.4 / 10.0 depuis l'herbe à 8.2),
      tapis rouge, mur en grès avec cadre doré et trois panneaux : `PanelCoins` / `PanelCaptures` (d'origine) et
      `PanelStreak` (« 🔥 Meilleure série », version 93) (SurfaceGui,
      lignes `Row1`…`Row5`), bannière « 🏆 CLASSEMENTS » (`TitleBoard`) entre deux lauriers,
      fronton à gradins et couronne ; deux tours à bannière et étoile portant des **trophées géants** ; podium 1-2-3
      (or, argent, bronze) avec statues de chasseurs brandissant un grappin ; deux braseros (`Fire`). Les statues sont basses
      pour ne pas cacher les panneaux depuis la place. Testé à pied : parvis, marches, derrière les tours, retour à la place.
      **Panneaux branchés** (version 92) : tag `LeaderboardPanel` + attribut `Stat` (`coins`, `captures` ou `streak`) ;
      `LobbyService` les remplit toutes les 10 s avec les joueurs du serveur (même calcul que l'ancien tableau du camp,
      `DisplayName`, « 3.  — » si personne). Statue du 1er (`StatueGold`) : lumière qui pulse (tag `DecorPulseLight`) ;
      podium : volume invisible `ConfettiZone` (tag du même nom, attribut `Burst`) qui lance des confettis côté client.
    - **Bureau des missions fait** (version de place 92, `Shops.Hall_Missions`, `ShopId` = Missions, 154 parts, 1 lumière) :
      bord nord-est (X 26 à 66, face au sud), à la place de `Garden_NE` (copie dans `MapBackups.Garden_NE_v90`) ; les deux
      bancs devant sont gardés. Socle à gradins, soubassement en pierre et colombage, fenêtres, toit vert à gradins,
      enseigne « 📜 MISSIONS », porche à lanternes avec plaque « BIENTÔT », **tableau des missions** (parchemins épinglés),
      tour de guet avec drapeau et **boussole dont l'aiguille tourne** (`DecorSpin`) ; intérieur : table des cartes des
      6 îles, globe, carte murale, coffre, comptoir `MissionsCounter` avec Capitaine Ronce. Aucun système de missions.
      Battants de porte plaqués contre le mur (ouverts vers l'intérieur, ils coinçaient le personnage). Testé à pied :
      porche, porte, comptoir, table, globe, sortie. Parchemins du tableau écrits (idées de missions, décor seulement).
    - **Pavillon des événements fait** (version de place 93, `Shops.Hall_Events`, `ShopId` = Events, 151 parts, 1 lumière) :
      terrasse sud-est (X 67 à 101, Z 106 à 129.5, entre le portail du Désert et le pont de la Forêt), façade au nord.
      Chapiteau à rayures rouges et crème, toit à gradins, drapeau et étoile ; enseigne « 🎉 ÉVÉNEMENTS » à ampoules
      (`MarqueeLights`), rabats relevés, guirlandes de fanions, ballons qui flottent (`DecorSpin` sans rotation), panneau
      « Prochain événement : bientôt ! » ; intérieur : piste de cirque, gradins, scène à rideau, canons à confettis, cadeau,
      comptoir `EventsCounter` avec Mélodie. Aucun système d'événements. Testé à pied : parvis, entrée, piste, comptoir,
      gradins, sortie. Version 95 : piste qui tourne (`RingSpin`, étoile à 8 branches, `DecorSpin`) et lanceur de feux
      d'artifice au sommet (`FireworkLauncher`, toutes les 30 s).
    - **Archives du bestiaire faites** (version de place 95, `Shops.Hall_Bestiary`, `ShopId` = Bestiary, 208 parts,
      1 lumière) : terrasse sud-ouest (X −101 à −67, Z 106 à 129.5, en miroir du chapiteau), façade au nord. Musée en
      pierre claire : portique à colonnes de marbre (entrée dégagée de 11 studs), frise « 📖 BESTIAIRE », fronton à gradins
      avec une patte dorée, toit en dôme de cuivre à gradins, **livre géant ouvert qui tourne et flotte** au sommet
      (étincelles), deux statues de monstres en pierre ; intérieur (sol 0.9 plus haut, marche devant la porte) :
      bibliothèques, 4 vitrines à monstres miniatures, pupitre au **grand livre qui ouvre la fenêtre Bestiaire**
      (`ProximityPrompt`, attribut `LobbyAction` = Bestiary, géré par `LobbyController` ; le serveur l'ignore), comptoir
      `BestiaryCounter` avec Archiviste Plume. Testé à pied : parvis, portique, porte, vitrines, comptoir, bibliothèques,
      sortie.
    - **Boutique cosmétique, compléments** : mannequins des vitrines groupés (`VitrineMannequin1`…`4`, `DecorSpin`, vitesses
      différentes) ; ampoules de l'enseigne dans `Marquee` (tag `MarqueeLights`, attribut `Order` par ampoule, `Speed`) ;
      **cabine d'essayage** : présentoir `StylePreview` près de la cabine, point `PreviewPoint` (tag `StylePreview`) où le
      client affiche son grappin équipé avec chaque style de corde (couleur de corde, projectile, nom, rareté), un nouveau
      toutes les 3 s ou par l'invite locale « Style suivant ». Aperçu uniquement : rien n'est acheté ni équipé. Les styles à
      traînée (Or royal, Nébuleuse) ont une comète qui tourne autour du grappin.
    - **Atelier, compléments** : vérin de la presse animé (`PressPiston`, tag `DecorPiston` : `Stroke`, `Period`,
      `FlashTarget` = `PressCore` qui s'éclaire et crache des étincelles à chaque coup) ; grappin équipé du joueur couché
      sur l'enclume (`AnvilShowcase`, tag `EquippedGrappleShowcase`, `SpinSpeed` 0) ; gerbe d'étincelles sur l'enclume
      (`UpgradeSparkPoint`) quand le serveur envoie `ProgressEvent("Upgraded")`.
    - **Décor animé côté client** (`Controllers/HubDecorController`, aucun remote) :
      - tag `DecorSpin` : Model qui tourne autour de l'axe Y de son `WorldPivot` (`SpinSpeed` °/s) et flotte (`BobHeight`,
        `BobSpeed` tours/s). Pour un engrenage de façade, le Y du pivot pointe hors de la façade. Utilisé par : anneaux,
        cristal géant et cristal de l'autel de l'invocation, grappin géant et Fil du destin du magasin, engrenages de l'atelier ;
      - tag `SummonCircle` (anneau du cercle d'invocation, attribut `Radius`) : à l'approche, l'anneau pulse, une lumière
        locale s'allume et les étincelles de `SummonParticles` montent (coupées en effets réduits) ;
      - tag `GrappleDisplay` (grappins exposés, `DisplayGrapple`, `DisplayScale`, pivot = pied du grappin) : fiche de stats
        au niveau 1 à moins de 7 studs, en lecture seule ;
      - tag `EquippedGrappleShowcase` (vitrine gauche du magasin, `Scale`) : copie locale du grappin équipé (tags retirés),
        avec la fiche « Ton grappin » au niveau du joueur ; mise à jour quand `EquippedGrapple` / `GrappleLevel` changent ;
      - tags `DecorPiston` et `UpgradeSparkPoint` : voir « Atelier, compléments » ;
      - tags `MarqueeLights` (vague d'ampoules : 2 allumées, 2 éteintes) et `StylePreview` (aperçu des styles, invite
        `ProximityPrompt` créée côté client, jamais vue par le serveur) : voir « Boutique cosmétique, compléments » ;
      - tags `DecorPulseLight` (`MinBrightness`, `MaxBrightness`, `Period`) et `ConfettiZone` : voir le monument ;
      - tag `WavingNpc` (tous les PNJ en blocs) : le bras droit (`ArmR` + `HandR`) se lève et salue quand on approche
        (9 studs, une fois par passage) ; l'avant du PNJ est donné par le Decal de sa tête ; attribut `Greeting` = phrase
        affichée dans une bulle pendant le salut ;
      - tag `FireworkLauncher` (`Interval`, `Height`) : salve de 3 fusées locales, jusqu'à 300 studs, coupée en effets
        réduits ;
      - un Model peut arriver chez le client avant ses MeshParts : le contrôleur attend `game.Loaded` puis réessaie quand
        les pièces arrivent (sinon pivot et fiche sont calculés sur un modèle vide).
      - Parvis de l'invocation : deux bancs et un étal de cristaux (`Hall_Summoning.ForecourtDecor`).
    - **Superpositions et chemins** (versions de place 98 à 100, demande du porteur du projet du 20/12/2026) :
      - Relevé automatique de toute la map :
        - dessus **et dessous** des faces horizontales de toutes les pièces, y compris tournées et cylindres debout ;
        - faces verticales des pièces non tournées.
        Deux faces de couleur ou de matériau différents, à moins de 0,045 stud l'une de l'autre, qui se recouvrent et
        restent visibles : la plus petite pièce est agrandie pour dépasser de **0,05 stud** (un écart plus petit
        scintille encore de loin). Environ 200 corrections, dont :
        - Invocation : le sol intérieur (`InnerFloor`, au niveau de `PodiumTrim`) et les anneaux de runes ;
          les toits des bas-côtés (`AisleRoofL/R`) arrêtés contre le mur de la nef (leurs dessous étaient au même
          niveau) ; les chapiteaux rentrent de 0.2 dans le mur ;
        - Magasin : 4 poutres verticales (`TimberPost`) retirées, elles passaient au milieu des fenêtres de l'étage ;
          les festons de l'auvent rattachés à la toile ;
        - Atelier : 3 nervures (`Rib`) retirées, elles passaient au milieu des fenêtres de l'étage ;
        - fleurs des jardins, marches, poutres, socles des portiques des ponts.
        **Règles pour la suite : jamais moins de 0,05 stud entre deux faces parallèles qui se recouvrent (dessus,
        dessous et côtés) ; jamais de poutre ou de montant au milieu d'une fenêtre.**
      - Fiche de stats des grappins exposés : posée au-dessus du sommet du modèle (`SizeOffset`) et `AlwaysOnTop`.
      - **Réseau de chemins** (copie avant : `MapBackups.Paths_v95`) :
        - Plateau (dessus 8.6) : une allée de 8 de large par grand bâtiment, **dans l'axe de sa porte et de son
          tapis**, de la place jusqu'au bord du parvis (X ±74) : `WalkW_S2` / `WalkE_S2` (Z 28 à 36, + `WalkW_S2b` /
          `WalkE_S2b` jusqu'à la bande S3, sans recouvrir la bande S2), `NorthW_A` / `NorthE_A` (Z −37 à −29), avec des
          embranchements vers le monument des Classements et le bureau des Missions (`NorthW_B` / `NorthE_B`).
        - **Tous les chemins** (avenues, allées, terrasse, chemin nord) : même pierre que les avenues (Cobblestone
          `beaa87`) ; les parvis gardent la pierre de leur bâtiment.
        - Jardins latéraux (`Garden_E_S`, `Garden_W_S`, `Garden_E_N`, `Garden_W_N`) reculés de 4 studs vers l'avenue
          pour laisser la place aux allées.
        - Allées retirées : `WalkW_N2`, `WalkE_N2`, `WalkW_S` (elles menaient aux anciennes boutiques) et
          `WalkW_N1`, `WalkE_N1`, `WalkW_S1`, `WalkE_S1` (elles longeaient l'avenue derrière la haie, en double).
        - Jardin `Garden_W_S` remplacé par le reflet de `Garden_E_S` (copie : `MapBackups.Garden_W_S_v95`).
        - Terrasse (`TerracePaths`, segments tournés de 6 de large) : arc entre les 6 aires des portails,
          embranchements vers le Bestiaire, les Événements et les ponts du Volcan, du Désert, de la Glace et de la Forêt.
          Hauteurs : arcs à 12.65 / 12.70, embranchements à 12.75 / 12.80 (`Walk_Portals` 12.6, aires 12.8).
        - Testé à pied en Play : les quatre grands bâtiments (dont l'intérieur de l'Invocation), le monument, les
          Missions, l'escalier, les 6 aires de portail et les 4 ponts de la terrasse. Les lampadaires des angles de la
          place, la fontaine et les bancs de la place se contournent.
    - Copie avant la refonte : `ServerStorage.MapBackups.Map_v76_avant_style_reference` (tags retirés, en `_BackupTags`).
  - **Îles agrandies ×2.5 (version de place 117, 20/12/2026, demande du porteur du projet : « sol seul, décor intact »)** —
    testé via le MCP, à valider. Copie avant : `ServerStorage.MapBackups.Worlds_v_avant_x2_5`.
    - Sol (`Top`) : positions et tailles horizontales ×2.5, épaisseur gardée ; dessous (`Underside`) : ×2.5 dans les trois
      axes à partir de son sommet ; bords de la forêt (`Edge`) : positions ×2.5, seul l'axe le long du bord s'allonge.
    - Décor (`Relief`, `LandmarkBlock`, Arbre-mère) : taille intacte, éloigné du centre ×2.5 (réparti sur la surface).
    - 5 grandes îles : ~750 × 750, bord côté pont gardé ; ponts rallongés pour qu'elles ne se touchent pas (segments de 40
      recopiés de part et d'autre du belvédère, `IslandEnd` mis à jour ; `EntryPad` et `ReturnPortalSpot` suivent le bout
      du pont ; `Frame` et `Center` mis à jour). Longueurs : Désert et Volcan 700, Glace et Îles célestes 540, Dimension 570,
      Forêt 300 (inchangé). Écart minimal entre îles voisines : 63 à 77 studs.
    - Forêt : chaque île agrandie autour de son centre ; les ponts entre îles gardent leur longueur (déplacés, tournés de
      1 à 5°). Nouveaux centres locaux / rayons : Clairière (−3.9, 0) R 140 (bord côté hub inchangé), Ruines (212, −198.6)
      R 120, Bois sombre (223.6, 209.3) R 120, Arbre-mère (496, −2.3) R 187.5 (attributs `LocalCenter`, `CenterWorld`,
      `Radius` à jour).
    - Testé à pied en Play : boucle complète des 4 îles de la forêt, pont du Désert de bout en bout jusqu'à l'`EntryPad`.
  - **Hub agrandi ×2.5 (version de place 118, 20/12/2026, choix du porteur du projet : « sol ×2.5, bâtiments écartés »)**
    — testé via le MCP, à valider. Copie avant : `ServerStorage.MapBackups.Map_v117_avant_hub_x2_5`.
    - Origine (0, 0) = spawn. Sol (`Hub.Ground`, `Hub.Plaza` et ses motifs) : positions et tailles horizontales ×2.5
      (falaises `Ledge_*` : épaisseur de 3 gardée) ; `HubUnderside` ×2.5 dans les trois axes. Plateau X ±350, Z −155 à 150 ;
      terrasse Z 150 à 325 ; place Ø 275 ; avenues jusqu'à X ±350.
    - Taille intacte, éloignés du centre ×2.5 : bâtiments (`Shops`), arches des portails, monument-fontaine (0, 77.5),
      jardins, haies, bancs, lampadaires, arbres, poteaux. Spawn inchangé.
    - Chemins (`Hub.Paths`) : largeur gardée, rallongés entre leurs nouveaux bouts ; un bout posé sur un bâtiment, un portail,
      l'escalier, le balcon ou un pont suit cet objet (allées toujours dans l'axe des portes).
    - Déplacés d'un bloc : escalier des portails (+90 en Z, pied à Z 141), champ de bataille + repères `_Guides` + collines
      latérales (−93 en Z, balcon au bord nord à Z −155), arène des boss (+210 en X, chaussée à X 350), collines du sud
      (+195 en Z), chaque monde (île, pont, dalles) suit le départ de son pont (`HubEnd` ×2.5 ; Dimension : +210 en X avec
      l'arène). Départs des ponts : Forêt (275, 237.5), Désert (125, 325), Volcan (−125, 325), Glace (−275, 237.5),
      Îles célestes (−350, 0), Dimension (500, −30). Plus aucune île à moins de 150 studs d'une autre.
    - `LobbyConfig.HUB_AREA` (zone sûre) : X −365 à 510, Z −450 à 340.
    - Testé à pied en Play : les 8 bâtiments, escalier, terrasse, 6 esplanades de portail, départ des 4 ponts de la terrasse,
      Bestiaire, Événements, balcon et escalier de la voie 4, avenue est jusqu'à l'arène, pont des Îles célestes. Marche de
      2 studs (mesa 12.2 → plateforme 14.2) à l'entrée de l'arène des boss : il faut sauter (déjà le cas avant).
  - **Petite ville du hub (version de place 121, 20/12/2026)** — testée via le MCP, à valider. Choix du porteur du projet :
    bâtiments importants **autour de la place**, maisons **visitables**, « vie de la ville ». Copie avant le hub agrandi :
    `MapBackups.Map_v117_avant_hub_x2_5` ; état juste avant la ville = version de place 118 (historique des versions).
    - **Place** ramenée à R 80 (motifs compris), fontaine-monument en (0, 45), 12 lampadaires sur le bord (R 77, hors des
      rues), poteaux à flèches aux 4 sorties (R ~65).
    - **Anneau des 8 bâtiments**, façade (parvis compris) à R 84, tournés vers la place ; 4 rues cardinales laissées libres.
      Angles (0° = +X, 90° = +Z) : Cosmétique 21.5°, Événements 66°, Bestiaire 114°, Invocation 158.5°, Magasin de grappins
      202°, Classements 248.5°, Missions 290°, Atelier 338°. Bestiaire et Événements descendus de 4 (terrasse → plateau).
      Anciennes allées vers les bâtiments retirées (`ShopWalks`, `NorthPromenade`, `ToEvents`, `ToBestiary`).
    - **Rues** : avenues E / O de X ±80 à ±350, `Hub.Paths.TownStreets` (`Street_North` jusqu'à `Path_North`,
      `Street_South` jusqu'au pied de l'escalier) ; `Hub.Town.Streets` : 4 ruelles (X ±251 à ±259) vers les places et le
      chemin du nord (Z −125 à −117). Tout en pavés `beaa87`, dessus à 8.6, 0.05 d'écart entre deux pavages.
    - **`Hub.Town`** (~2 650 parts, ~27 lumières) : `Houses` = 22 maisons (`House_01`…`22`, attribut `TownHouse`), 18 × 14 ou
      16, 1 ou 2 étages, colombages, toit à deux pans, porte ouverte, intérieur au rez-de-chaussée (lit, armoire, cheminée,
      table, tapis, tonneau) ; 16 le long des avenues (X ±195, ±225, ±285, ±315, façade à Z ±14) et 6 au nord (X ±30, ±62,
      ±94, façade à Z −126). Générateur : fonction `house` des scripts MCP (non versionnée, à refaire en module si besoin).
      `Squares` : places pavées `c9b48f` de 60 × 44 en (±255, ±102) : « Place du puits » au sud (puits, 2 étals, chariot,
      massifs), « Place des artisans » au nord (arbre et massifs en croix, 2 étals, chariot), bancs, arbres, lampadaires.
      `Market` : 4 étals au pied de l'escalier des portails (X ±25, Z 114 / 132) + chariot. `NPCs` : 18 PNJ en blocs
      (copies recolorées, tag `WavingNpc`, `NpcName`, `Greeting`). `Lamps` : 32 lampadaires (un sur deux éclaire).
    - Testé à pied en Play : 4 maisons (entrée, intérieur, sortie), les 4 places, le chemin du nord, le marché et l'escalier,
      les parvis et l'intérieur des 8 bâtiments. Relevé des faces superposées : linteaux de porte corrigés.
  - **Le hub devient une île flottante + 2 îlots (version de place 123, 20/12/2026, choix du porteur du projet :
    « Hub + 2 îlots reliés »)** — testé via le MCP, à valider. Copie avant : `MapBackups.Map_v121_avant_ile_hub`.
    - `Hub.Ground` ne contient plus que `Island` (l'ancien sol rectangulaire, ses falaises `Ledge_*` et `HubUnderside`
      sont supprimés) : contour polaire arrondi et bruité autour de (0, 100) qui englobe tout le contenu (+7 de marge),
      bord forcé juste derrière les départs de ponts (Forêt, Désert, Volcan, Glace, Îles célestes) et des deux ponts des
      îlots. `Top` = bandes de 12 en Z (herbe 1 + roche jusqu'à Y 0.2), hauteur 12.2 pour Z ≥ 150 et les ailes
      (Z 125–150, |X| 150–275), 8.2 ailleurs ; `Edge` = mousse et lianes au bord ; `Underside` = 4 paliers de roche en
      cône renversé (jusqu'à Y ~−67) + 16 pointes. Emprise X ±360, Z −165 à 366 (les collines centrales du sud
      `HillS_*C` sont sur l'île ; `HillS_1W/1E/2W/2E` supprimées, elles gênaient les ponts du Désert et du Volcan).
    - **Îlot du champ de bataille** (`BattleArena.BattleIsland`, dessus à 0.2, sous les sols des voies) : champ de
      bataille, `_Guides` et collines latérales reculés de 70 en Z (balcon Z −225 à −241). **Îlot de l'arène des boss**
      (`BossArena.BossIsland`, dessus à 8.2) : arène reculée de 70 en X (chaussée X 420), monde Dimension aussi (+70,
      départ du pont (570, −30)).
    - `Hub.IsletBridges` : `Bridge_Battle` (X ±8, Z −155 à −225) et `Bridge_Boss` (Z ±9, X 350 à 420), tablier à 8.6,
      bordures, garde-corps, lanternes, arche dessous. `Path_North` corrigé (16 de large jusqu'à Z −155 ; il était passé à
      40 × 7 lors de l'agrandissement ×2.5).
    - Générateur : bibliothèque `_G.Isle` des scripts MCP (contour, bandes, dessous), non versionnée.
    - `LobbyConfig.HUB_AREA` : X −370 à 585, Z −530 à 375.
    - Testé à pied en Play : pont et escalier du champ de bataille, pont et mesa de l'arène, pont des Îles célestes,
      départ des 4 ponts de la terrasse, marché, escalier ; chute depuis le bord → retour au spawn.
  - **Monde Forêt enchantée : biome de 4 îles** (commencé le 20/12/2026, d'après l'image « arbre géant sur île flottante »
    du porteur du projet). Décisions : la grande île unique est remplacée par **4 îles moyennes reliées en boucle par des
    ponts** (forêt mystique, ruines) ; ambiance **crépuscule** sur les îles (violet, brume verte, local au client, coupé en
    effets réduits) ; **zone secrète dans le tronc de l'arbre** (salle creuse, entrée par la porte) ; avancement **par morceaux**
    (1 socles + ponts → 2 Arbre-mère → 3 décor des 3 autres îles → 4 vide : îlots, brume, ambiance).
    - **Morceau 1 fait** (version de place 105) : `Worlds/EnchantedForest/Island` (attribut `Frame` = repère du monde,
      +X local vers l'est, le pont du hub arrive en local (−150, 0)) contient `Isle_<Id>` (`Top`, `Underside`, `Edge` ;
      attributs `Label`, `Tier`, `TopY`, `LocalCenter`, `Radius`, `CenterWorld`) et `Bridges`. Centres locaux, rayon, dessus :
      `Clearing` Clairière des lucioles (débutante, entrée, EntryPad et portail de retour) (−95, 0) R 56 Y 12.2 ;
      `Ruins` Ruines moussues (intermédiaire) (5, −92) R 48 Y 18.2 ; `DarkWood` Bois sombre (avancée) (5, 92) R 48 Y 8.2 ;
      `MotherTree` Île de l'Arbre-mère (lieu remarquable) (145, 0) **R 75** Y 22.2 (agrandie à la demande du porteur
      du projet, version de place 106 ; paliers de roche plus épais, 7 pointes ; ses 2 ponts refaits, ~44 studs). Socles : herbe 2, terre 3, 4 paliers de roche
      en cône renversé, pointes, mousse qui déborde, racines qui pendent (495 parts). Ponts `Bridge_<De>_<Vers>` : planches
      de 8, marches de 1.5 × ≤ 0.6 au milieu, poutres, poteaux et cordes, piliers moussus, une lanterne allumée par pont
      (282 parts). `LandmarkBlock` déplacé sur l'Arbre-mère. Ancienne île : `MapBackups.EnchantedForest_Island_v100`.
      Testé à pied en Play : tour complet de la boucle (montées et descentes).
    - **Morceau 2 fait : l'Arbre-mère** (version de place 116, non testé à pied : vérification par le porteur du projet) :
      `Island/MotherTree` (525 parts, 7 lumières), base du tronc en local (158, 31.2, 0), porte vers −X local.
      `Mound` : butte en 3 terrasses (rayons 34 / 25 / 17, dessus 25.2 / 28.2 / 31.2). `Stairs` : 16 marches de 1.5
      (0.57 de haut) de 22.2 à 31.35, murets moussus, 2 autels-lanternes (`LanternShrine`) au pied. `Trunk` : base creuse
      18 × 12 × 18 (murs de 3) puis 9 segments qui rétrécissent, dérivent et tournent de 7° (sommet ~79), bosses d'écorce
      et mousse ; pièces nommées `Trunk` (obstacles des monstres). `Doorway` : porte 6 × 8, cadre de pierre en arc, rideau
      de lianes (sans collision). `SecretRoom` : sol moussu, cristaux lumineux, racines, champignons, rune
      `SecretSpawnPoint` (tag `SecretMonsterSpawn`, `WorldId`) pour le futur monstre Secret, et le volume
      `SecretZone_MotherTreeHollow` (11 × 10 × 11, repris du tronc provisoire). `Roots` : 7 racines qui descendent les
      terrasses (aucune côté porte). `Branches` + `Canopy` : 7 branches de 6 blocs en parasol, feuillages turquoise et
      violets, dessous lumineux orange (`LeafGlow`, Neon), lianes. `HangingLanterns` : 7 lanternes à chaînes (3 éclairent).
      `GlowMushrooms` : champignons lumineux posés par lancer de rayon sur les terrasses.
      `LandmarkBlock` supprimé ; tronc provisoire supprimé (copie `MapBackups.TrunkPlaceholder_v106`).
      Suggestions intégrées : **palier** au milieu des 24 marches du pont Bois sombre → Arbre-mère (4 studs, 2 bancs
      `Seat`, lanterne sur poteau, pile de pierre) ; **pancartes** `BridgeSign` aux deux bouts de chaque pont (nom de l'île
      de destination + difficulté ★, `SurfaceGui`). Superpositions relevées et corrigées (piliers des ponts prolongés sous les
      planches, coulures de mousse entrées dans l'herbe, racines, linteau, feuillages) ; restent 2 cas anciens sur le pont du
      hub (`Belvedere/Border` / `Stringer`, `GatePillar` / socle).
      **Agrandi ×3.3 le 20/12/2026** (demande du porteur du projet : « 60 % de la surface de l'île, plus vers le fond ») —
      non testé à pied, vérification par le porteur du projet. État avant : version de place 125 (historique des versions).
      `Model:ScaleTo(3.3)` autour de la base du tronc, puis remonté pour que la butte repose sur le sol (22.2) ; base en
      local (572.5, 51.9, −2.3), au plus à l'est tant que la butte (rayon 112) reste sur l'herbe. Emprise ~305 × 254 × 289
      (île : ~395 de large). Terrasses : dessus 32.1 / 42.0 / 51.9 (plateau du tronc), rayons ~112 / 83 / 56. Porte
      ~20 × 26, salle creuse ~40 de côté, volume `SecretZone` agrandi avec elle. **`Stairs` refait à taille de joueur** :
      3 volées de 17 marches (1.5 × 0.59), 14 de large, une par terrasse, posées d'après les bords réels mesurés par
      raycast ; autels-lanternes au pied (x 426). Seuil de la porte ramené à 0.3 au-dessus du plateau. Lumières : portée
      ×2.4 (max 60). Attributs de `MotherTree` : `LocalBase` (plateau) et `Scale` = 3.3. Relevé des superpositions : 0 cas.
      **Sous-sol secret (version de place 128, 20/12/2026, demande du porteur du projet)** — testé à pied via le MCP.
      Le creux du tronc devient un hall (`MotherTree/TrunkHall` : sol, cristaux, racines, garde-corps de la trémie, 4 runes
      violettes `HintRune` qui mènent de la porte à l'escalier). Salle creusée dans la butte sous le tronc
      (`MotherTree/SecretRoom`, 40 × 16 × 40, local x 554–594, z −27.6–12.4, sol à 32.5, plafond à 48) : la butte est
      découpée en blocs autour du vide (aucune pièce à l'intérieur). `SecretStairs` : trémie dans le sol du hall
      (x 560–586, z −27.6 à −20.6), volée 1 (17 marches suspendues vers +X, 52.56 → 42.5), palier sur deux piliers, volée 2
      (16 marches vers −X jusqu'au sol), garde-corps ; marches de 1.5 × 0.59, 6.6 de large. Salle : parement de pierre
      (`Lining`), autel à gradins au cristal lumineux, rune `SecretSpawnPoint` devant l'autel, 3 piliers moussus, cristaux,
      mare lumineuse, racines pendantes, champignons. Le volume `SecretZone_MotherTreeHollow` (38 × 13 × 24) couvre la salle
      hors du pied de l'escalier : la découverte se fait **en bas**, plus dans le hall. Testé : porte → hall → volée 1 →
      palier → volée 2 → autel, découverte de `MotherTreeHollow` + 500 pièces. L'outil de navigation du MCP ne trouve pas de
      chemin dans la salle (plafond) : `Humanoid:MoveTo` y marche.
      **Sous-sol baissé et agrandi de 50 % (version de place 132, 20/12/2026, demande du porteur du projet)** — testé à
      pied via le MCP avec l'avatar max (île → escalier extérieur → porte → 4 volées → autel, découverte + 500 pièces), à valider. Salle 60 × 24 × 60 : local x 544.1–604.1,
      z −37.6–22.4, **sol à 17** (15.5 plus bas, 5 sous le sol de l'île : la butte, le `Top` et l'`Underside` de
      l'île sont découpés autour du vide), plafond à 41. Puits de l'escalier sous le hall : x 554.1–594.1, z −27.6 à −12.6,
      de 41 au sol du hall (parois `ShaftWall*`). `SecretStairs` en zigzag, couloirs de 6.6 séparés par des murs pleins
      (`StairWall`, garde-corps) : volée 1 (17 marches, hall 52.56 → palier 1 à 42.5, vers +X, z −27.3 à −20.8), volée A
      (16, → palier 2 à 33, vers −X), volée B (16, → palier 3 à 23.5, vers +X), volée C (10, → sol, vers −X, pied à
      x 569) ; marches de 1.5 × ≤ 0.6, piliers sous les paliers, poutres, 3 lanternes murales. Hauteur libre ≥ 7.5
      partout (paliers 2 et 3 sous le plafond : 8.0). Parement : dalles du sol, murs en rangées, plafond à poutres
      (aucune au-dessus de l'escalier). Décor ×1.5 dans la partie sud : autel (cristal, lumière 55), rune
      `SecretSpawnPoint` 12 × 12, 4 piliers moussus, 5 grappes de cristaux, mare, racines, champignons. Volume secret
      58 × 13 × 19 au sud (z 3–22) : la découverte se fait en arrivant vers l'autel. Deux racines de l'arbre remontées de
      2.5 (elles entraient dans le haut du puits). Attributs de `SecretRoom` : `Size`, `FloorY`.
    - **Gameplay de la Forêt, étape 1 (« fonctionnel avant l'esthétique », 20/12/2026) — testée via le MCP, à valider** : `ZoneConfig.world`
      (dossier du monde + une entrée par île : monstres et nombre max ; positions **jamais recopiées**) ; `World/WorldAreas`
      lit les `Isle_<Id>` (`CenterWorld`, `Label`, `Tier`) et mesure au démarrage le rayon marchable du `Top` par raycasts
      (marge de 4). `MonsterService` travaille par **aires** : rectangle par zone (ancienne map) ou disque par île
      (nouvelle map) ; les monstres n'en sortent pas (ni ponts ni vide). Seul **Falotin** vit sur la Clairière
      (6 max) en attendant les nouveaux monstres de la forêt. Menu 🧪 Test : « Afficher / masquer les aires des monstres »
      (disques roses, `Workspace._DebugSpawnAreas`) et « Aller sur une île » (téléportation au centre d'une île).
      Les paliers de roche sous les îles s'appellent `Rock` : seule une pièce qui dépasse du sol d'une île compte comme
      obstacle (sinon toute l'île est « bloquée »). Vérifié via le MCP en Play : 6 Falotin, 90 s sans sortir de l'herbe,
      captures complètes (pièces, bestiaire), apparition par le menu Test, zone sûre du hub intacte.
    - **Étape 5, entrée et sortie du monde (20/12/2026) — testée via le MCP, à valider** : `LobbyService.setupWorldPortals`
      (nouvelle map) pose, pour chaque monde décrit par `ZoneConfig.world` (attribut `WorldId` = `world.folder`), une invite
      « Voyager » sur la membrane de son arche (tag `PortalMembrane`, sur un Attachment `PortalPromptAnchor` à 3 studs du sol :
      le centre de la membrane est trop haut pour la portée de 11) et une invite « Retour au hub » sur son `WorldReturnPortal`.
      Arrivée : dessus de la dalle `WorldEntry`, regard vers l'attribut `Center` du monde ; retour : spawn du hub. Les arches
      des mondes non décrits restent sans invite. Mêmes garde-fous que le camp (distance revérifiée, pas pendant une capture,
      délai entre deux voyages, `allowTeleport`). L'invite porte elle-même `ZoneId` (lu par `onPromptTriggered`).
      Testé en Play : marche jusqu'à l'arche, voyage, arrivée sur EntryPad, retour au spawn, aucune erreur.
    - **Étape 6, chute dans le vide (20/12/2026) — testée via le MCP, à valider** : `LobbyService` retient le dernier monde
      visité (`lastWorld`, emprise = boîte orientée du modèle `Island`, remis à zéro dans le hub). Sous `VOID_RESCUE_Y` (−45,
      vérifié à chaque frame) : retour sur la dalle d'entrée de ce monde, sinon au spawn du hub, avec une notification.
      **`Workspace.FallenPartsDestroyHeight` passe de −80 à −300** (`default.project.json`) : le client simule son personnage
      et le détruirait sous −80 avant de recevoir le sauvetage (descendu à −72 en Studio, sans latence). Ancienne map : on
      tombe plus longtemps avant de réapparaître au camp. Portail de retour : repère provisoire (texte « ↩ Retour au hub »
      visible jusqu'à 150 studs, lumière). Testé : chute de la Clairière → EntryPad, chute du hub → spawn, même personnage.
    - **Étape 9, zone secrète (20/12/2026) — testée via le MCP, à valider** : `ZoneConfig.world.secrets` (id unique, nom,
      récompense) + volume invisible posé dans la map (tag `SecretZone`, attributs `WorldId`, `SecretId`, sans collision ni
      requête). `SecretService` (aucun remote) vérifie toutes les 0,5 s si un personnage est dans un volume : première
      entrée = `PlayerData.secretsFound[id] = os.time()` (champ ajouté, complété par `reconcile`, pas de migration),
      récompense en pièces, `ProgressEvent("SecretFound", nom, récompense)` -> notification. Signale au démarrage un volume
      sans définition ou une définition sans volume. **Cœur de l'Arbre-mère** (`MotherTreeHollow`, 500 pièces) :
      volume `SecretZone_MotherTreeHollow` dans la salle creuse de l'Arbre-mère (`Island/MotherTree/SecretRoom`, voir
      morceau 2 ; le tronc provisoire qui le portait est supprimé).
      « Aller sur une île » (menu Test) cherche un point libre (version de place 133) : sol de l'île (pas la butte), place pour
      un avatar max (4 × 7 × 4), d'abord à mi-rayon côté hub puis en tournant autour du centre à 5 distances.
      `WorldAreas` : un trou du sol recouvert par le décor de l'île (moins de 40 studs au-dessus, ex. le sous-sol sous la
      butte) ne compte plus comme le bord dans la mesure du rayon (sinon l'Arbre-mère tombait à ~40 de rayon). Testé : profil neuf, entrée
      par la porte -> découverte + 500 pièces ; ressortir et rentrer -> rien de plus.
  - **`MapBackups` n'est plus dans la place (20/12/2026, version de place 125)** : exporté dans
    `assets/map-backups/MapBackups_v123.rbxm` (11 copies, 27 896 instances, vérifié avec Lune), puis supprimé de
    `ServerStorage` (il pesait plus de deux fois la map). Toutes les mentions `ServerStorage.MapBackups.<Copie>` de ce
    fichier désignent maintenant une copie de ce `.rbxm` (Studio : clic droit sur `ServerStorage` > Insérer depuis un
    fichier, puis ne garder que la copie voulue). Nouvelle copie de secours : l'enregistrer directement en `.rbxm` dans
    `assets/map-backups/`, sans la garder dans la place.
  - Les copies de `MapBackups` n'ont plus de tags (gardés dans l'attribut `_BackupTags`) : sinon les futurs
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
- **Mondes** : îles 300 × 300 (~750 × 750 depuis la version de place 117) autour du hub, reliées par des ponts (voir plus haut ; remplace « 400 × 400 à X ±5 000 ») ;
  entrée + portail de retour, zones débutante / intermédiaire / avancée, zone secrète, lieu remarquable ; forme propre à chaque monde.
- **Avatar de référence (20/12/2026, demande du porteur du projet)** : ne jamais dimensionner ni valider la map d'après
  l'avatar du porteur du projet (plus petit que la moyenne : 5.97 de haut mais HipHeight 1.32, il monte moins bien les
  marches). Référence = **R15 standard à l'échelle maximale** (HeightScale 1.05, BodyType 1, Proportion 1 :
  3.82 × 6.34, HipHeight 2.77). Règles : hauteur libre **≥ 7.5** sur tout passage (jamais < 6.8), largeur ≥ 5, enseignes
  et panneaux suspendus au-dessus d'un passage à ≥ 7.5 du sol. Tests à pied via le MCP : appliquer d'abord au personnage
  une `HumanoidDescription` avec ces échelles (`Humanoid:ApplyDescription`, côté serveur).
  - **Relevé automatique (version de place 129)** : grille de 2 studs sur toute la map, sols par raycast (plusieurs
    étages), hauteur libre au-dessus, test d'une boîte 3.9 × 6.6 (avatar max) contre 2.6 × 5.8 (petit avatar), puis
    parcours des sols atteignables à pied depuis les spawns et les `EntryPad` (marche ≤ 1.2, chute ≤ 10, mur testé
    entre deux points). Corrigé : portiques des 6 ponts (linteau, enseignes et gemmes +1.8, piliers allongés : 6.5 → 8.3
    de hauteur libre), chapiteau des Événements (tout le haut +2 : entrée 6.2 → 8.2), porte du Bestiaire (arc remonté au
    haut du mur, `FrontWallTop` retiré : 5.8 → 7.4), feuillages des 4 arbres du hub et des 10 arbres des places +2
    (troncs allongés), planches et flèches des 4 poteaux indicateurs à ≥ 7.6 du sol, terre de la butte de l'Arbre-mère
    élargie sous l'herbe. Testé à pied avec l'avatar max : porte du Bestiaire, chapiteau, portique du Désert, sous-sol
    secret de l'Arbre-mère. Restent (sans gêne en jeu normal) : dessous des voies du champ de bataille (seulement après
    une chute), dessous du pont du champ de bataille (6.4), lits des maisons, quelques surplombs de collines dans les
    mondes et recoins entre poteaux, garde-corps et pancartes.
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
    │   │   ├── WorldAreas.luau         # Îles d'un monde de la nouvelle map (lues et mesurées dans Workspace.Map)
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
    │       ├── SecretService.luau      # Zones secrètes des mondes (découverte, récompense)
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
    │   │   ├── MonsterVisualsController.luau # Animations procédurales, noms, effet de téléportation
    │   │   └── HubDecorController.luau # Décor animé de la map (rotation, cercle d'invocation, stats, vitrine)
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
