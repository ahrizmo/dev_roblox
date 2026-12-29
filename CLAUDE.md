# CLAUDE.md — dev_roblox

Document de référence pour toutes les sessions de développement de ce jeu Roblox.
**À tenir à jour** dès que l'architecture, les outils ou les conventions changent.

Langue de travail : **français** (code et identifiants en anglais, commentaires en français).
**Tout texte vu par un joueur est écrit en anglais** (interface, noms, messages, panneaux de la map) : voir « Jeu en anglais ».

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
- **Économie** : monnaie gagnée par les captures ; œufs de familiers gratuits par les captures (doublons → lien, pity transparent) ;
  gacha Premium en Robux distinct, surtout cosmétique, **sans avantage décisif** sur les joueurs gratuits
  (deux exceptions, décidées par le porteur : les monstres payants et les Game Passes x2 pièces / x2 EXP).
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
| 10 | Interface, finitions, sons, optimisation mobile | **En cours** : options, effets réduits, interface mobile, écran de chargement, menu Test, contournement des obstacles, traînées validés (19/12/2026) ; sons refaits le 23/12/2026 et musique par zone (24/12/2026), à valider |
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
- Visée : **clic sur la cible** (PC), **viseur + bouton LANCER** ou toucher la cible (tactile, voir ci-dessous), R2 = centre de l'écran (manette).
- Trajectoire **en ligne droite**.
- Le client affiche le tir immédiatement (prédiction) ; le serveur valide et annonce accroche / raté à tous.
- Cibles : tout `Model` tagué `Grabbable` avec un `PrimaryPart` (mannequins de `TestTargetService` en attendant l'étape 4).
- Une cible ne peut être accrochée que par **un seul joueur à la fois**.
- Retour visuel (PC) : cible survolée entourée en vert si à portée, en rouge + « Hors de portée » sinon.
  Barre de recharge près du curseur. Code : `UI/GrappleHud`.
- **Visée tactile, viseur « Griffes »** (23/12/2026, style choisi par le porteur) — testée en Play (1 joueur, MCP, téléphone simulé), **à valider
  par le porteur** : `UI/TouchReticle`, actif si `PreferredInput` = Touch (tablettes comprises), grappin en main, hors capture et
  fenêtre ouverte. Griffes blanches ouvertes ; fermées et vertes = cible accrochable ; rouges + croix = trop loin ou verrouillée ; anneau = recharge.
  - Viseur à 38 % de la hauteur (le personnage cache le centre). **Assistance** (`Modules/AimAssist`, pur, testé) : monstre à moins de 12 % du
    petit côté de l'écran, à portée exacte, sans obstacle depuis le personnage ET la caméra, libre, non verrouillé. Réglages :
    `GrappleConfig.TOUCH_AIM`. Le client propose, `GrappleService` valide comme avant (serveur inchangé). PC et manette : aucune assistance.
  - **Piège** : `TouchTapInWorld` donne déjà des pixels du viewport : `ViewportPointToRay`, jamais `ScreenPointToRay` (visait 58 px sous le doigt).
    Un `ScreenGui` aligné sur la caméra est en `DeviceSafeInsets`.
  - Non testé : vrai téléphone, rendu 3D à l'écran (fenêtre de Studio réduite), plusieurs joueurs, manette.

### Choix de conception de l'étape 3 (mini-jeu de capture)
- Accroche -> `CaptureService.begin()`. Le joueur est **immobilisé** (`IsCapturing`, vitesse 0 via SprintService)
  et la cible **s'immobilise** (attribut `IsHooked` écrit par le serveur).
- **Simulation 100 % serveur** : le client n'envoie que ses intentions (`CaptureInput` : `"Click"` ou
  `"Qte", promptId, keyIndex`) ; le serveur calcule la jauge, tire les touches, vérifie les délais et décide
  capture / fuite. État envoyé au joueur 15×/s (`CaptureSnapshot`, non fiable).
- Phase **Reel** : chaque clic remplit la jauge (`CLICK_GAIN × clickPower`), le monstre la vide en continu.
  Clics comptés plafonnés à 7/s (anti auto-clicker, et pour que le grappin compte plus que la vitesse de clic).
- Phase **QTE** (résistance, toutes les `reelDuration` s) : **la jauge et le chrono sont en pause**. Une série de
  touches apparaît une par une (bulle + cercle qui se referme) : Q/E/R/F au clavier, X/Y/B/R1 à la manette,
  toucher la bulle en tactile. Bonne touche à temps = petit bonus ; trop lent ou mauvaise touche = pénalité.
  Le serveur accorde `QTE_LATENCY_GRACE` (0,25 s) de plus pour la latence. Grappin : fenêtre × `fillSpeed`,
  pénalité ÷ `pullPower`. Nombre de touches différentes selon la rareté (`keyCount` : 2 pour Commun, 4 pour Légendaire+).
  **Touche qui disparaissait** (29/12/2026, retours de joueurs ; testé en Play, 1 joueur, MCP, PC, **à valider par le porteur en jeu publié**) :
  un `CaptureSnapshot` (non fiable, sans ordre garanti) envoyé avant la touche pouvait arriver après et l'effacer. Tout message de capture porte
  maintenant un numéro `seq` ; `Modules/MessageOrder` (pur, testé) écarte les états périmés, à utiliser pour tout `UnreliableRemoteEvent` qui
  accompagne un message fiable. Délai serveur = 0,25 s + ping du joueur (0,4 s au plus, `CaptureLogic.latencyGrace`). Le cercle s'arrête dès la
  réponse, sans attendre le serveur (sur PC, la bulle ne se clique pas à la souris : choix du porteur) ; au doigt, la bulle répond dès que le doigt se pose. Non testé : vraie connexion lente, vrai téléphone.
  **Première touche de chaque QTE** (résistance et final) : 0,3 s de plus (29/12/2026, demande du porteur ; `QTE_FIRST_PROMPT_BONUS`,
  `CaptureLogic.promptWindow`, commun au serveur et à `economy_sim`).
  **QTE déjà fini à l'affichage** (29/12/2026, signalé par le porteur ; testé en Play, 1 joueur, MCP, PC, faux messages du serveur et gel d'image de 1,5 s, **à valider en jeu publié**) :
  le délai court à partir de l'affichage. Le cercle est piloté image par image (`Modules/PromptTimer`, pur, testé), jamais par un tween (il saute à la fin si l'image se fige) ; le client
  envoie alors `CaptureInput` `"QteShown", promptId`. Sans ce message, le serveur attend 2 s de plus (`QTE_SHOW_WAIT`) ; il ne peut que raccourcir le délai (`CaptureLogic.shownDeadline`).
  Non testé : vraie capture, vrai téléphone, vraie connexion lente.
  **Combo** : QTE sans aucune erreur = bonus `PERFECT_BONUS` + « PARFAIT ! ». Touche ratée = vibration manette.
- **QTE final** : à l'instant où la jauge est pleine (clic, touche réussie ou combo), un dernier QTE (`finalPrompts`
  touches) démarre **immédiatement**, première touche sans pause, quitte à interrompre un QTE de résistance. Au plus `finalAllowedMisses` erreurs = capturé ; sinon la jauge retombe à `FINAL_FAIL_GAUGE` (0,5).
  La capture n'est **jamais** validée sans ce QTE final.
- Fuite : jauge vide ou temps écoulé (le chrono ne tourne qu'en phase Reel). Difficulté par rareté : `CaptureConfig.DIFFICULTIES`
  (adoucie le 19/12/2026, puis **nettement durcie le 22/12/2026** à la demande du porteur du projet, testé en Play (1 joueur, MCP), **à valider par le porteur**).
  Avant, ~10 clics suffisaient et la jauge était pleine avant le premier QTE. Règle voulue : **les autres grappins doivent
  être utiles** (voir « Un grappin par zone »). Forêt, grappin de départ niv. 1, joueur moyen simulé à 6 clics/s :
  Épique 100 %, Légendaire ~40 %, Mythique et Secret 0 %.
- **Série** : captures réussies d'affilée comptées par le serveur (remise à zéro sur une fuite, pas sur une annulation),
  affichées dans le panneau et le bandeau. Le bonus de monnaie viendra à l'étape 5.
- **Tutoriel** : bulles d'aide à la première capture et au premier QTE de chaque session (à mémoriser dans la
  sauvegarde à l'étape 5).
- **Réglage en direct (Studio uniquement)** : bouton « ⚙ Réglages » à droite du bouton Test ; `DebugTuningService` ignore
  tout hors de Studio (`RunService:IsStudio()`). Rien n'est sauvegardé : reporter les valeurs dans `CaptureConfig`.
- **Sons** (refaits le 23/12/2026 ; joués en Play via le MCP, jamais écoutés par l'assistant, **à valider à l'oreille par le porteur**) :
  - 19 sons du Creator Store, comptes officiels Roblox, ProSoundEffects et APMOfficial seulement (les autres republient des sons
    d'autres jeux). Recherche : `AssetService:SearchAudio` ; niveau : `AudioPlayer:GetWaveformAsync` (volume > 1 = enregistrement faible).
  - 10 sons du champ de bataille fournis par le porteur (`assets/sounds/*.mp3`) : annonce de boss, début de vague, pose, base améliorée /
    touchée / détruite, mort d'un slime, impact, lasers (frappes `Beam` et `Orb`). Publiés sur son compte (Open Cloud) ; tous déclenchés en Play (Campagne, vague 1). Non testé : Infini, mobile.
  - `SoundPlayer.play(nom, BasePart | Vector3)` : point fixe pour un son qui doit survivre à l'ennemi ; `cooldown` et `pitch` pour les sons répétés ;
    `start` saute un silence de début. Mort d'un slime : seulement s'il est tué (attribut `Hp` mis à 0
    par `EnemyRuntime.sweep`, retrait 0,1 s plus tard : un attribut écrit juste avant `Destroy` n'est jamais répliqué).
  - **Une musique par zone** (24/12/2026, demande du porteur ; testée en Play, 1 joueur, MCP, **à valider à l'oreille**) : `SoundConfig.MUSIC.THEMES`
    (clé = « Hub » ou dossier du monde, un test Lune exige un thème par monde). Hub et bases : « Tiny Ripples In The River » (choix du porteur) ; les six
    autres, choisis par l'assistant sur titre et niveau mesuré : The Enchanted Forest, Sahara, The Frozen Landscape, Volcano, Above the Clouds,
    Otherworldly Visions (tous APM). `SkyController` appelle `SoundPlayer.setMusicTheme` : fondu enchaîné, reprise au même endroit au retour, 25 s de
    silence entre deux passages. Parcours : musique du hub. Non testé : mobile, plusieurs joueurs.
    **Emprise d'un monde** (24/12/2026, `Modules/WorldShape`, pur, testé) : ses îles (`CenterWorld`, `Radius`) et tout l'espace entre elles.
    Avant, le ciel et la musique du hub revenaient sur les escaliers et dans la grotte des Montagnes glacées. Un îlot écarté porte
    aussi ces deux attributs. Vérifié en Play sur 8 points (téléportation) ; **à valider par le porteur**.
    Piège : `Sound:Play()` repart de la dernière `TimePosition` fixée par un script. `SearchAudio` : `AudioSubType` = SoundEffect pour les bruitages.
  - **Musiques de combat** (24/12/2026, demande du porteur ; vraies vagues 1 et 2 en Play, 1 joueur, MCP, **à valider à l'oreille**) : `SoundConfig.MUSIC.BATTLE`,
    en boucle : vague « War Drums Of The North », boss « Final Destruction » (APM). Choix : `BattleLogic.musicFor` (pur, testé). En Campagne le boss sort dans les
    premières secondes : sa musique attend qu'il soit seul, sauf aux vagues 20, 40… ; en Infini, dès son arrivée. À plus de 220 studs de sa
    base, la musique de la zone revient. **Capture** : musique à 40 % (`captureVolume`, `SoundPlayer.setCapturing`).
    Non testé : Infini, vague 20, défaite, vraie capture (attribut posé à la main), mobile, plusieurs joueurs.
  - **26 bruitages de plus** (24/12/2026, demande du porteur ; Creator Store, mêmes comptes ; déclenchés en Play, 1 joueur, MCP, **à valider à l'oreille**) :
    combat (gobelin, boss, ennemi sans modèle animé, explosion, bouclier brisé, vague ou boss gagné), exploration (tir raté, fuites, téléportation,
    monstre muté / Mythique / Secret à moins de 80 studs, une fois par monstre), parcours (champignon, dalle, geyser, lave, vent, checkpoint, arrivée),
    confort (voyage, achat, déblocage, refus, objectif, monture).
    Message avec bruitage : 3e argument de `ProgressEvent "Notice"` (nom de `SoundConfig`, ex. `"Denied"` pour tout refus) ; `"Traveled"` = portail ou base.
    Non testé : vrai combat, vraie fuite, vrai portail (événements simulés), mobile, plusieurs joueurs. Pas de course : sons par défaut de Roblox.
  - **Une ambiance par monde** (24/12/2026, demande du porteur ; testée en Play, 1 joueur, MCP, **à valider à l'oreille**) : `SoundConfig.AMBIENCES`
    (un test Lune en exige une par monde), jouée par `Effects/AmbiencePlayer` : fond en boucle et / ou bruits isolés (oiseaux, rafales, bulles, carillons)
    placés au hasard autour de la caméra. Suit le volume des **effets**, 40 % en capture. Rien au hub, aux bases ni sur les parcours. La Forêt n'a pas de
    fond : aucun son long de forêt chez les comptes officiels. Plus 4 bruitages : `CaptureStruggle` (QTE final raté), `Discovery` (nouvelle espèce),
    `Defeat`. Événements simulés ; non testé : vraie capture, vraie défaite, mobile.
    Manquent encore : capacités des ennemis, arrivée du boss, cris par espèce.
  - **Retours du porteur** (24/12/2026, **à valider à l'oreille**) : plus de son à bout de souffle ni à la chute dans le vide (ne pas les remettre) ;
    téléportation du joueur = tintement doux (`PortalTravel`) ; nouvelle capture réussie (`CaptureSuccess`) ; retour du grappin raté à 0,3 au lieu de 0,7 ;
    `DragonRoar` pour les monstres Secret pendant la capture (scène et QTE final raté), les autres gardent `CaptureStruggle`. `MonsterRoar` supprimé : plus aucun rugissement à la fuite (les 21 monstres concernés).
    Capture perdue : sifflet jusqu'à Épique, impact grave `CaptureEscapeGrand` dès Légendaire.
    Pièges : `SearchAudio` limite à ~10 s sans `MaxDuration` et classe les sons longs en `Music` ; `GetWaveformAsync` rend des échantillons signés (en demander ~4 000).
  - Mode Infini : plus de bruit de pièces à chaque versement (toutes les 3 s), le texte « +X » reste (27/12/2026, demande du porteur ; **pas testé en Play**) :
    argument `silent` de `CurrencyService.add` et `BattleNet.grant`.
  - 24/12/2026 (demande du porteur) : sons de QTE et de fuite divisés par deux, touche réussie à hauteur variable. À valider à l'oreille.
- **Après une capture réussie seulement**, le monstre est attiré : une copie locale rétrécit et file le long de la
  corde jusqu'au grappin (`Reeled`), puis la cible disparaît. Les mannequins réapparaissent après 4 s.
- Commandes (phase Reel) : clic gauche (PC), bouton **TIRER** (mobile / tablette), R2 (manette). Pas d'Espace (saut).
- `CaptureService.Captured` (Signal serveur : joueur, cible, série) : point d'accroche pour la réapparition (étape 4) et les récompenses (étape 5).

### Choix de conception de l'étape 4 (monstres)
- **6 monstres originaux** dans la Forêt enchantée (un par rareté, Commun à Mythique ; le Secret viendra plus tard) :
  Mousselin, Glandouille, Lucioline, Champignard, Cerfeuillu, Sylvaure. Tout est dans `MonsterConfig`.
  *Remplacés le 21/12/2026 par la faune voxel (voir « Faune voxel de la Forêt enchantée ») ; Glandouille, le dernier, a été retiré le 22/12/2026.*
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
  au démarrage (`Modules/SpawnLogic` pour le bestiaire).
- **Zone** (`ZoneConfig`) : sol + décor généré (`World/ZoneBuilder`, graine fixe) : arbres (bloquent la ligne de vue),
  champignons lumineux, rochers. Provisoire, une vraie map Studio pourra le remplacer.
- Les mannequins de test sont désactivés (`TestTargetService` : `ENABLED = false`).
- Mouvement : le serveur fait `PivotTo` chaque frame pour les monstres qui bougent (simple, OK pour ~8 monstres par
  zone). Si la charge réseau devient un problème : envoyer des cibles de déplacement et interpoler côté client.

### Choix de conception de l'étape 5 (monnaie, récompenses, sauvegarde)
- **Monnaie** : « Pièces » (`EconomyConfig`). Gain par capture selon la rareté (10 à 1 500) + **bonus de série** (+5 % par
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
  une seule fois par zone. Les chances d'apparition n'y sont plus affichées (27/12/2026).
- **Zones** : `DesertMystery` (4 monstres en Parts à l'origine, remplacés le 22/12/2026 ; modèles Blender
  à faire), déblocage définitif pour 500 pièces + 15 captures (depuis : 1 500 pièces + vague 15 de Campagne) via un panneau (ProximityPrompt, traité côté serveur).
  Zone verrouillée : barrière ForceField (`CanQuery = false`), rendue traversable localement une fois débloquée ;
  le serveur renvoie dehors toute personne entrée sans droit et refuse d'accrocher un monstre d'une zone verrouillée.
- Interface : menu dépliable à gauche (`MenuController`, `UI/SideMenu` depuis le 22/12/2026), fenêtres construites en code (`UI/Window`,
  `UI/GrapplesPanel`, `UI/BestiaryPanel`), notifications (`Window.toast`). Remotes : `ProgressUpdated` (état complet
  par section), `ProgressEvent` (notifications).

### Choix de conception de l'étape 7 (gacha gratuit)
- *Paiement remplacé le 26/12/2026 : voir « Œufs : captures ou Étoiles ».* À l'origine, payé en pièces (300 le tirage, 2 700 les 10) + **1 tirage gratuit par jour** (vrai délai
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
- **Retour aux anciennes sauvegardes** (28/12/2026, demande du porteur) : `DataService` relit `PlayerData_v1`. La remise à zéro du 27/12/2026 (`PlayerData_v2`) n'est plus lue, ni supprimée :
  ce qui y a été gagné n'est pas repris. Classements remis en `_v1` aussi (`LeaderboardConfig`). Effectif à la publication, une fois tous les serveurs redémarrés. **Pas testé en jeu publié.**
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

- **Trois corrections après l'audit** (27/12/2026) — tests Lune OK, **pas encore testées en Play** :
  - **Téléportation** : `SecurityService.allowTeleport(joueur, destination)` ; la position suivante doit être proche de la destination, et un nouveau personnage près d'un
    `SpawnLocation` actif (60 studs). Avant, un tricheur pouvait aller n'importe où juste après le bouton Hub ou une réapparition. Règles : `Modules/MoveGuard` (pur, testé).
    Toute téléportation du serveur doit donner sa vraie destination, sinon le joueur est ramené en arrière.
  - **Retour rapide sur le même serveur** : `Modules/SessionGate` (pur, testé) ; le nouveau chargement attend la fin de la dernière sauvegarde (60 s au plus, puis expulsion avec message).
  - **Départ et arrêt du serveur** : `DataService.beforeRelease(callback)`, appelé juste avant la dernière sauvegarde, sans attente possible. `BattleService` y termine la partie en cours.
  - Le test charge le vrai `DataService` avec un faux DataStore (`fakeServer` dans `tests/run.luau`).

### Choix de conception de l'étape 10 (finitions, mobile) — première partie
- **Options** (menu « ⚙ Options », `SettingsController`, `UI/SettingsPanel`) : volume musique et effets (pas de 10 %), tremblement de caméra,
  effets visuels Auto / Complets / Réduits, noms des monstres. Appliquées tout de suite côté client, validées et
  sauvegardées par `SettingsService` (champ `settings` du profil, `SettingsConfig` pur et testé).
- **Effets réduits** (`Effects/QualityManager`, local au client) : particules, feux et lumières coupés, monstres animés
  jusqu'à 80 studs au lieu de 160 ; les cordes restent visibles. « Auto » = réduits sur écran tactile sans clavier.
- **Mode Performance** (23/12/2026, demande du porteur : mobiles lents) — testé en Play (1 joueur, MCP, téléphone simulé), **à valider par le
  porteur** : 4e choix de « Effets visuels » (`settings.effects = "minimal"`). Effets réduits + ni ombres (`GlobalShadows`), ni bloom, ni rayons
  du soleil, animations jusqu'à 50 studs, décor animé 20 fois/s. **Auto** : un écran tactile commence en Réduits et passe en Performance
  s'il reste sous 35 images/s pendant 15 s (jusqu'à la fin de la session, avec un message) ; un choix manuel n'est jamais remplacé.
  Niveaux et seuils : `QualityConfig` (pur, testé). `isLow()` est vrai dans les deux modes, `getLevel()` les distingue.
  Pièges : `Terrain.Decoration` n'est pas modifiable en jeu (l'herbe animée reste) ; sans ombres, Roblox ignore `OutdoorAmbient`
  (recopié dans `Ambient`). Mesuré au hub sur PC : GPU 4,7 -> 2,3 ms. Non testé : vrai téléphone, rendu dans les mondes, sauvegarde réelle.
- **Interface mobile** : tout le menu (`Window`, barre, notifications) est mis à l'échelle selon la taille de l'écran
  (`UIScale`, entre 70 % et 100 %) ; menu dépliable : voir « HUD » ci-dessous.
- **Écran de chargement** (`UI/LoadingScreen`) jusqu'à l'attribut `DataLoaded` (20 s maximum).
  Refait le 26/12/2026 (demande du porteur ; **pas encore vu en Play, à valider**) : ciels des six mondes en fondu, logo, corde qui se tend
  avec le grappin au bout, astuces.
  **Attend tous les assets** (27/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, PC, **à valider par le porteur**) : `AssetPreloader` télécharge images, ciels,
  sons, musiques, animations, modèles 3D publiés et contenu de la map proche, avec le vrai pourcentage. Joueur immobile et clics bloqués pendant ce temps. Le jeu s'ouvre
  quand tout est fini et le profil chargé ; sécurité : 45 s sans aucun progrès = ouverture quand même (remplace les 20 s maximum).
  - Serveur : toute publication de modèles dans `ReplicatedStorage` passe par `World/ModelPublisher.run` (attribut `ModelsReady`), sinon l'écran ne l'attend pas.
    Un nouvel id d'asset écrit dans une config non lue par `AssetPreloader` doit y être ajouté.
  - **Blocage à 99 %** (28/12/2026, signalé par le porteur ; test Lune avec le vrai `AssetPreloader`, **pas testé en Play**) : `PreloadAsync` peut ne jamais répondre, et un seul asset muet figeait
    l'écran 45 s. Désormais 20 s au plus par asset, et ouverture après 5 s sans progrès quand il ne reste que les derniers (`PreloadLogic.isSettled`) ; ils finissent en arrière-plan. Leurs ids sont écrits dans la console.
  - Mesuré dans Studio : 1 472 assets, 26 à 29 s, dont ~18 s à attendre que le serveur de Studio, tout juste lancé, publie ses modèles. Limites : la map au-delà de
    600 studs arrive toujours en se déplaçant ; Roblox peut décharger une texture non affichée (elle revient du disque). Non testé : jeu publié, téléphone (durée, mémoire).
- **Menu « 🧪 Test » (Studio uniquement)** : `DebugCheatsService` + `DebugController` : +1 000 pièces, +1 000 Étoiles,
  +10 captures, +10 captures de chaque espèce (niveaux des monstres), débloquer les zones, +1 œuf gratuit, **faire apparaître le monstre de son choix** (devant
  le joueur s'il est dans la zone du monstre, sinon au bord de cette zone ; `MonsterService.debugSpawn`). Ignoré hors de Studio. Attention : avec l'accès aux API,
  Studio utilise le vrai DataStore de l'expérience (les bonus sont sauvegardés).
- **Monstres et décor** : `MonsterService` relève les obstacles du décor (troncs, rochers, cactus, dunes) en cercles au sol ;
  les monstres les contournent (déviation de ±40° à ±120°), n'apparaissent pas et ne se téléportent pas dedans.
- **Styles Premium rares** (Or royal, Nébuleuse) : traînée lumineuse derrière le projectile (`trail`), purement visuelle.
- **Style d'interface « cartoon fantasy »** (22/12/2026, d'après deux planches du porteur ; remplace le style « voxel /
  arcade ») — vu en Play, **à valider par le porteur** :
  - `UI/Theme` : couleurs, polices (`FONT_TITLE` = FredokaOne pour titres et grands nombres, BuilderSans pour le texte),
    aides (`gradient`, `bevel` = reflet, `outline`, `stroke`, `medallion`, `bar` / `setBar`, `number`, `coin`, `autoScale`).
    Toute nouvelle interface prend ses couleurs et polices ici.
  - `UI/Window.open(id, titre, closed?, options?)` : `ribbon` = cadre de pierre + ruban de titre (menus principaux et
    comptoirs), sinon panneau bleu nuit à médaillon (base, socle, résultats ; `purple` pour l'Infini) ; `size` = taille
    voulue. Petits écrans : `autoScale` (70 à 100 %) puis réduction de la fenêtre (jusqu'à 80 %) ; les boutons du
    menu dépliable et Test s'effacent s'ils passent sous la fenêtre. Les notifications s'affichent tout en haut de l'écran.
  - `UI/ModelPreview` : aperçus 3D en `ViewportFrame` (monstres depuis `MonsterConfig`, grappins depuis
    `ReplicatedStorage.GrapplePreviews` publié par `GrappleModelBuilder.publishPreviews`, familiers, base,
    mécanicien). Aperçus en cache (un seul parent) : `Window.clear` les détache ; pour des vignettes répétées, utiliser
    `grappleThumb` / `monsterThumb` (copies). `UI/Logo` : écran de chargement.
  - **Aucun emoji** (26/12/2026, demande du porteur ; vu en Play sur PC, 1 joueur, MCP, **à valider par le porteur**) : 79 icônes originales.
    - **Toutes les icônes en voxel** (26/12/2026, demande du porteur ; vues en Play sur PC, 1 joueur, MCP, **à valider par le porteur**) : une image de 512 px par icône
      dans `assets/ui_icons/voxel/`. Les dessins SVG sont réduits en cubes par `tools/blender/build_ui_icons.py` (`PIXELS` = icônes dessinées case par case) ; étoile
      (celle des packs, `ShopArt`) et pièce au grappin : `build_currency_icons.py`. Les 3 commandes sont en tête de `generate_ui_icons.py`. Non testé : mobile.
    - Dans un texte, écrire `:nom:` (`:lock: Vague 5`) : `UI/IconText` pose l'image à cette place, tout seul dans `PlayerGui` ; dans le monde
      (BillboardGui, SurfaceGui), poser le tag `Constants.TAGS.ICON_TEXT` sur le TextLabel. Icône seule : `Theme.icon`, `Theme.coin` (des `ImageLabel`).
    - Ajouter une icône : à la FIN de la liste de `tools/generate_ui_icons.py`, passer les 3 étapes, republier la planche, mettre
      à jour `image_ids.json` et relancer. Noms : `IconConfig`.
      Sur un bouton de couleur : versions blanches `check_light`, `cross_light`, `play_light`. Un test Lune refuse tout emoji et tout nom inconnu dans `src`.
    - **Invites du monde** (« appuie sur E ») : `PromptController` les dessine (style `Custom` posé sur chaque `ProximityPrompt` par le client, icônes acceptées) ;
      touches en relief : `UI/KeyCap`, aussi sur la bulle des QTE. Affichage seul, déclenchement inchangé. Vérifié : `E`, clic, maintien, QTE simulé.
      Non testé : vrai doigt, manette, invites d'une base et d'un socle.
    - Pièges : sous un `UIScale`, Roblox écrit à la taille entière inférieure ; sur un label à taille automatique, une icône plus haute que la ligne
      le fait grandir sans fin. Non testé : bandeau de combat, étiquettes des ennemis et panneaux du hub vus à l'écran, mobile.
    - `→` et `★` restent : caractères de police, pas des emojis.
  - **Piège** : le caractère ↻ s'affiche comme un logo Roblox. Le panneau Studio « ⚙ Réglages » garde l'ancien style.
  - Non vérifié à l'écran : écran de chargement, victoire de vague, bouton TIRER et QTE en tactile, vignettes du choix de
    monstre, tablette, téléphone en portrait.
- **HUD** (22/12/2026, maquette validée par le porteur) — testé en Play (1 joueur, MCP), **rendu final à valider par le porteur** :
  - `UI/SideMenu` : un bouton principal en haut à gauche, toujours visible, déplie les 7 catégories (Combat, Grappins,
    Bestiaire, Compagnons, Invocation, Boutique, Options) ; choisir une catégorie replie la liste puis ouvre sa fenêtre ;
    déplier la liste ferme la fenêtre ouverte. Il ne fait qu'afficher : ajouter un menu = `MenuController.addEntry` (+ sa
    couleur dans `ICON_COLORS`), jamais un autre système de navigation.
  - **Invocation et Compagnons en « WIP »** du 22 au 26/12/2026, rouverts depuis (voir « Familiers jouables ») (22/12/2026, demande du porteur ; Boutique et Boutique cosmétique rouvertes le même jour) : `FeatureConfig.WIP_MENUS`. Étiquette sur le
    bouton, message au lieu de la fenêtre (aussi aux comptoirs, à l'autel et depuis Compagnons), mission d'invocation plus
    tirée. Services serveur inchangés. Rouvrir = retirer la ligne.
  - **Test** (Studio uniquement, `standalone = true`) : bouton à part, à droite du bouton principal, sans effet sur la liste.
  - Tactile (`UserInputService.PreferredInput`) : boutons plus grands ; deux colonnes si l'écran est trop bas.
  - Étoiles puis monnaie (`UI/CoinsHud`) : 156 × 40, en haut à droite, plus bas si l'écran est étroit (portrait) ; gain animé, dépense
    affichée tout de suite. Cadre commun : `Theme.metal` (ScreenGui en `ZIndexBehavior.Sibling`).
  - Vérifié : les 7 fenêtres, Test (liste ouverte et fermée), gain et dépense réels, PC, téléphone 800 × 360, portrait,
    iPad. Non testé : manette, pendant un combat ou une capture, liste des joueurs de Roblox (vide dans Studio).
  - **Menu dépliable au doigt seulement** (26/12/2026, demande du porteur ; vu en Play sur PC, 1 joueur, MCP, **à valider par le porteur**) : téléphone et
    tablette. Sur PC (et manette), la liste est toujours affichée, sans bouton principal ; recliquer sur un menu ferme sa fenêtre (`toggle`) ; ce qui passerait
    sous une fenêtre s'efface. Remplace « toujours visible » ci-dessus. Non testé : vrai téléphone (places vérifiées en simulant le tactile), chat de Roblox ouvert.
- Reste à faire (étape 10) : animations du joueur,
  retours visuels après tests dans Studio.

### Modèles 3D des grappins (refaits le 24/12/2026, demande du porteur : un modèle unique par grappin) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- 7 modèles arrondis low-poly (878 à 2 544 triangles) : `Starter` crochets de fer et corde, `Vine` racines tressées et fleur, `Amber` harpon de cristal,
  `Frost` flocon et stalactites, `Ember` crâne à mâchoires, `Astral` ancre à étoile, `Destiny` aiguille et bobine d'or. Plus aucune recoloration.
- Source : `tools/blender/build_grapples.py` (`render export save`, ~10 s) -> `assets/grapples/` (rendus `_front`, `_high`, `_open` = griffes à 32°) :
  `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python tools\blender\build_grapples.py -- assets\grapples render export save`
- Un objet par couleur (un matériau par MeshPart). Publiés par Open Cloud sur le compte du porteur, ids dans `assets/grapples/mesh_ids.json`.
  `tools/blender/make_grapple_model_data.py` génère `World/GrappleModelData.luau` (ne pas éditer ; l'importeur tourne le FBX de 180° :
  (x, y, z) -> (-x, y, -z)). **Retoucher une forme = réexporter, republier, relever les ids, régénérer.**
- **Griffes** : `clawYaw` = direction autour de l'axe, `clawSide` = 1 si la griffe pend sous sa charnière, -1 si elle remonte (barbe, bras d'ancre).
  `GrappleModelBuilder` tourne C0 et C1 : le client n'applique toujours qu'un angle autour de Z.
- `World/GrappleModelBuilder` : `AssetService:CreateMeshPartAsync` (en cache, préchargé au démarrage), pièces soudées à une poignée invisible.
  `GrappleService` reconstruit l'outil quand `EquippedGrapple` change. Mesh indisponible -> outil par défaut (poignée + boule).
- Animation client (`Effects/GrappleToolAnimator`, jusqu'à 120 studs) : respiration au repos, ouverture au tir, fermeture à l'accroche / au raté, pulsation Neon.
- **Grappin dans le dos** (24/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, **à valider par le porteur**) : `Effects/GrappleHolster`, local, sans remote.
  Rangé = copie de `GrapplePreviews` soudée au torse, à la taille du personnage, griffes derrière l'épaule droite, visible aussi au hub ; en main = retirée.
  Vérifié : les 7 grappins, prise en main, rangement, réapparition. Non testé : plusieurs joueurs, R6, monture, première personne, mobile.
- Vérifié : les 7 équipés, aperçus publiés, vrais tirs (toutes les griffes s'écartent), tenue en main vue pour `Ember` et `Astral`. Non testé : vraie
  capture, fenêtres Grappins et Magasin à l'écran, mobile, plusieurs joueurs, R6.
- Grappins exposés au magasin du hub remplacés aussi (détail : `docs/map-log.md` ; `ServerStorage.HubKit` garde les anciens). Ancienne version : `assets/grapples/v1/` (lue par `render_icon.py` et
  `capture/build_prototype.py` : la vidéo de capture montre l'ancien Crochet de liane).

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

### Faune voxel de la Forêt enchantée (21/12/2026, d'après les planches du porteur du projet) — à tester
- **Remplace** Mousselin, Lucioline, Champignard, Cerfeuillu et Sylvaure (retirés de `MonsterConfig`, récupérables dans
  l'historique Git). **Glandouille retiré le 22/12/2026** (demande du porteur) : sa part va à Spore-Fox et
  Sapling-Turtle ; un profil qui l'avait capturé garde l'entrée, ignorée partout ; il ne compte plus pour la collection.
- Monstres (zone : poids, comportement, style d'animation) : **Falotin** (Commun, 40, `Wander`, `Hop`, ~4 studs),
  **Rune-Owl** (Rare, 13, `Flee`, `Fly`, ~4,5), **Brier-Boar** (Épique, 7, `Flee`, `Gallop`, ~5,6 × 8),
  **Elderwood-Stag** (Légendaire, 4, `Blink`, `Gallop`, ~10), **Grimopaille** (Mythique, 1, `Blink`, `Twitch`, ~6,7),
  **Primordial-Wyrm** (**Secret**, 0,1, `Blink`, `Fly`, ~30 studs de haut, 50 d'envergure, 37 de long depuis le 22/12/2026 ; refait le
  21/12/2026 au plus près de la planche du porteur, 393 blocs, échelle d'export 2.4 ; en jeu : maillages texturés, voir plus bas).
  Noms anglais choisis par le porteur ; « Grimopaille » remplace le nom d'origine (personnages d'une autre franchise).
- *Remplacé le 22/12/2026 (toutes les raretés sur chaque île)* — nouvelle map : Clairière = Falotin (6) ; Ruines = Glandouille + Rune-Owl (5) ; Bois sombre = Brier-Boar + Elderwood-Stag (4) ;
  Arbre-mère = Grimopaille + Primordial-Wyrm (2 ; le Wyrm y a 9,1 %). Un joueur qui avait déjà reçu la
  récompense de collection de la forêt ne la reçoit pas une seconde fois (`claimedCollections`).
- **Sources Blender** : `tools/blender/build_<monstre>.py` (`rune_owl`, `brier_boar`, `elderwood_stag`, `grimopaille`,
  `primordial_wyrm`, `falotin`), boîte à outils commune `tools/blender/voxel_kit.py` (blocs, groupes = articulations, pixel
  textures, effets dans une collection `_FX` jamais exportée, 4 animations d'aperçu Move / Idle / Hook / Attack de 48 images ;
  **image 1 = pose de repos exportée**). Sorties dans `assets/monsters/<monstre>/` (`.blend`, rendus, `anim_sheet.png`).
  Lancer (racine) : `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python tools\blender\build_rune_owl.py -- --out assets\monsters\rune_owl`
  (`--norender`, `--noanim` pour aller vite ; Falotin : `--anim` pour la planche).
- **Export** : `blender ... <monstre>.blend --python tools\blender\export_voxel_model.py -- src\shared\Config\VoxelModels\<Id>.luau <Id> <Collection> <échelle>`
  puis `stylua src`. Échelles : Falotin 1.8, RuneOwl 1.8, BrierBoar 2.2, ElderwoodStag 1.7, Grimopaille 1.9, PrimordialWyrm 2.4.
  Chaque bloc porte `surface` (Neon si le matériau émet, Metal, Plastic) et `pivot` (origine de son groupe Blender).
  Couleur = couleur de base du matériau (la table HEX de l'exporteur ne sert plus qu'à Lycanforge : elle forçait les yeux en
  rouge, y compris ceux de Falotin avant le 21/12/2026).
- `MonsterConfig.voxelModel(blocs, rootHeight, rig)` : `rig.roles` (groupe Blender -> rôle), `rig.chain` (rang des segments
  de queue), `rig.lights` (blocs qui portent une PointLight), `rig.pivotFrom` (groupe qui tourne avec un autre, ex. yeux du hibou).
- **Animations en jeu** (`MonsterVisualsController`, Motor6D en local) : rôles `headTurn` (tête de hibou par saccades),
  `wingFoldL/R`, `legFL/FR/BL/BR`, `armL/R`, `tail` (queue articulée : un segment suit les précédents ; attribut `Chain`),
  `circle` (lucioles, chat fantôme), `pageL/R` (grimoire en orbite) ; styles `Gallop`, `Fly`, `Twitch`. Trois états :
  marche, **accroché** (`IsHooked` : se penche en arrière, tremble, ailes frénétiques, pattes plantées, queue enroulée, bras qui
  griffent, grimoire affolé) et **réaction** 1,2 s après une fuite du mini-jeu ou une téléportation (tête levée, ailes / bras
  déployés, patte qui frappe, coup de queue, lumières ×4, charge en `Gallop`). Les effets de particules des planches
  (spores, pétales, ondes) ne sont pas reproduits en jeu (simple éclat de la couleur de rareté), **sauf pour le
  Primordial-Wyrm** (voir ci-dessous).
- **Effets d'attaque du Primordial-Wyrm** (21/12/2026, demandés par le porteur, à valider à l'écran) :
  `Effects/MonsterAttackFx` (profils par monstre, couleurs de la planche : sève `9aff6a`, feuilles `6ab84a`, runes `60ffc0`),
  appelé par `MonsterVisualsController` et `BattleController`. **Réaction** : éclat de runes + lumière à la tête (0,15 s),
  puis au coup de queue (0,85 s) onde de choc de cubes de sève au sol (rayon 18) + cubes de lianes projetés ; **accroché** :
  spirale de 28 cubes feuilles / sève autour du monstre (champ de bataille : voir « Une attaque animée par monstre »). Cubes Neon (style voxel) dans `Workspace.MonsterFx`,
  40 % des cubes en effets réduits. Vérifié en Play (MCP) : les 3 effets à l'écran, sol trouvé sous la queue, aucune pièce
  restante, aucune erreur, effets réduits (12 et 13 cubes). Ajouter un autre monstre = une entrée dans `PROFILES`.
- **Effets d'attaque étendus** (21/12/2026, demandés par le porteur, **non testés dans Studio**) : chaque profil de
  `PROFILES` est une liste d'**événements datés** (point d'ancrage `head` / `tail` / `legFL` / `root` / `front`, projeté au sol
  ou non ; éclat, lumière, onde de choc, gerbe de cubes, racines, secousse, son) + une bourrasque (accroché). **Brier-Boar** : terre soulevée, puis coup de boutoir et gerbe d'épines vers l'avant (0,6 s) ;
  **Elderwood-Stag** : runes dorées, puis sabot abattu (0,55 s) avec racines lumineuses en cercle et pétales ;
  **Grimopaille** : gueule éblouissante, puis corbeaux de paille qui s'envolent et runes violettes.
  **Secousse de caméra** (`Effects/CameraShake`, appliquée après la caméra de Roblox puis retirée, jamais de dérive) aux
  impacts au sol, atténuée avec la distance (Wyrm 45 studs, Cerf 28, Sanglier 22) ; option « Tremblement de caméra »
  (`settings.cameraShake`, activée par défaut, complétée dans les anciens profils par `reconcile`).
  **Sons** `MonsterSlam`, `MonsterCast` (générés : `monster_*.wav`), joués
  en 3D sur la tête ou le Root.
- Vérifié dans Studio (21/12/2026, MCP, en Play) : chances par île affichées, aucun monstre manquant, aucune erreur ;
  Grimopaille et Wyrm 100 % des Motor6D animés ; Brier-Boar et Elderwood-Stag visibles et animés, pose d'accroche simulée
  (attribut posé par le serveur). Non vérifié : Rune-Owl à l'écran, une vraie capture au grappin, la réaction après fuite.
- **Trois monstres de plus** (22/12/2026, d'après trois planches du porteur) — testé en Play (1 joueur, MCP), **rendu à valider par le porteur** :
  **Bramble-Bunny** (Commun, `Hop`, ~4,3 studs), **Spore-Fox** (Peu commun, `Gallop`, ~5,1), **Sapling-Turtle** (Peu commun,
  `Gallop` lent, ~6,4), tous `Wander`. Même chaîne que les six ci-dessous (`build_<monstre>.py`, maillages, atlas), échelles
  1.7 / 1.75 / 2.0, assets 112095817799048 / 78686704910333 / 90459497209918. Pas de version `VoxelModels` : le repli est fait
  de quelques Parts dans `MonsterConfig`. Le poids d'une rareté est partagé entre ses espèces : Falotin et Bramble-Bunny ont
  chacun 25 / 16,5 / 9 / 5 % (Clairière / Ruines / Bois sombre / Arbre-mère) ; Spore-Fox et Sapling-Turtle
  14 / 16 / 12 / 8,5 % chacun. La collection de la Forêt demande aussi ces trois espèces.
  Vérifié : maillages et textures, chances affichées, pieds au sol, toutes les articulations animées, immobiles et animés avec
  `IsHooked` posé à la main. Non testé : vraie capture au grappin, réaction après fuite, pose sur un socle, mobile, plusieurs joueurs.
- **Sylva-Stag** (22/12/2026, d'après une planche du porteur, « dernier monstre de la Forêt ») —
  testé en Play (1 joueur, MCP), **à valider par le porteur** : Rare, `Flee`, `Gallop`, 7 studs de haut, hitbox 4,6 × 7,2 × 5,8 ;
  `build_sylva_stag.py`, échelle 1.75, 23 400 triangles, asset 133217789165862 ; lueurs en orbite (`Motes`, rôle `circle`) ; fuite
  « Bonds fleuris » (`Leap` courts et fréquents) ; effets d'attaque : lanternes puis pluie de pétales. Il partage le poids des
  Rares avec Rune-Owl : 6,5 / 10 / 12,5 / 12,5 % chacun. La Forêt a 10 monstres, tous demandés par la collection.
  Vérifié : rendu, pieds au sol, articulations, deux bonds par fuite, vraie capture au grappin (joueur simulé, 15,5 s), effets
  d'attaque (aucun reste), fiche du Bestiaire. Non testé : pose sur un socle, projectile au champ de bataille, mobile, plusieurs joueurs.
- **Faune du Désert mystérieux** (22/12/2026, d'après dix planches du porteur) — testée en partie en Play (MCP), **à valider par le porteur** :
  Dune-Scarab et Sand-Puff (Commun), Cactus-Pug et Sun-Scarab (Peu commun), Dune-Sphinx et Mirage-Cobra (Rare),
  Sarcophagus-Cobra (Épique), Sandstorm-Scorpion (Légendaire), Eclipse-Jackal (Mythique), Pyramid-Wyrm (Secret).
  Remplacent Sablotin, Cactouille, Scarabelle et Mirajou (retirés). Même chaîne que la Forêt, aides communes dans
  `tools/blender/desert_kit.py` ; rigs, hitbox et repli en Parts dans `MonsterConfig`, îles du Désert dans `ZoneConfig`.
  Vérifié (23/12/2026) : maillages et textures chargés, pieds au sol, 4 îles peuplées, fuites des 10 espèces
  (capture ratée simulée). Non testé : rendu à l'écran (fenêtre de Studio réduite), vraie capture, effets d'attaque.
- **Faune de la Dimension mystérieuse** (23/12/2026, d'après six planches du porteur) — testée en Play
  (1 joueur, MCP), **à valider par le porteur** : Void-Larva (Commun), Shard-Chameleon (Peu commun), Void-Sentinel
  (Rare), Rift-Mantis (Épique), Cipher-Leviathan (Légendaire), Void-Sovereign (Mythique) ; Secret : section suivante. Zone `MysteryDimension`.
  Même chaîne que le Désert, aides communes dans `tools/blender/void_kit.py` ; échelles 2 / 2 / 2 / 2.1 / 2.1 / 2.2, 3 000 à 13 300
  triangles. Nouveaux rôles d'animation : `halo` (tourne comme une roue), `scytheL/R` (faux), `hoverL/R` (poings, mains et orbes
  détachés). Fuites, effets d'attaque et scènes de capture à chacun (poses : `tools/blender/capture/void_poses.py` ; le caméléon
  utilise les clips des quadrupèdes). Assets, dans l'ordre : 83929923245740, 76159860719547,
  77986164781822, 91204241006744, 89132422141969, 124230811488938.
  Vérifié : maillages et textures, pieds au sol, toutes les articulations, 6 vraies captures (joueur simulé, Fil du destin
  niv. 10), fuites, aucun reste. Non testé : effets d'attaque, champ de bataille, capture au niveau 1, mobile, plusieurs joueurs.
  **Démarches** (`MonsterDef.anim.gait`, `Modules/MonsterGait`, pur, testé) : le style `Float` ignorait la marche. Une par monstre
  (`Crawl`, `Stalk`, `March`, `Skitter`, `Slither`, `Glide`), au rythme de la distance parcourue ; facultatif, à donner à tout
  nouveau monstre qui glisse. Mesurées en marche en Play, **à valider par le porteur**.
- **Paradox-Wyrm, Secret de la Dimension** (23/12/2026, d'après une planche du porteur) — testé en Play (1 joueur, MCP),
  **apparence et nom validés par le porteur le 23/12/2026** : dragon-horloge de 36 studs (`build_paradox_wyrm.py`, échelle 6.75, 33 756 triangles, asset 135261943047835), sablier
  dans le torse, faux détachées, astrolabe au bout de la queue. Fuite « Saut dans le temps » (`Blink`, 2 échos).
  - **Rôle `wheel`** (roues d'horloge) : `VoxelRig.axes` = axe de chaque roue (longueur = vitesse ; affiché par le script Blender) ; `VoxelRig.follow`
    = groupe porté par un autre (la barbe et le halo suivent le cou). Une roue avec un rang dans `chain` suit la queue.
  - **Agrandi de 25 %** le 23/12/2026 (demande du porteur ; nouvelle taille **à valider**) : hitbox 23,75 × 35 × 25, mêmes maillages publiés, cotes
    du JSON × 1,25, scène à 33 studs (`SIZE`). Points libres : 27 à 65 % selon l'île. Retesté : capture réussie et perdue, saut de 34 studs.
  - Capture : `capture/paradox_poses.py` (`clockwork` fait tourner les roues dans les clips), couleurs dans `CaptureSceneConfig.SECRETS`.
  - Chances (sur 100) : 0,05 / 0,2 / 0,5 / 1 selon l'île ; le poids Secret n'est plus réparti sur les autres. La collection de la Dimension le demande.
  - Vérifié : maillages, articulations, capture réussie (Fil du destin niv. 10, une touche ratée, 23 s), capture perdue (niv. 1, sans clics), saut,
    aucun reste, ~30 images/s dans Studio. Non testé : champ de bataille, socle, Géant, mobile, plusieurs joueurs, vrai niveau de difficulté.
- **Corrections du 23/12/2026** (testées en Play, 1 joueur, MCP ; **à valider par le porteur**) : queues de tous les monstres (`Modules/TailMotion`) :
  phase accumulée image par image, jamais `temps × vitesse variable` (la queue sautait en marche), angle total borné et partagé
  entre les segments. Fuite du Pyramid-Wyrm (aucun point libre) : un monstre enjambe le décor plus bas que 10 % de sa hauteur,
  distance réduite de moitié en secours, `SPAWN_ATTEMPTS` = 300. Tombeau secret du Temple branché (1 250 pièces, tag posé).
- **Déplacement des monstres** (23/12/2026, signalé par le porteur ; testé en Play, 1 joueur, MCP, **à valider par le porteur**) : `Modules/SteerLogic` (pur, testé).
  Cap choisi en regardant devant (dont le tout premier pas), gardé 0,35 s, cap qui bute écarté 0,8 s, volume réduit après 0,6 s
  de blocage. Détection avec marge (entrée à `detectRadius`, sortie à × 1,35) : plus de bascule fuite / promenade à la limite ; un
  monstre craintif ne se promène plus vers le joueur. Roulade et toupie finissent leur tour. Poursuites simulées sur la vraie map
  (8 îles, 3 tailles) : bloqué 15,3 % -> 0,3 % du temps, plus long blocage 9,5 s -> 0,1 s.
- **Monstres figés loin du spawn** (23/12/2026, signalé au Volcan ; testé en Play, 1 joueur, MCP, **à valider par le porteur**) : le
  Model arrivait à la connexion, ses pièces seulement à l'approche (streaming), et l'animation renonçait après 5 s. `MonsterBuilder` met
  `ModelStreamingMode = Atomic` : à garder sur tout Model animé par le client. Un monstre déchargé puis revenu est la **même
  instance** : `track` doit rester rejouable (ancienne étiquette retirée).
- **Monstres en maillages texturés** (Wyrm le 21/12/2026, **les six le 22/12/2026**, « au plus près » des planches) —
  testé en Play (1 joueur, MCP), **rendu à valider par le porteur**.
  - **Source** : `tools/blender/build_<monstre>.py` avec `tools/blender/mesh_kit.py` (vraies surfaces : volumes, tubes, toiles,
    cotes relevées en pixels sur la planche) et les animations d'aperçu de `voxel_kit.py`. 4 700 à 23 400 triangles.
  - **Export** : `blender ... <monstre>.blend --python tools\blender\export_monster_mesh.py -- <Id> ...` (arguments en tête du
    script) : un maillage par articulation + un `_Glow` par couleur lumineuse (Neon en jeu), textures et ombres de contact
    cuites dans un atlas 1024 (`assets/monsters/<monstre>/mesh/`). Échelles : celles de l'export voxel, sauf Wyrm **3.2**.
  - **Publication** : asset Model par Open Cloud (compte du porteur), inséré une fois dans Studio pour relever les ids
    (`mesh/mesh_ids.json`), puis `py tools/blender/make_monster_mesh_data.py src/server/World/MonsterMeshData.luau` suivi des
    dix paires `<Id>_mesh.json mesh_ids.json` (généré, ne pas éditer). Assets : Falotin 77719409950997, RuneOwl
    72188525183630, BrierBoar 91334972786096, ElderwoodStag 125203068345589, Grimopaille 136610276885555, PrimordialWyrm
    91607326606181. **Retoucher la forme = ré-exporter, republier et régénérer les ids** ; changer la seule échelle = ré-exporter.
  - **En jeu** : `World/MonsterMeshBuilder` charge tous les monstres en parallèle ; `MonsterService` attend la fin (20 s au plus) avant de
    peupler les îles, sinon les premiers monstres restaient en blocs. Rôles d'animation : `MonsterDef.rig`.
  - **Aperçus d'interface** (Bestiaire, choix d'un socle) : `MonsterMeshBuilder` publie un modèle immobile par monstre dans
    `ReplicatedStorage.MonsterPreviews`, lu par `UI/ModelPreview` (silhouette noire si non découvert). Vu en Play dans le Bestiaire ; choix d'un socle non testé.
  - **Repli** (maillage introuvable) : les anciens blocs `VoxelModels`. Les scripts
    Blender actuels ne les produisent plus : **ne pas relancer `export_voxel_model.py` sur ces six monstres** (anciens
    `.blend` : commit 2eb367b).
  - **Dragon agrandi** (22/12/2026, demande du porteur) : ailes et ramure plus grandes que sur la planche, hitbox 18 × 27 × 29.
    Points libres au Bois sombre : 6,6 % -> `SPAWN_ATTEMPTS` élevé pour garder les chances affichées exactes. Sur un socle,
    tout monstre est réduit à 15 studs de haut (`DEFENDER_MAX_HEIGHT`, `MonsterBuilder.scaleFor`). Géant : pas plus grand
    (plafond de 24 studs déjà dépassé).

### Champ de bataille : modes Campagne et Infini (21/12/2026, architecture validée par le porteur) — code fait, **à tester**
Remplace la version fonctionnelle à vagues manuelles (branche `feature/battlefield`). Choix du porteur : ressources =
pièces + fragments seulement ; ennemis normaux qui passent = PV de la base en moins, base détruite à 0 PV **ou** dès qu'un
boss passe ; campagne reprise à la vague sauvegardée ; plus d'invite « Défendre cette voie » (accès par le bouton « Combat »).
- **Rejoindre** (22/12/2026, demande du porteur : un bouton à la place des portiques) : menu « ⚔ Combat »
  (`UI/BattleModesPanel`, ouvert par `BattleController`) -> `RequestBattleAction("Join", mode)` -> voie de SA base,
  téléportation devant ; refusé sans base ou pendant une capture. La fenêtre s'ouvre aussi toute seule en arrivant sur le fort de
  sa base (`BattleController`, une fois par arrivée, pas en partie ni par-dessus une autre fenêtre ; testé en Play à 1 joueur, **à valider par le porteur**). « Quitter » ramène là où était le joueur
  (`Lane.returnTo`). Portiques `Hub.BattleEntrances`, tag `BattleModeEntrance` et boutons « Rejoindre » du menu Test
  supprimés (copie : `assets/map-backups/BattleEntrances_removed.rbxm`).
- **Règle commune** : les monstres posés ne meurent jamais, n'ont pas de PV, ne sont jamais ciblés ; ennemis et boss ne
  font qu'avancer vers la base. Pose inchangée (espèces capturées, une fois par voie, force selon la rareté).
- **Campagne** : Setup -> Commencer -> vague (ennemis un par un, types débloqués au fil des vagues) -> tous éliminés ou
  passés -> annonce + **boss obligatoire** -> boss vaincu = vague validée (récompenses, `campaign.wave` + 1, `bestWave`) ->
  pause de 5 s (« Vague suivante » pour passer) -> vague suivante. Base remise à 20 PV à chaque vague. Défaite : animation
  de destruction, ennemis supprimés, reconstruction 4 s, retour à la vague 1. Formules sans limite de vague (PV en
  polynôme du 2e degré, plafonds de vitesse, dégâts, résistance).
- **Infini** (*refait le 27/12/2026 : voir « Mode Infini refait »*) : apparitions continues (type tiré selon le niveau, 25 ennemis vivants au plus par voie), niveau = temps +
  éliminations + boss (plafonné à 100), boss à 2 min puis toutes les 3 min (annoncé 10 s avant, familles en rotation,
  +5 PV à la base quand il tombe). Défaite -> écran de résultat (durée, éliminations, boss, pièces, fragments, records) ->
  « Rejouer ». Gains versés pendant la partie (pièces par paquets de 3 s, fragments tout de suite) : rien n'est perdu.
  Anti-farm passif : 30 min sans action ni déplacement = gains × 0,25, sans fragments.
- **Boss** (`BossConfig`, 5 familles originales en blocs) : Roc-Titan (armure par moments), Ruchemère (sbires),
  Brumorphe (intouchable par moments), Verdhydre (régénération), Tonnebélier (charge). Capacités limitées au camp ennemi.
- **Récompenses** (`BattleRewardConfig`) : campagne = chaque boss (pièces selon la vague, fragments toutes les 5 vagues,
  butin rare 5 à 15 %, chance affichée) + **prime unique par palier de 10 vagues** (`campaign.milestonesPaid`) ; infini =
  chaque élimination (2 à 15 pièces × type ; élite × 5, Chapardeur doré × 25 + fragments), boss (100 à 2 500 pièces,
  fragments, rare 15 %). Pièces : `CurrencyService` ; fragments : `InventoryService.addFragments`.
- **Sauvegarde** (champs ajoutés avec valeurs par défaut, sans migration) : `campaign` = { wave, bossesDefeated, coinsEarned,
  fragmentsEarned, milestonesPaid } ; `infinite` = { bestTime, bestKills, bestBosses, totalKills, totalBosses, coinsEarned,
  fragmentsEarned, runs } ; `bestWave` gardé (meilleure vague de campagne).
- **Code** : configs `BattleConfig` (commun : types d'ennemis, formules, défenseurs), `CampaignConfig`, `InfiniteConfig`,
  `BossConfig`, `BattleRewardConfig` ; règles pures `BattleLogic`, `BattleDifficulty`, `BattleRewards` (11 tests Lune :
  fréquences = chances affichées, plafonds, palier payé une fois) ; serveur `Services/BattleService` (voies, entrées,
  pose, coups, base) + `Battle/` (`EnemyRuntime` ennemis et capacités, `CampaignMode`, `InfiniteMode`, `BattleNet`
  messages et versements, `BattleTypes`) ; client `BattleController`, `UI/BattleHud` (bandeau par mode, barre du boss,
  annonces, résultats), `Effects/BattleFx` (destruction / reconstruction de la base, vue par tous). Remotes :
  `RequestBattleAction` (Join, Place, Remove, Start, Next, Restart, Leave), `BattleUpdated`, `BattleEvent` (nouveau), `BattleShot`.
  `BattleService.WaveCleared` (missions) est déclenché à chaque vague de campagne validée.
- **Lien avec « Bases individuelles »** (section suivante, autre chantier) : les voies sont lues par les mêmes tags, donc
  les bases générées remplaceront les voies sans changer ce code. À trancher avec le porteur : `SLOTS_PER_LANE` (6) passe
  à 8 et les socles débloqués par niveau ; « attribution automatique de la base à l'arrivée » contre entrées du hub (tranché le 22/12/2026 : prise par le joueur, bouton « Combat »).
- Vérifié : preflight complet (StyLua, Selene, 48 tests Lune, sourcemap, luau-lsp strict). **Testé en Play via le MCP
  (21/12/2026, à valider par le porteur)** : rejoindre par les deux portiques, pose, vague 1 (5 ennemis) -> boss Roc-Titan
  -> vague validée (+60 pièces) -> pause -> vague 2 ; défaite (ennemis qui passent = PV en moins, boss qui passe = base
  détruite) -> reconstruction -> vague 1 ; Infini : apparitions continues, 24 éliminations, niveau 2, pièces versées
  pendant la partie, boss annoncé à 110 s, défaite -> résultat + « Rejouer » (refusé sans défenseur) ; « Quitter » ;
  aucune erreur. Non testé : capacités des 4 autres boss, paliers de 10 vagues, butin rare, inactivité, plusieurs
  joueurs, effets visuels à l'écran. Équilibrage : le boss (vitesse × 0.55) marche ~35 s avant d'être à portée.
- **Niveaux des monstres + courbe recalibrée (22/12/2026, « Simulation + niveaux » validé par le porteur)** — code fait,
  **testé en Play via le MCP (à valider par le porteur)** : prise de la base 1, entraînement refusé loin du mécanicien,
  sans assez de pièces, sans assez de captures, avec un nombre, un id inconnu ou trop long (aucune pièce débitée) ; Wyrm
  niv. 2 accordé (2 500 pièces) ; niveaux envoyés au champ de bataille, monstre déjà posé mis à jour après entraînement ;
  fenêtre « Entraînement » affichée (11 espèces) ; vague de campagne lancée ; Falotin monté du niveau 1 au niveau 10
  (2 996 pièces, 10e demande refusée) grâce au bouton du menu Test « +10 captures de chaque espèce » (`SpeciesCaptures`) ;
  aucune erreur. Non testé : sauvegarde réelle :
  - **Simulateur** `Modules/BattleSim` (pur, reproduit `EnemyRuntime`, les tirs et les deux modes sur la géométrie des
    bases) ; `lune run tools/sim/battle_sim` (tableau des compositions), `lune run tools/sim/calibrate` (recherche de
    réglages en grille sur des objectifs).
  - **Niveau par espèce** (1 à 10, champ `monsterLevels`, sans migration) : acheté au **mécanicien de sa base**
    (`RequestMonsterUpgrade(monsterId)`, `BaseService` : propriétaire, ≤ 25 studs du mécanicien, espèce capturée,
    EXP de monstre `BASE_XP × 1,5^(niv − 1)` (voir la section Forêt du 22/12/2026), pièces `BASE_COST × 1,5^(niv − 1)`, débit limité).
    Bonus (`BattleConfig.DEFENDER_LEVEL`) : dégâts × (1 + 0,1·s + 0,07·s²), recharge −3 %/niv., portée +1/niv.
    (s = niveau − 1 ; × 1,9 au niveau 4, × 4,1 au niveau 7, × 7,6 au niveau 10). Les monstres déjà posés montent de niveau tout de suite.
    Fenêtre du mécanicien : section « Entraînement » ; choix d'un socle : niveau et stats affichés.
  - **Courbe** : PV = 30 × (1 + 0,03·(v − 1)) × 1,03^(v − 1), vitesse +4 %/vague ; Commun / Peu commun / Rare
    renforcés (8 / 12 / 17 dégâts) ; boss : PV × 1 à la vague 1 jusqu'à × 40 à la vague 31, montée en t²
    (`BOSS_HP_RAMP_POWER`), vitesse × 0,8 (au lieu de 0,55).
  - **Objectifs verrouillés par la CI** (simulation à graine fixe) : 1 Commun niv. 1 → vague 3 à 6 (mesuré 3) ;
    Commun + Peu commun + Rare niv. 3 → 8 à 13 (12) ; forêt complète niv. 5 → 27 à 34 (34) ; niv. 10 → 55 à 66 (58).
    Infini (simulé) : forêt niv. 5 ≈ 14 min, niv. 10 ≈ 23 min. Changer une formule = relancer `calibrate`.

### Slimes : ennemis des vagues 1 à 20 (vagues d'origine ci-dessous décalées, voir « 20 vagues par zone ») (22/12/2026, d'après les planches du porteur) — testé en Play (1 joueur), **à valider par le porteur**
- **Vagues** (`CampaignConfig.ERAS`, époque `Slimes`) : un nouveau slime toutes les deux vagues, annoncé avec sa capacité ; le « Grand Slime »
  du même type est le boss, puis **Titan, Roi des slimes** aux vagues 10 à 14. Dès la vague 15 : gobelins (section suivante).
  Mode Infini inchangé. Grands Slimes comme boss des vagues 1 à 9 : confirmé par le porteur (22/12/2026).
- **Capacités** (jamais contre les monstres posés ; types et réglages : `BattleConfig.EnemyAbility` / `ENEMY_KINDS`, `BossConfig.SLIMES`) :
  rouge (vague 1) **Division** en 2 mini-slimes ; éclair (3) **Ruée** ; blindé (5) **Rempart** (+25 % de résistance aux ennemis
  à 12 studs, non cumulé, pas lui-même) ; toxique (7) **Venin** (la base perd 1 PV/s pendant 3 s s'il passe) ; régénérant (9)
  **Onde de vie** (12 % des PV toutes les 2,5 s à 14 studs, jamais les boss) ; Roi : **Cour royale** (3 sujets devant lui,
  survivants absorbés après 6 s : +3 % de ses PV chacun).
- **Code** : règles pures `Modules/EnemyAbilities`, partagées par `EnemyRuntime` et `BattleSim` (toute capacité y est écrite une
  seule fois) ; modèles en Parts `Config/EnemyModelConfig` (6 à 91 pièces, aucun mesh) assemblés par `World/EnemyModelBuilder`
  (gabarits clonés, un seul Motor6D animé) ; client `EnemyVisualsController` + `BattleFx` (gerbes, ondes, bulles), piloté par les
  attributs `ENEMY_ATTRIBUTES` ; la bande bleue au sol = zone exacte du Rempart.
- **Équilibrage** : `lune run tools/sim/opening_sim` (PV restants par vague). 1 Commun niv. 1 tient jusqu'à la vague 3, trois monstres
  (C + PC + R) niv. 3 jusqu'à la 12 ; objectifs de la CI inchangés. Menu Test : « Vague de Campagne suivante (1 à 31) ».
- Non testé : plusieurs joueurs, mobile / effets réduits, victoire contre le Roi en jeu, vagues 11 à 15 en jeu, bulles du venin à l'écran.

### Gobelins : ennemis des vagues 21 à 40 (vagues d'origine ci-dessous décalées, voir « 20 vagues par zone ») (23/12/2026, d'après six planches du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **Vagues** (`CampaignConfig.ERAS`, époque `Goblins`) : éclaireur (15), coureur (17), brute (19), bombardier (21), chaman (23).
  Boss : **Chef de guerre à la vague 15** (écrit sur sa planche ; il garde donc l'ouverture du Désert), puis un « Grand » de chaque type,
  puis le Chef de guerre de 25 à 30. Dès la vague 31 : types et boss habituels. Mode Infini inchangé.
- **Capacités** (jamais contre les monstres posés) : coureur **Frenzy** (vitesse × 1,5 sous 50 % PV), brute **Block** (5 coups réduits
  de 70 %, puis le bouclier se brise), bombardier **Explode** (à sa mort, blesse les gobelins à 11 studs, en chaîne, jamais un boss ;
  3 × les dégâts à la base), chaman **Haste** (+30 % de vitesse à 14 studs, sans cumul), chef **Rally** (2 éclaireurs + charge 4 s).
  L'éclaireur, ennemi de base, n'en a pas.
- **Modèles** : `Config/GoblinModelConfig` (71 à 152 Parts, aucun mesh à publier), assemblés avec `Config/EnemyModelKit` ; membres
  articulés (`limb` / `pivots`), démarches dans `Modules/EnemyGait` (pur), au rythme de la distance parcourue.
  Aperçu sans Studio (~10 s) : `lune run tools/dump_enemy_models <json>` puis `tools/blender/preview_enemy_models.py`.
- **Équilibrage** : `lune run tools/sim/opening_sim 15 23` ; la vague 15 demande la même équipe qu'avant (C + PC + R + E niv. 3).
- Vérifié en Play : vague 15 et Chef de guerre (victoire), vague 23 (défaite avec 1 monstre, victoire avec 6), chaque capacité sauf
  les Grands autres que le Chaman, ~47 images/s dans Studio avec 22 éclaireurs. Non testé : mobile, plusieurs joueurs, vagues 24 à 30 en jeu.

### Gelés : ennemis des vagues 41 à 60 (24/12/2026, d'après six planches du porteur) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- **Vagues** (`CampaignConfig.ERAS`, époque `Frozen`) : Grelottin (41), Patineur (44), Porte-glacier (47), Coque-givre (50), Souffle-bise (53) ; un
  « Grand » de chaque type comme boss, puis **Colosse du blizzard à la 60 seulement**. Puis les Cendreux (section suivante). Mode Infini inchangé.
- **Capacités** (jamais contre les monstres posés) : Patineur `Rush`, Porte-glacier `Guard` (bande bleue), Souffle-bise `Haste` (bande violette), Coque-givre
  **`Shell`, nouvelle** : +40 % de résistance, puis à 50 % de PV la coque éclate et il va 80 % plus vite. Colosse : `Armor` qui appelle aussi 2 Grelottins
  (`count` et `minion` valent maintenant pour `Armor`). Règles : `EnemyAbilities.isShelled` et `isCall`, communes serveur / simulateur.
- **Modèles** : `Config/FrozenModelConfig` (47 à 105 Parts, aucun mesh), démarches `Shiver`, `Skate`, `Haul`, `Husk`, `Chant`, `Colossus` dans `EnemyGait`. Sons
  `FrozenDeath` et `IceBreak` (Creator Store, Pro Sound Effects), **à valider à l'oreille**.
- **Équilibrage** : `opening_sim 41 60` (équipes de rang 2 et 3) : même difficulté qu'avant, à une ou deux vagues près.
- Vérifié en Play : vagues 41, 50, 53 et 60 gagnées, coque du boss brisée à 40 %, appels, bandes, passage à la 61, ~49 images/s dans Studio. Non testé : coque d'un
  Coque-givre ordinaire brisée (tués en un coup), Grand Patineur et Grand Porte-glacier, mobile, plusieurs joueurs.

### Cendreux, Garde des nuées, Échos : ennemis des vagues 61 à 120, Campagne un peu plus dure (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- **Vagues** (`CampaignConfig.ERAS`), même déroulé que les Gelés (un type toutes les 3 vagues, boss final à la 20e seulement) ; types habituels dès la 121. Infini inchangé.
  - 61 à 80 `Ashen` : Tisonnet, Flammèche, Scorion, Braise-morte, Marmiteur ; **Seigneur des scories** à la 80.
  - 81 à 100 `SkyGuard` : Plumeau, Éclaireur du vent, Bouclier d'or, Brumeux, Carillonneur ; **Archonte de l'orage** à la 100.
  - 101 à 120 `Echoes` : Reflet, Fragment (libère 2 `ShardHalf`), Monolithe, Contretemps, Métronome ; **Le Premier Écho** à la 120.
- **Trois capacités à usage unique** : `Revive` (se relève une fois), `Leap` (bond au premier coup), `Rewind` (sous 30 % de PV, recule et se soigne). Règle unique
  `EnemyAbilities.afterHurt`, à appeler après CHAQUE perte de PV (serveur et `BattleSim`) : elle seule déclare un ennemi mort. Champ `charges`.
  `share` = part de PV des sbires quand `amount` a un autre sens (le Colosse l'utilise maintenant).
- **Modèles** en Parts (aucun mesh), créés par l'assistant d'après `docs/monster-descriptions.md`, sans planche : `AshenModelConfig`, `SkyGuardModelConfig`,
  `EchoModelConfig` (18 à 86 pièces), 15 démarches de plus dans `EnemyGait`. Planches de contrôle : `assets/enemies/`. Sons de mort existants réutilisés.
- **Difficulté** : `CampaignConfig.TOUGHNESS` = PV des ennemis et boss de la Campagne × 1 à la vague 1, × 1,15 dès la vague 11 (sbires appelés et pièces inchangés).
  Simulé : une équipe donnée tient 0 à 5 vagues de moins, un débutant (1 Commun niv. 1) la 5 au lieu de la 6 ; joueur moyen en Dimension à 7,1 h (moyenne de 4 graines : 5,7 à 8,9), 5,8 h
  sans ce multiplicateur. × 1,2 sortait des 8 h du test. **Une seule graine varie de ± 1 h : comparer sur plusieurs.**
- Vérifié en Play : vagues 61, 73, 80, 93, 100, 113 et 120 gagnées (monstres niv. 10, aucun ennemi passé), les 16 types vus, membres animés, `Revive`, `Leap`, `Rewind`, appels des
  trois boss finaux, passage à la 121, 45 à 57 images/s dans Studio (31 au plus bas). Modèle Edit : les 75 ennemis et boss des vagues 61 à 120 construits. Non testé : onze des
  quinze « Grands » en jeu, défaite, équilibre avec une équipe normale, sons à l'oreille, mobile, plusieurs joueurs.
- Menu Test : « Vague de Campagne suivante » va jusqu'à la 120.

### 2e socle offert, Campagne terminée à la vague 120 (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC), **à valider par le porteur**
**Remplace ce qui est dit ailleurs** sur le prix du niveau 2 de la base, les vagues après la 120 et `TOUGHNESS`.
- **2e socle gratuit** en validant la vague 1 (`BaseConfig.FREE_WAVE`, `FREE_LEVEL`) : la base passe au niveau 2, qui ne se vend plus ; ancien joueur
  rattrapé en prenant sa base. Tutoriel : « Place a 2nd monster » (avant « Clear wave 3 ») remplace « Base level 2 », toujours 13 objectifs.
- **Vagues 1 à 3** : gagnées avec 1 puis 2 Communs niv. 1 (test Lune, 20 graines).
- **Fin à la vague 120** (`CampaignConfig.LAST_WAVE`) : message de victoire, retour à la préparation, vagues 111 à 120 rejouables
  (`BattleRewards.playableWave`). Pas de relance automatique après la victoire.
- **Vague 120** : 4 Secret + Void-Sovereign, Cipher-Leviathan, Rift-Mantis, Void-Sentinel, tous niv. 5, collections complètes. Un test Lune exige au moins
  8 victoires sur 10 avec cette équipe, au plus 2 avec 3 Secret, ou au niveau 4. Réglé par `TOUGHNESS` (liste de points : 1,15 de la vague 11 à la 100, puis 0,85
  à la 120) et les PV du Premier Écho (× 1,45), du Grand Monolithe (× 1) et du Grand Fragment (× 0,95).
  Ce n'est pas une règle stricte : 3 Secret niv. 6, des mutations ou Astral-Nexus peuvent remplacer un Secret.
- Vérifié en Play : prise de base, socle 2 refusé puis ouvert, vagues 1 à 3 avec Falotin et Bramble-Bunny niv. 1, achat des niveaux 3 à 8, vague 120 gagnée
  (équipe niv. 10), retour à la 111. Non testé : vague 120 en jeu avec l'équipe niv. 5 (simulée), rattrapage d'un ancien joueur, mobile, sauvegarde réelle.

### Mode Infini refait pour les équipes très fortes (27/12/2026, demande du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
**Remplace tout ce qui est dit de l'Infini ailleurs dans ce fichier** (niveau plafonné à 100, boss toutes les 3 min, gains).
- **Reprise au meilleur niveau** (29/12/2026, demande du porteur ; simulé, tests Lune, **pas testé en Play**) : une partie part de `infinite.bestLevel` (`BattleDifficulty.infiniteStart`), au niveau 1 sans record.
  Remplace le départ au niveau 1 ci-dessous. Le record ne monte qu'en **battant un boss** (`run.cleared`) : sinon chaque défaite ajoutait ~1 niveau avec le temps, sans fin.
  Simulé, 12 parties enchaînées depuis le record : Forêt niv. 5 43 à 45, équipe de la vague 120 113, 6 Secret + 2 Mythique niv. 10 **sans mutation 140** : la corde du Chaos leur devient accessible en insistant.
- **Départ au niveau 1 pour tout le monde** (28/12/2026, demande du porteur ; simulé, tests Lune OK, **pas testé en Play**) : `InfiniteConfig.START_LEVEL`. Remplace le niveau de départ
  selon l'équipe et le relèvement en cours de partie, décrits plus bas (`infiniteStartLevel` supprimé). Les Étoiles tombent donc palier par palier.
  Simulé, niveau atteint et durée : débutant 10 (7 min), Forêt niv. 5 44 (31 min), rang 3 niv. 5 68 (48 min), équipe de la vague 120 ~112 (~79 min), 6 Secret + 2 Mythique niv. 10 134 à 140 (95 min).
  Pièces/h : 5 000 à 200 000. Après 30 min sans action ni déplacement, gains × 0,25 (inchangé).
- **Niveau 140 battu par 6 Secret + 2 Mythique niv. 10 tous Géants** (28/12/2026, demande du porteur ; simulé, tests Lune OK, **pas testé en Play**) : `CHAOS_HP_GROWTH` 1,04 au lieu de 1,08
  (Campagne et niveaux 1 à 120 inchangés). Simulé : Géant 145 à 148 (8 parties sur 8), Spectral et Prismatique au-delà ; Doré une fois sur deux ; sans mutation, Givré ou au niveau 9 : arrêt à 140 au plus.
  Avec 7 monstres payants : environ 168 (114 min). La corde du Chaos (niveau 140) est donc accessible sans payer. Un test Lune verrouille l'objectif.
- **Constat** : au niveau 100, le plafond, une équipe de 6 Secret niv. 10 ne perdait jamais (simulé : 40 min, arrêt du calcul). Les ennemis étaient des cubes.
- **1 niveau = 1 vague de Campagne**, sans plafond : mêmes familles (20 niveaux chacune), puis **Chaos** dès le niveau 121 : toutes les familles mélangées, PV × 1,08 par
  niveau, boss finaux en rotation, un boss sur trois arrive à deux. Niveau : +0,75 par minute, +1 par boss. Boss à 1 min puis toutes les 90 s.
- **Boss jamais plus faibles qu'en Campagne** (retour du porteur : le boss de la vague 120 se bat sans monstre très fort) : mêmes PV, puis jusqu'à × 2 entre les niveaux 100 et 120
  (Premier Écho : 29M en Campagne, 68M au niveau 120, bien plus en Chaos). Un test Lune l'exige, et qu'une équipe de 6 Secret niv. 10 commence face à des boss au moins 1,5 fois plus résistants que celui de la vague 120.
- **Niveau de départ selon la puissance de l'équipe posée** (`BattleDifficulty.infiniteStartLevel`), affiché avant de commencer ; relevé chaque seconde si l'équipe est renforcée
  en cours de partie. Simulé, départ -> fin : débutant 1 -> 10, Forêt niv. 5 32 -> 44, équipe qui bat tout juste
  la vague 120 103 -> 115, 6 Secret niv. 10 119 -> 128, avec mutations et monstres exclusifs 128 -> 144. Parties de 5 à 11 min.
- **Champions** (dès le niveau 10 : 5 %, 14 % en Chaos ; PV × 4, dégâts × 3, pièces × 5, étincelles dorées) et **Voleur doré** (modèle `GoblinThief`, 2 %, pièces × 25). Tout le reste réutilise
  les modèles existants. Record `infinite.bestLevel` (sans migration). Grands nombres : `Modules/ShortNumber` (« 1.24M »).
- **Gains** (`BattleRewardConfig.INFINITE`), simulés : 5 000 pièces/h pour un débutant, 160 000 pour l'équipe de la vague 120, 380 000 au mieux ; explorer rapporte plus d'un million.
- **Équilibrage** : `lune run tools/sim/infinite_sim [equipe]` (une équipe par processus, en parallèle). Six tests Lune bornent la durée et le niveau atteint. Réglages : `InfiniteConfig`.
- Vérifié : partie entière avec une équipe niv. 10 et Astral-Nexus (départ 113, Premier Écho battu en 39 s, Chaos, défaite à 7 min 29, résultat et records), niveau 1 avec un seul Commun,
  champions, Voleur doré, duo de boss (réglages forcés dans la place d'essai), aucune erreur ; 43 à 60 images/s dans Studio, 9 à 30 pendant 2 min au début d'une des parties (mémoire du PC presque pleine, cause non vérifiée).
  Non testé : vraie map, téléphone, plusieurs joueurs, renfort de l'équipe en cours de partie, sauvegarde réelle du record, étiquette « Record! » et dégâts abrégés de la fiche (corrigés après la partie).

### Étoiles, classement et duo de boss du mode Infini (27/12/2026, demande du porteur) — testés en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- **Étoiles tous les 20 niveaux**, une seule fois par palier (`infinite.starMilestones`, sans migration) : 10, 15, 20… jusqu'à 50, soit 135 jusqu'au niveau 120, puis 45 et 50 par palier
  (montants choisis par l'assistant : `BattleRewardConfig.INFINITE.STAR_*`). Payées quand un **boss est vaincu** à ce niveau ou plus haut, tous les paliers en attente d'un coup :
  une équipe forte part au-delà du niveau 100, lancer une partie aurait suffi. Règle pure `BattleRewards.infiniteStars` (testée), affichée avant la partie et sur l'écran de résultat.
- **Classement « Endless Level »** au hub : `Stat = "endless"` (`LobbyService`), mondial : voir la section suivante. Panneau `EndlessWing` à côté du monument (`docs/map-log.md`).
- **Deux barres de boss** pendant un duo : `BattleState.bosses` (liste) remplace `boss`.
- Vérifié : duo affiché, 135 Étoiles versées une fois (boss affaiblis dans la place d'essai), record 132 sur un panneau provisoire. Non testé : panneau vu dans la vraie map, téléphone,
  plusieurs joueurs, sauvegarde réelle.

### Classements mondiaux, corde du Chaos, effet de palier (27/12/2026, demande du porteur) — testés en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- **Classements mondiaux** pour les quatre panneaux et le podium (remplace « joueurs présents sur le serveur ») : `LeaderboardService`, `LeaderboardConfig`, `Modules/LeaderboardLogic` (purs, testés).
  Un OrderedDataStore par statistique (`WorldTop_<stat>_v1`, clé = UserId), écrit à l'arrivée, toutes les 2 min et au départ, lu toutes les 2 min ; un joueur présent est toujours à jour. Aucun remote.
  - **Studio lit mais n'écrit jamais** (gains du menu Test). Mais un profil gonflé dans Studio est classé dès qu'il joue au jeu publié : mettre son UserId dans `HIDDEN_USERS`.
  - Seuls les joueurs venus depuis cette version sont classés. Noms lus avant l'affichage (`GetUserInfosByUserIdsAsync`).
- **Corde « Chaos Thread »** (`Chaos`, Divin, mouvement `Chaos`, six couleurs) : offerte en atteignant le **niveau 140** de l'Infini (`Style.earnedLevel`, `PremiumGachaService.reachLevel`). Pas 150 : la meilleure
  équipe possible s'arrête vers 144 (simulé). Un test Lune exige qu'elle reste atteignable. Toute condition « corde à gagner » passe par `PremiumConfig.isEarned`.
- **Palier d'Étoiles** : annonce dorée, son `OpeningChimeDivine` et étoiles qui filent vers le compteur (`Effects/StarBurst`, aucun en Performance), 1,8 s après l'annonce du boss.
- Vérifié : quatre classements et podium avec un faux DataStore en mémoire (noms et avatars réels), écritures limitées aux valeurs changées, corde reçue et équipée (niveau abaissé à 125), effet filmé.
  Non testé : **vrai OrderedDataStore** (jeu publié seulement), écriture au départ et à l'arrêt, corde en vraie capture, sons à l'oreille, téléphone, plusieurs joueurs.

### Écran de fin de la Campagne (27/12/2026, demande du porteur) — testé en Play (places d'essai sans la map, 1 joueur, MCP, PC et Galaxy A06 simulé), **à valider par le porteur**
- `UI/CampaignEndingScreen`, à chaque victoire à la vague 120 (texte différent si elle est rejouée) : titre, monstres posés, bilan (boss, pièces de Campagne, captures,
  Bestiaire), confettis, puis « Endless Mode » (quitte la voie et rejoint l'Infini) ou « Keep playing ». Remplace l'annonce et les messages de la vague 120. Un clic passe l'animation.
- Affichage seul : bilan calculé par le serveur (`Modules/CampaignEnding`, pur, testé), envoyé par `CampaignMode.sendEnding` (`BattleEvent "CampaignComplete"`). Aucune récompense en plus.
- Attend la fin d'une capture ou d'une ouverture d'œuf. Aucun confetti en mode Performance.
- **Écrans de fin après la capture** (27/12/2026, demande du porteur ; testés en Play, place d'essai, captures simulées, **à valider par le porteur** ; non testé : vraie capture avec sa scène) : celui de la Campagne et le résultat de l'Infini (qui n'attendait pas) passent par
  `BattleController.waitForCapture` : fin de la capture, retour de la caméra, puis 2,5 s pour la carte des gains. Une capture qui ferme le résultat de l'Infini le fait revenir ensuite ;
  il est abandonné si une autre partie a commencé.
- Menu Test : « Écran de fin de Campagne (aperçu) », avec le vrai bilan du joueur.
- Vérifié : vraie vague 120 gagnée (équipe niv. 10), les deux boutons, attente pendant une capture (attribut posé à la main), paysage et portrait. Non testé : vrai téléphone, manette,
  effets Réduits et Performance, dans la vraie map, **son à l'oreille** (`OpeningChimeDivine`).

### Une attaque animée par monstre au champ de bataille (23/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **60 monstres, 60 attaques différentes** (`AttackConfig`, pur) : un mouvement (15 : bond, charge, plongeon, terrier, roulade, souffle, fouet…) +
  une frappe (17) + un impact (9), triplet unique, aux couleurs du monstre. Le monstre quitte son socle, touche l'ennemi et revient
  (ou attaque sur place), avant son coup suivant. **Nouveau monstre = une entrée ici** (test Lune).
- **Affichage seul** à l'origine ; depuis, dégâts à l'impact (section suivante). `BattleShot` porte maintenant le modèle du monstre (4e argument) ;
  `MonsterVisualsController.attack` déplace le corps (`Motor6D.Transform`, le `Root` ne bouge pas ; courbes : `Modules/AttackMotion`, pur, testé).
  Au-delà de la distance d'animation : simple trait de lumière. Remplace les projectiles de `MonsterAttackFx`.
- **Effets** (`Effects/AttackFx`, dossier `Workspace.AttackFx`) : réserve de pièces, 260 au plus (110 en Réduits, 60 en Performance), ni
  lumière ni secousse. Sons : impact et lasers (`AttackFx.strike`).
- Vérifié : les 60 espèces bougent et frappent (59 dans une galerie provisoire, Primordial-Wyrm en Campagne) ; vraies vagues 1 à 7 avec 8 monstres
  posés (~58 images/s dans Studio), aucune pièce restante, mode Performance, aucune erreur. Non testé : mobile, plusieurs joueurs,
  mode Infini, vagues tardives, monstres mutés, chaque attaque vue une par une à l'écran.

### Dégâts à l'impact et dégâts de zone (23/12/2026, demande du porteur) — testé en Play (place d'essai, 1 joueur, MCP), **à valider par le porteur**
- **Tirs en vol** (`Modules/AttackShots`, pur, testé ; même code serveur et `BattleSim`) : le serveur inflige les dégâts à l'impact, sur l'ennemi
  visé même s'il a avancé. Le délai (`impactDelay` = mouvement + `AttackConfig.strikeTime`) est envoyé dans `BattleShot` avec le modèle de
  l'ennemi : l'animation suit la cible et touche au même moment. Un ennemi que les coups en vol vont tuer n'est plus visé.
  Cible morte ou intouchable avant l'impact : coup perdu (une zone éclate quand même).
- **Zone** (`AttackConfig.areaOf`) : selon la frappe (Quill, Whirl 5 studs ; Lob, Rift 6 ; Wave, Vortex 7 ; Rain 8) ou le mouvement (Slam 7) ; la cible
  prend le coup entier, les voisins 50 % (`AREA_SHARE`), anneau au sol = zone exacte. Affiché dans la fiche au survol et le choix du socle.
  Un nouveau monstre l'hérite de sa frappe.
- Équilibrage simulé : délai = 0 à 2 vagues de moins ; équipe entière de zone = 0 à 6 vagues de plus, un cas à +8. `defendersFor` compte sans zone par défaut.
- Vérifié : Campagne vague 7, 33 coups pour 33 impacts, écart projectile / ennemi de 0,7 stud au plus, dégâts de zone de 50 %. Non testé : mobile,
  plusieurs joueurs, latence réelle, mode Infini, les autres frappes de zone (Lob, Rain, Wave, Quill, Rift) à l'écran.

### Impacts en blocs inspirés de pixelfx (23/12/2026, demande du porteur) — vus image par image dans une place de test, **à valider par le porteur**
- Un premier essai collait les animations 2D de pixelfx (https://github.com/patch-gg/pixelfx, MIT) : **refusé, « ça fait tache »**. Retiré ;
  ne pas remettre d'images 2D dans le monde. Les 10 images publiées restent sur le compte du porteur, inutilisées.
- `Effects/AttackFx` garde seulement leur mise en scène, en vraies pièces 3D : éclair blanc de 0,1 s (`flash`), onde qui part vite et
  freine (`wave`), débris qui rebondissent (`debris`), bouffées qui gonflent puis rétrécissent (`puffs`), couleurs qui refroidissent
  par paliers (`cooled`). Les pièces rétrécissent au lieu de devenir transparentes.
- `emit(..., true)` = matière éclairée par le monde (roche, poussière, pétale) ; sans = lueur Neon, réservée à l'énergie.
- `AttackFx.puff` sert aussi à l'éclat des monstres (téléportation, fuite : `emitBurst`). Budgets de pièces inchangés.
- Non testé : vrai combat, mouvement en direct, modes Réduits et Performance, mobile.

### Fiche au survol, bandeau compact, voie gardée (22/12/2026, demandes du porteur) — testé en Play (1 joueur), **à valider par le porteur**
- **Fiche de stats** (`MonsterInspectController`, `UI/MonsterCard`) : curseur sur un monstre posé (dégâts, recharge, dégâts / s,
  portée, niveau, mutation) ou un ennemi / boss (PV, vitesse, résistance, dégâts à la base, capacité) ; tactile : toucher, 4 s.
  Lecture seule, aucun remote : attributs `ENEMY_ATTRIBUTES` (`Hp`, `MaxHp`, `Speed`, `Armor`, `Damage`) et `DEFENDER_LEVEL`
  écrits par le serveur, tags `BattleEnemy` / `BattleDefender` ; visée par boîte (`Modules/RayBox`, pur, testé).
- **Bandeau des vagues** réduit (360 px, une ligne, « Quitter » dedans) ; la capacité du boss se lit dans sa fiche.
- **S'éloigner ne libère plus la voie** (`LEAVE_DISTANCE` / `LEAVE_GRACE` supprimés) : la partie continue jusqu'à « Quitter »,
  la libération de la base ou le départ. L'anti-farm du mode Infini (30 min sans action ni déplacement) reste.
  « Quitter » ne ramène au point de départ que près de sa base (`RETURN_DISTANCE`). Non testé : plusieurs joueurs.
- **Fiche au toucher corrigée** (23/12/2026) : elle visait 58 px sous le doigt (même piège que le grappin, étape 2). Testée en Play sur
  téléphone simulé (monstre de test) ; non testé : vrai téléphone, vrai combat.

### Équilibrage « 10 h de jeu », étape 1 (22/12/2026, plan validé : [`docs/progression-plan.md`](docs/progression-plan.md)) — testé en Play, **à valider par le porteur**
- **Pièces** : Légendaire 250, Mythique 400, Secret 1 500 ; `ZoneDef.coinMultiplier` (Forêt × 1, Désert × 2,5) multiplie
  chaque capture. Désert : 1 500 pièces + vague 15 de Campagne (10 avant le 22/12/2026).
- **Îles à débloquer** (`WorldAreaDef.unlock`) : selon la **meilleure vague de Campagne validée** (22/12/2026, demande du
  porteur ; avant : captures totales) : Bois sombre vague 5, Arbre-mère vague 20 (`requiredWave`). Aucun champ de
  sauvegarde de plus (`bestWave` ; une défaite ne referme rien). On peut s'y promener, mais ses monstres (attribut
  `RequiredWave`) ne s'accrochent pas : refus serveur (`ZoneService.canHook`), visée rouge « 🔒 Vague N en Campagne »
  (attribut joueur `BestWave`, mis à jour par `BattleNet.WaveCleared`). Menu Test : « +5 vagues de Campagne (record) ».
  Testé en Play (1 joueur) : refus, vague 1 réelle -> record 1, annonces à 5 et 20, accroche au Bois sombre.
- **Réapparition par île** (`WorldAreaDef.spawnInterval`, facultatif, divisé par le nombre de joueurs sur l'île) : plus utilisée
  depuis que toutes les raretés vivent partout (avant : 90 s à l'Arbre-mère).
- **Défaite en campagne** : reprise juste après le dernier palier de 10 vagues (`BattleRewards.checkpointWave`), plus à la vague 1.
- **Corrigé** : les Ruines et l'Arbre-mère n'avaient aucun monstre (la roche sous ces îles, à la hauteur du sol d'une île
  plus basse, était prise pour un obstacle). `MonsterService.standsOnGround` compare chaque pièce au sol de son île.
- **Monstres hors des murs** (22/12/2026, **pas encore testé en Play**) : sur la nouvelle map, apparition, téléportation et
  marche testent le volume du monstre contre le décor solide du monde (`isSpotBlocked`, `GetPartBoundsInBox`), plus seulement
  les noms de pièces (`OBSTACLE_NAMES`). Arrivée d'un coup : place entière + sol de l'île dessous (`canArriveAt`) ; aucun
  point libre = pas de téléportation. Un décor à traverser doit donc être en `CanCollide = false`.
- Vérifié en Play (MCP, 1 joueur, à valider par le porteur) : refus et ouverture des îles (anciens seuils en captures), gains exacts,
  4 îles peuplées, réapparition en 90 s, défaite à la vague 3 -> vague 1. Non testé en jeu : défaite au-delà de la
  vague 10 (test Lune seulement), plusieurs joueurs, affichage du cadenas de visée, Désert (absent de la map).

### Économie recalibrée (23/12/2026, demande du porteur) — simulée, testée (Lune) et en Play (1 joueur, MCP), **à valider par le porteur**
- **Remplace tous les prix et gains cités ailleurs dans ce fichier.** Règles, mesures et hypothèses : `docs/progression-plan.md`.
- **Constat** : le joueur moyen simulé finissait en 3 h 20 au lieu de 8 h 15, puis accumulait des pièces sans usage.
- Mondes : × 1 / 2,5 / 5 / 10 / 20 / 40 ; ouverture = prix du grappin (montants : section « 20 vagues par zone »).
- Base, niveaux 3 à 8 (le 2 est offert) : 800 / 3 000 / 12 000 / 45 000 / 130 000 / 350 000. Niveaux des monstres : gratuits
  depuis le même jour. Grappins : `GrappleConfig.UPGRADE.BASE_COST` de 40 à 8 000. Œufs : 1 500 (familier), 3 000 (monture) : *plus de prix en pièces depuis le 26/12/2026*.
- Campagne : 20 + 0,6 × force² ; palier : 500 × numéro². Infini : gains selon le niveau au carré.
- Missions : payées en Étoiles depuis le 27/12/2026 (voir « Quêtes »), plus en pièces × monde.
  `Pull3` devient `Pull1`.
- Combat, difficulté de capture, chances d'apparition et de tirage : **inchangés**.
- Vérifié en Play : achat des mondes (portails), grappins, base 2 à 8, niveaux de monstres et œufs au prix exact, refus ; captures, boss 1 à 3,
  missions et palier d'événement à × 1 et × 40 (affiché = versé). Non testé : paliers de Campagne, Infini, × 2,5 à × 20, sauvegarde réelle, mobile.
- **Changer un prix ou un gain = relancer `economy_sim`** ; 4 tests Lune bornent la progression.

### Verrou par zone, Bestiaire sans taux (27/12/2026, demande du porteur) — testés en Play, **à valider par le porteur**
- **Équilibrage d'avant remis le 28/12/2026** (demande du porteur) : EXP de capture de 10 (Commun) à 1 500 (Secret), séries et parfaites plafonnées à +50 % chacune, aucune
  limite de Secret vivants. Un essai du 27/12 (EXP resserrée, plafonds à +25 et +35 %, un seul Secret vivant par monde) a été retiré : ne pas le remettre sans demande.
- Simulé, fin de la vague 120, sans le verrou : joueur moyen 6 à 8 h, chasseur de rares ~3,3 h, avec Game Passes et Astral-Nexus ~2 h. Essais retirés : `docs/progression-plan.md`.
- **Bestiaire sans aucun taux** (même jour, demande du porteur) : ni chances d'apparition, ni chances de mutation. Les œufs et le coffre étoilé affichent
  toujours les leurs (obligatoire : objets aléatoires payants).
- **Verrou par zone** (même jour, demande du porteur) : les 20 vagues d'un monde ne se jouent que s'il est débloqué. Sinon, retour à la préparation avec un
  message, et les 10 dernières vagues accessibles se rejouent (`BattleRewards.playableWave(vague, ZoneConfig.countOpen(...))`, pur, testé). Débloquer le
  monde fait reprendre à sa première vague (`ZoneService.tryUnlock`), même en pleine vague (`lane.savedWave`). Record et gains gardés. Infini inchangé.
  Menu Test : débloquer les zones avant de sauter à une vague de plus de 20.
- **Testé en Play** (28/12/2026, place d'essai sans la map, 1 joueur, MCP, PC) : vague 20 gagnée sans le Désert -> message, retour à la 11, relecture 11 à 18 ; Désert payé 1 500 pièces
  au portail en pleine vague 18 -> vague 21 juste après ; Bestiaire : aucun taux dans les 117 textes. Non testé : borne du parcours, relecture jusqu'à une
  2e victoire à la 20, défaite avec un monde verrouillé, les autres mondes, sauvegarde réelle, téléphone.
- **Écarté par le porteur** : Secret garanti après 45 min sans en capturer.

### 20 vagues par zone, niveaux automatiques, gains de capture (23/12/2026, demandes du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
**Remplace ce qui est dit ailleurs** sur les vagues, les conditions d'ouverture, les niveaux achetés et les prix des mondes.
- **Campagne** : 20 vagues par zone (`CampaignConfig`, `ZoneConfig.requiredWave`). Slimes 1 à 20, **Titan, Roi des slimes à la 20 seulement** ;
  gobelins 21 à 40, Chef de guerre à la 40 seulement ; Gelés 41 à 60, Colosse du blizzard à la 60 ; trois autres familles jusqu'à la 120, types habituels dès la 121. **Le boss arrive dans la vague** (à 60 %), plus de phase
  « Boss » : la vague est validée quand tout est éliminé ou passé. `BattleDifficulty.campaignStrength` convertit la vague en force
  (20 -> 15, 40 -> 20, 60 -> 25, 80 -> 35, 100 -> 45) ; les pièces et les primes de palier suivent cette force.
- **PV des boss de Campagne** (23/12/2026, signalé par le porteur : 9 PV contre 23 pour un slime ; simulé et testé (Lune), **pas encore en Play**) :
  `BOSS_HP_MULT_START` = 1,5 (47 PV à la vague 1), vitesse × 0,4 au début puis × 0,8 (`BOSS_SPEED_*`). Un test Lune exige un boss au moins
  25 % plus résistant que tout ennemi de sa vague.
- **Ouvertures** : 3e île au quart de la zone, 4e île à la moitié (Forêt 5 / 10, Désert 25 / 30, Glace 45 / 50, Volcan 65 / 70, Ciel 85 / 90,
  Dimension 105 / 110) ; zone suivante à la fin (20, 40, 60, 80, 100).
- **Borne de déblocage** (`World/ZoneUnlockButton`, tag `ZoneUnlockButton`) sous l'arche de départ de chaque parcours, sauf la Forêt : prix et
  vague affichés, rouge / or / vert. `LobbyService` revérifie la distance et appelle `ZoneService.tryUnlock`.
- **Niveaux automatiques et gratuits** (`BaseService.grantXp`, `MonsterLevelLogic.addXp`) : l'EXP d'une capture va en entier à l'espèce capturée,
  et une 2e fois, partagée, aux monstres posés sur la base. `RequestMonsterUpgrade` supprimé ; la fenêtre du mécanicien ne fait qu'afficher.
  Champ `speciesXp` (sans migration) ; l'ancienne réserve `monsterXp` est versée une fois à l'équipe. `XP_GROWTH` = 1,8.
- **Prix** (les niveaux ne coûtent plus de pièces) : mondes et leurs grappins 1 500 / 30 000 / 60 000 / 120 000 / 270 000. Joueur moyen simulé :
  0,5 / 0,9 / 2,05 / 3,4 / 5,8 h.
- **Première capture** d'une espèce ou d'une mutation : gain de base (pièces et EXP) payé une fois de plus (`EconomyConfig.FIRST_*_BONUS`).
  `RewardService` appelle `BestiaryService.record` et `MutationService.record` (elles n'écoutent plus `Captured`).
- **Carte des gains** (`UI/CaptureGainsHud`, `ProgressEvent "CaptureGains"`) : pièces, EXP, bonus, barre d'EXP qui monte, niveaux gagnés par l'équipe.
- **Bestiaire** : onglets par zone avec découverts / total, niveau sur chaque vignette, EXP vers le niveau suivant. **Grappins** : « actuel → suivant (+x %) ».
- Vérifié : borne du Désert (deux refus, achat exact, état vert) et emplacement des cinq ; captures avec bonus d'espèce et de mutation ; montée de
  niveau d'un monstre posé ; vagues 1, 2 et 20 avec leur boss, validées ; Bestiaire, Grappins, mécanicien. Non testé : achat aux 4 autres
  bornes, vague 40, passage de niveau de l'espèce capturée vu à l'écran, mobile, plusieurs joueurs, sauvegarde réelle.

### Puissance par zone, disparition des monstres, relance auto, retour à la base (23/12/2026, demandes du porteur) — simulé et testé (Lune), testé en Play (1 joueur, MCP), **à valider par le porteur**
- **Puissance par zone** (`BattleConfig.ZONE_POWER` = 3) : un monstre frappe 3 fois plus fort que son équivalent de la zone précédente. Commun niv. 1 :
  50 en Forêt, 150 au Désert… 12 150 dans la Dimension. Toute l'échelle a été multipliée par ~6 (dégâts et `ENEMY_HP` = 188), sans effet sur l'équilibre.
- **Rattrapage par le Bestiaire seulement** (`Modules/ZonePower`, pur, testé) : collection complète d'une zone (`claimedCollections`) = ses monstres prennent
  le rang de la zone suivante, en chaîne. Attribut `DefenderRank`, mis à jour tout de suite sur les monstres posés (`BestiaryService.CollectionCompleted`).
- **PV des ennemis** : `BattleDifficulty.zoneFactor`, × 1 jusqu'à la vague 20, puis × 3 par zone, en montée régulière ; vaut aussi pour l'Infini.
  Équipe Forêt complète, simulée : niv. 5 -> vague 43 (objectif 66 à 82 avant), niv. 10 -> 58 ; Infini niv. 5 : 8 min 30 (14 min avant).
- **Disparition** : `SpawnConfig.LIFETIME` 180 s, 300 s pour Légendaire et mieux ; jamais accroché, 30 s de sursis après une capture ratée.
- **Auto** (bouton du bandeau de Campagne, `settings.autoRetry`, coupé par défaut) : après une défaite, reprise au dernier palier après 5 s ; s'arrête
  après 30 min d'inactivité. Partie moyenne simulée avec Auto : Désert 0,5 h, Glace 1,1 h, Volcan 2,3 h, Ciel 4,5 h, Dimension 5,3 h (7,1 h sans Auto).
- **🏠 Base** (HUD, `RequestReturnToBase` sans argument) : devant sa base ; refusé sans base ou pendant une capture, 5 s entre deux.
  `MenuEntry.action` = bouton du HUD sans fenêtre.
- Vérifié en Play : bouton 🏠 (retour depuis la Forêt, refus sans base et en capture) ; rang 1 -> 2 d'un monstre posé à la fin de la collection (vraie
  capture) ; durées 180 / 300 s, accroché gardé, sursis de 30 s ; défaite vague 15 -> reprise auto vague 11, Auto coupé pendant le compte à rebours.
  Non testé : mobile, plusieurs joueurs, sauvegarde réelle, arrêt d'Auto après 30 min, éclat de disparition vu à l'écran, rangs 3 à 6 en combat.

### Mutations des monstres (22/12/2026, étape 3 du plan de progression) — testé en Play (1 joueur), **à valider par le porteur**
- **Tirage serveur à l'apparition** (`MonsterService.createMonster`, attribut `Mutation`) ; chances sur 1 000 dans
  `MutationConfig`, calculées par `MutationLogic.odds`, plus affichées dans le Bestiaire (27/12/2026). Jamais liées aux Robux.
  Doré 4 % (pièces × 2, +15 % dégâts), Géant 3 % (× 1,5, +25 %, taille × 1,4 sans dépasser 24 studs), Givré 2,5 % (× 1,5,
  ralentit de 20 %, boss 10 %, 1,5 s), Ardent 2,5 % (× 1,5, brûle 60 % du coup en 3 s), Spectral 1 % (× 3, ignore la
  résistance), Prismatique 0,3 % (× 5, +75 %). Les effets ne se cumulent pas, un nouveau coup les prolonge.
- **Collection** : champs `mutations` et `activeMutations` du profil (sans migration). La première mutation d'une espèce
  s'active seule ; ensuite le joueur choisit dans le Bestiaire (`RequestSetMutation`, `MutationService` : possession
  vérifiée, débit limité). Un monstre déjà posé change tout de suite (`ActiveChanged` -> `BattleService`).
- **Visuel** : teinte / transparence / taille par `MonsterBuilder` (serveur) ; particules et lumière locales par
  `Effects/MutationFx` (coupées en effets réduits). Aucun nouveau modèle 3D.
- Équilibrage (simulateur, forêt niv. 5, équipe entière de même mutation) : vague 34 sans mutation, 36 à 39 avec une
  mutation courante, 43 en Prismatique. Un test Lune borne l'écart à 20 vagues.
- Menu Test : mutation au choix pour l'apparition, « Toutes les mutations ». Non testé : plusieurs joueurs, sauvegarde
  réelle, effets réduits, écran mobile. La fenêtre du mécanicien compte la mutation active dans les dégâts (24/12/2026 ; rendu testé en Play avec un état simulé, **à valider par le porteur**).

### Forêt : toutes les raretés partout, EXP de monstre, collines et décor (22/12/2026, demande du porteur) — testé en Play (1 joueur), **à valider par le porteur**
- **Peuplement par palier** : `SpawnConfig.TIERS` (Beginner / Intermediate / Advanced / Landmark) fixe le cap, les poids par
  rareté (sur 1 000) et l'EXP ; `WorldAreaDef.tier` remplace `monsters` / `maxMonsters`. **Tous les monstres de la zone vivent
  sur chaque île.** Caps : Clairière 16, Ruines 14, Bois sombre 12, Arbre-mère 12 (avant : 6 / 5 / 4 / 2). Légendaire et mieux :
  3 % / 5,5 % / 14 % / 25 %. Le délai de 90 s de l'Arbre-mère est retiré. `Modules/SpawnLogic` = même calcul pour le tirage et le
  les tests (plus affiché au Bestiaire depuis le 27/12/2026). `MonsterDef.spawnWeight` ne sert plus qu'à l'ancienne map.
- **EXP de monstre** (`monsterXp`, sans migration) : réserve commune à toutes les espèces, gagnée à chaque capture
  (`MonsterLevelConfig.CAPTURE_XP` : 10 à 1 500 selon la rareté, × 1 / 1,25 / 1,5 / 2 selon l'île, attribut `XpMultiplier`),
  dépensée au mécanicien. Un niveau coûte **pièces + EXP** ; l'ancienne condition « N captures de l'espèce » est supprimée
  (il faut toujours avoir capturé l'espèce une fois). Menu Test : « +5 000 EXP de monstre ».
- **Aire = disque + rectangles** (23/12/2026) : `WorldAreaDef.extensions` (`Modules/SpawnShape`, pur, testé) ajoute un rectangle de sol
  au disque mesuré d'une île ; utilisé pour l'éperon du Sommet des Montagnes glacées (76 × 224), qui a
  16 monstres au lieu de 12 (`WorldAreaDef.maxMonsters`, remplace le maximum du palier).
- Monstres immobiles s'il n'y a aucun joueur à moins de 220 studs (économie serveur).
- **Map** : refaite de zéro ensuite, voir « Forêt enchantée refaite ». Non testé : plusieurs joueurs, mobile, capture d'un Wyrm sur la Clairière, rythme réel de l'EXP.

### Forêt enchantée refaite de zéro (22/12/2026, d'après une image du porteur) — testée en Play (1 joueur, MCP), **à valider par le porteur**
- Même méthode que le Désert : grande île à 3 niveaux (Clairière → terrasse et Ruines → Arbre-mère), Bois sombre à part, îlot du
  Sanctuaire sans monstres, 3 escaliers, 4 ponts-racines ; arbre géant creux (salle, tableau traversable, trappe, salle secrète,
  échelle), îlots lointains et brume verte (`Backdrop`, hors de `Island`). Identifiants d'îles et de secret inchangés.
- Outils : `tools/studio/build_forest.luau`, `build_forest_decor.luau`, `build_forest_grass.luau` (dans cet ordre) ; copie de
  l'ancienne : `assets/map-backups/EnchantedForest_v2_loop_islands.rbxm`. Détail et mesures : `docs/map-log.md`.
- `LobbyService` : emprise par île, plus par monde (celles de la Forêt et du Désert se chevauchaient : mauvais point de retour).
- **`Terrain.GrassLength` n'est pas modifiable en jeu** (erreur qui arrêtait `SkyController`) : `grassLength` supprimé ; l'herbe de
  la Forêt est enfoncée de 1,4 stud dans le sol pour paraître plus courte.

### Une fuite spéciale par monstre (22/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- `EscapeConfig` (pur, testé) : une méthode par monstre, utilisée quand un joueur approche (`Flee` / `Blink`) et par **tous** les
  monstres après une capture ratée. Il remplace `blinkDistance` / `blinkCooldown` de `MonsterDef`. Un nouveau monstre doit y avoir
  une entrée (test Lune). Trois modes :
  - `Run` (course spéciale, avec pauses pour viser) : Spore-Fox Zigzag, Sapling-Turtle Toupie-carapace,
    Brier-Boar Charge en ligne droite puis essoufflé ;
  - `Arc` (trajet jusqu'à un point libre, par-dessus ou sous le décor) : Falotin plane, Bramble-Bunny tunnel (butte de terre),
    Rune-Owl grand vol, Elderwood-Stag bond, Sylva-Stag petits bonds, Primordial-Wyrm envol. Cerf et Wyrm ne se
    téléportent plus ;
  - `Blink` (téléportation qui laisse des leurres locaux, non visables, sans nom) : Grimopaille 1. Fuites du Désert : voir `EscapeConfig`.
- Serveur : `MonsterService` décide du trajet (`Modules/EscapeLogic`, pur) et écrit l'attribut `Escape` ; la hitbox suit le vol,
  donc le monstre reste accrochable en l'air. Accroché en plein trajet, il s'arrête, puis reprend s'il s'échappe.
- Client : postures dans `MonsterVisualsController` (`escapeOffset`), traînées, ondes, butte et leurres dans `Effects/EscapeFx`.
- Vérifié : les monstres de la Forêt (trajet, hauteur, retour au sol, rendu à l'écran), Wyrm interrompu en vol, aucun effet
  restant, aucune erreur. La capture ratée était simulée (`IsHooked` posé à la main). Non testé : vraie capture au grappin, les
  4 monstres du Désert (absent de la map), plusieurs joueurs, mobile, équilibrage de la difficulté à viser.

### Parcours à la place des ponts (22/12/2026, demande du porteur) — Forêt et Désert construits, **à tester par le porteur**
- Les ponts hub -> monde deviennent des **parcours**, un monde à la fois, quand on travaille sur sa zone (**les six sont faits**). Une mécanique par monde : Forêt ★ champignons rebondissants, Désert ★★ dalles qui s'effondrent,
  Glace ★★★ glace qui glisse, Îles célestes ★★★★ nuages mobiles et vent, Volcan ★★★★★ lave et geysers, Dimension
  ★★★★★★ plateformes qui apparaissent / disparaissent. Les 4 ponts-racines de la Forêt restent des ponts.
- **Terminer le parcours débloque le portail du hub** (en plus du déblocage de zone) et verse une prime unique
  (`ZoneConfig.world.parkour.reward`, Forêt 150 pièces). Champ `parkoursDone` (sans migration). Parcours absent ou
  incomplet dans la map = portail laissé ouvert (avertissement dans l'Output).
- `ParkourService` : aucun remote ; position vérifiée 10×/s dans les volumes `ParkourCheckpoint` (`WorldId`, `Index`),
  validés dans l'ordre (`Modules/ParkourLogic`, testé). Chute -> dernier checkpoint (`getRespawn`, lu par `LobbyService`).
- `ParkourController` : rebond (tag `ParkourBounce`, attribut `Power`) appliqué par le client, vertical uniquement ; dalles
  qui s'effondrent (tag `ParkourCrumble`, attributs `Delay` et `Respawn`) : chaque joueur a les siennes, rien n'est envoyé.
- Zone verrouillée : le parcours ne compte pas (message au départ). Ordre : débloquer au portail, finir le parcours, voyager.
- **Volcan** (23/12/2026, **parcours validé par le porteur**) : geysers et lave (tags `ParkourGeyser`, `ParkourLava`, client `Effects/ParkourHazards`),
  700 studs, 6 checkpoints, prime 900 pièces. `ZoneConfig.PREVIEW_PARKOURS` (vide) : parcours d'un monde sans zone, sans prime.
- **Zone `Volcano`** (23/12/2026, à valider) : 12 000 pièces + vague 25, × 6, îles et secret branchés, 10 monstres depuis le 23/12/2026
  (section « Trois derniers mondes »). Grondement des geysers : `GeyserRumble` (publié).
- Désert : prime 375 pièces ; `ZoneConfig.world` y a encore `areas` et `secrets` vides (pas de monstres ni de secret).
- Générateur : `tools/studio/build_parkour.luau` (`build(id)`, `audit(id)` : portée des sauts en marchant, faces
  superposées). Sens unique (hub -> île) ; retour par le portail de l'île. Menu Test « Débloquer les zones » ouvre aussi
  les portails à parcours.

### Trois derniers mondes et faunes du Volcan et du ciel (23/12/2026, d'après les images du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **Zones** (`ZoneConfig`) : `FrozenMountains` (5 000 pièces + vague 20, × 3,5), `SkyIslands` (25 000 + vague 35, × 11),
  `MysteryDimension` (dossier `ForgottenDimension`, 40 000 + vague 45, × 12). 4 lieux et une salle secrète chacune, parcours, ciel et lumière.
  Vagues des îles 23 / 28, 38 / 42, 48 / 52 : proposées par l'assistant. Générateur : `tools/studio/build_upper_worlds.luau`.
- **Parcours** : Glace ★★★ (`ParkourIce`, élan gardé), Ciel ★★★★ (`ParkourCloud`, `ParkourWind`), Dimension ★★★★★★ (`ParkourPhase`), simulés par
  `Effects/ParkourPlatforms`. Dalles voisines : décalage de **−1,25 s** (la vague avance avec le joueur ; à +1,25 s le saut était quasi impossible).
- **Monstres du Volcan** (10) : Ember-Salamander et Cinder-Puff (Commun), Magma-Toad et Obsidian-Imp (Peu commun), Basalt-Crab et Brimstone-Hound (Rare),
  Magma-Hound (Épique), Crater-Golem (Légendaire), Meteor-Hydra (Mythique), Frostfire-Lich (Secret ; renommé, « Karthus » vient d'un autre jeu).
- **Cinder-Puff et Crater-Golem** (23/12/2026, d'après deux planches du porteur) — testés en Play (1 joueur, MCP), **à valider par le porteur** :
  `build_cinder_puff.py` (échelle 1.45, 4,4 studs, 3 546 triangles, `Wander`, `Hop`) et `build_crater_golem.py` (échelle 1.75, 11 studs,
  12 692 triangles, `Flee`, `Gallop` lent). Fuites « Boule de cendre » (`Roll`) et « Bond du volcan » (`Leap`, 24 studs) ; effets d'attaque du golem.
  Clips de capture à chacun (`capture/upper_poses.py`). Vérifié : maillages, textures, pieds au sol, articulations, captures réelles (joueur
  simulé, Fil du destin niv. 10), une touche ratée (golem), fuites après échec, aucun reste. Non testé : champ de bataille, vrai
  niveau de difficulté, fluidité vue en mouvement, mobile, plusieurs joueurs.
- **Frostfire-Lich agrandi de 25 %** (25/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, **nouvelle taille à valider**) : 33 studs, hitbox 20 × 33,1 × 17,5,
  mêmes maillages publiés, cotes du JSON × 1,25 (échelle 8.125), scène à 31 studs (`LICH` dans `capture/upper_poses.py`), onde de choc élargie. Points libres :
  52 à 63 % selon l'île (60 à 69 % avant). Vérifié : pieds au sol, capture réussie (Fil du destin niv. 10), fuite après échec. Non testé : champ de bataille,
  mutations, mobile, plusieurs joueurs.
- **Monstres des Îles célestes** (6) : Cloud-Lamb (Commun), Sunbeam-Dove (Peu commun), Tempest-Pegasus (Épique), Marble-Lion (Légendaire), Constellation-Seraph (Mythique),
  Galaxy-Dragon (Secret). Aucun Rare. Une rareté absente est répartie sur les autres (chances affichées exactes).
- **Sunbeam-Dove** (23/12/2026, d'après une planche du porteur) — code et modèle faits, **pas encore testée en Play** :
  `build_sunbeam_dove.py`, échelle 1.5, 5,8 studs avec les ailes, 9 900 triangles, `Wander`, `Fly` ; fuite « Rayon de soleil » (`Soar`) ;
  capture : clips des volants (Rune-Owl).
- Même chaîne que la Forêt, aides dans `tools/blender/world_kit.py` ; ids publiés dans `mesh/mesh_ids.json` et `docs/map-log.md`. Fuite, effets
  d'attaque et scène de capture pour chacun ; clips propres : Basalt-Crab, Obsidian-Imp, Frostfire-Lich, Galaxy-Dragon (`capture/upper_poses.py`).
- **Vérifié** : parcours finis par un robot (36 s, 66 s avec 5 chutes, 45 s), chemins calculés vers les lieux et secrets, captures réelles de
  6 espèces, Galaxy-Dragon échappé avec un grappin niv. 1, 47 à 59 images/s dans Studio. **Non testé** : capture des 7 autres espèces jusqu'au
  bout, marche réelle sur les îles, prime des secrets, mobile, plusieurs joueurs, équilibrage, animations vues en mouvement.

### Faune des Montagnes glacées (23/12/2026, d'après cinq planches du porteur) — testée en Play (1 joueur, MCP), **à valider par le porteur**
- 5 monstres sur 10 (`tools/blender/build_<monstre>.py`) : **Snowball-Penguin** (Commun, 4,5 studs, `Wander`), **Frost-Fox** (Rare, 6,2, `Flee`),
  **Glacier-Mammoth** (Légendaire, 10,8, `Flee`), **Frost-Corsair** (Mythique depuis le 23/12/2026, choix du porteur, 8,9, `Blink` ; renommé, le nom de la planche venait d'un
  autre jeu), **Aurora-Phoenix** (Secret, 25 de haut, 28 d'envergure). Échelles 1.1 / 1.55 / 2.6 / 2.2 / 6.2, 3 000 à 19 900 triangles.
- Manquent (planches à venir) : 1 Commun, 2 Peu communs, 1 Rare, 1 Épique.
- Fuites : boule de neige, zigzag, charge, équipage fantôme, envol. Captures : Fox et Mammoth = clips des quadrupèdes (trompe = alias de
  la tête) ; les trois autres ont les leurs (`capture/ice_poses.py`).
- `mesh_kit.setup(..., grain=)` : affaiblit le grain des textures, utile pour un monstre blanc.
- Vérifié : maillages, textures, pieds au sol, 4 îles peuplées, une vraie capture de chacun (joueur simulé, Fil du destin niv. 1), dont
  une touche ratée sur le phénix, fuites, aucune erreur. Non testé : effets d'attaque à l'écran, champ de bataille, mobile, plusieurs joueurs.

### Indicateur de difficulté de capture (24/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **FACILE / MOYEN / DIFFICILE / EXTRÊME** (et IMPOSSIBLE depuis le 25/12/2026), jamais de pourcentage : au-dessus du monstre visé (`UI/GrappleHud`, souris et tactile) et sur le
  panneau de capture (`UI/DifficultyBadge`). Même calcul des deux côtés : `CaptureLogic.levelFor` (pur, testé) ; en capture, le niveau vient du serveur.
- **Mesure** : `CaptureLogic.effort` = part des clics (7/s) que la résistance du monstre annule, avec les vraies stats (grappin, niveau,
  rareté, zone). Un test Lune la compare aux chances simulées. Seuils, libellés, couleurs : `CaptureConfig.DIFFICULTY_LEVELS`.
- **Réglages** : grappin = `GrappleConfig` ; monstre = `CaptureConfig.MONSTER_RESISTANCE` (par espèce, vide = 1). **Il change la vraie
  capture**, pas seulement l'affichage. Table vide : mini-jeu inchangé.
- **Message « Monstre trop difficile »** : après la fuite seulement, si le serveur envoie `weakGrapple` (6e valeur de « Ended ») : niveau
  DIFFICILE ou EXTRÊME et joueur qui a vraiment cliqué (`isGrappleToBlame`). Annulé si une nouvelle capture commence.
- Vérifié : badge mis à jour à l'amélioration, fuites avec et sans clics, capture réussie, téléphone simulé. Non testé : vrai mobile, tablette,
  plusieurs joueurs. Manette : pas de badge en visée (elle n'a pas d'affichage de visée), badge du panneau seulement.
- **Pièges MCP** : `screen_capture` ne montre pas les `BillboardGui` en `AlwaysOnTop` ; le simulateur de téléphone garde `MouseEnabled` vrai,
  donc le bouton TIRER y reste masqué.

### Huit retours du porteur (25/12/2026) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- **IMPOSSIBLE** : 5e niveau de difficulté, à la place d'EXTRÊME quand même un joueur parfait échoue (`CaptureLogic.isPossible`, `shownLevelFor`).
  Affichage seul, on peut toujours tenter. Un test Lune exige 0 % pour le joueur expert simulé.
- **Clavier** : un `KeyCode` est une position QWERTY. Toute lettre affichée passe par `UI/KeyLabel` (`GetStringForKeyCode`) : la touche Q s'affiche « A » en AZERTY.
- **Mode Infini** fermé jusqu'à la vague 10 de Campagne (`InfiniteConfig.REQUIRED_WAVE`, seuil choisi par l'assistant) : refus serveur, carte grisée, annonce.
- **Pendant une capture** : fenêtre fermée, boutons, case du grappin et invites (`ProximityPrompt`) masqués ; `RequestEquipGrapple` refusé par le serveur.
- **Tri par puissance** (dégâts / s : niveau, mutation, rang de zone ; `BattleLogic.power`, `sortByPower`) : fenêtre d'un socle (par défaut) et Bestiaire.
- **Tutoriel** : les objectifs 1 à 3 expliquent les portails ; depuis un monde, le repère vers la base ou un magasin montre le portail de retour.
- **TIRER** : place dans `UI/TouchLayout`. Doigt détecté par `PreferredInput`, plus par `TouchEnabled`.
- **Performances** : `Effects/Culling` (liste des éléments proches, champ de la caméra). Décor et monstres hors champ non animés, monstres lointains
  moins souvent (client et `MonsterService`), pièces des parcours lointaines toutes les 0,4 s. Scripts client en Forêt : 3,33 -> 1,59 ms par image ; au hub :
  2,23 -> 1,48. Serveur en Forêt : 1,71 -> 0,96. Dans Studio sur PC : à garder comme ordre de grandeur.
- Non testé : vrai appareil, plusieurs joueurs, déblocage de l'Infini en jeu, manette, fenêtre d'un vrai socle (vue avec un état simulé), geysers, nuages et glace après l'optimisation.

### Map chargée à 600 studs, grappin conseillé, meilleure équipe (25/12/2026) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- **Streaming** : `StreamingTargetRadius` 1024 -> 600, dans `default.project.json` (le modifier là, Rojo l'écrase dans Studio). Mesuré dans Studio sur
  8 directions : hub 365 k -> 95 k triangles, Forêt 770 k -> 496 k, appels de dessin 551 -> 381 en Forêt. Au-delà, les mondes
  sont remplacés par des silhouettes SLIM (section suivante).
- **Grappin conseillé** : sous IMPOSSIBLE, « Conseillé : Harpon d'ambre niv. 2 » (`CaptureLogic.adviceFor`, pur, testé) : le grappin équipé amélioré s'il
  suffit, sinon le premier plus puissant, au niveau le plus bas qui ramène à DIFFICILE. Ne regarde ni la possession, ni le prix.
- **« ⭐ Meilleure équipe »** (bandeau hors combat, fenêtre d'un socle) : `RequestBattleAction("BestTeam")` sans autre argument, tout est recalculé par le serveur ;
  les plus gros dégâts / s (`BattleLogic.bestTeam`, pur, testé ; portée et zone non comptées), un monstre déjà posé garde son socle.
- Non testé : vrai mobile, plusieurs joueurs, conseil en visée tactile, bouton en mode Infini et dans la fenêtre d'un socle.

### Silhouettes au loin (SLIM) (25/12/2026) — vues en Play (1 joueur, MCP), **à valider par le porteur**
- Chaque `Worlds/<Id>/Island` est en `LevelOfDetail = SLIM` : Roblox en affiche une version simplifiée au-delà du streaming, les six mondes sont de
  nouveau à l'horizon depuis le hub. **Un seul modèle SLIM par monde** (83 modèles : 1 070 appels de dessin ; un par monde : 791).
- Décor animé hors de `Island`, dans `Worlds/<Id>/Live` (attribut `SlimFrom` = lieu d'origine). Outil `tools/studio/apply_slim.luau` : `removeLive(monde, lieu)`
  AVANT de régénérer un lieu, `apply()` après. `MonsterService` compte `Live` dans les obstacles.
- **Coût au hub** : sur PC, 5,2-6,3 -> 8,6 ms de GPU (~60 images/s dans Studio) ; téléphone simulé : 1,4 ms, 189 appels de dessin.
- Vérifié : décor de `Live` animé en Forêt. Non testé : vrai mobile, plusieurs joueurs, collisions des monstres avec `Live`, animation dans les autres mondes.

### Interface tactile refaite (25/12/2026, demande du porteur) — testée en Play (1 joueur, MCP, téléphone et iPad simulés), **à valider par le porteur**
- **`UI/TouchLayout`** : seul endroit où sont écrites les places des boutons du pouce droit, autour du saut de Roblox (`Main` grappin puis LANCER, `Side` ranger,
  `Upper` courir, `Outer` monture, `Pull` TIRER), téléphone et tablette. `bottomMargin` : hauteur d'un élément centré en bas (il remonte en portrait).
  Tout nouveau bouton tactile s'ajoute là. Avant : « Courir » était posé sur le bouton de saut, TIRER tout en haut.
- `UI/TouchActions` : boutons ronds Courir (vert = actif) et Monture ; remplacent ceux de `ContextActionService`. Masqués pendant une capture.
- Menu : grille de tuiles, toucher à côté la referme. Objectif : titre seul, déplié 7 s à chaque nouvel objectif, au toucher ensuite.
- Fenêtres sur téléphone : presque tout l'écran, textes plus grands (échelle 0,58 à 0,68) ; Grappins et Combat ont une disposition compacte, boutons visibles sans défiler.
- **Bande du haut** (25/12/2026, demande du porteur : « l'UI prend la moitié de l'écran » ; **à valider**) : bandeau de combat (vie de la base dedans), barre du boss et
  pièces à la hauteur des boutons de Roblox. Calcul dans `TouchLayout.headerPlace` / `coinsRise` (`GuiService.TopbarInset`). Sur A06 en paysage, plus rien du bandeau sous
  la bande de 58 px. En portrait, bandeau sous les boutons du menu. Messages plus fins sur téléphone, sous le bandeau ; boutons du bas moins hauts. PC inchangé.
  Vérifié : A06 paysage et portrait, iPad paysage, PC ; vague 1 avec boss, « Quitter » touché dans la bande. Non testé : vrai téléphone, mode Infini, Dynamic Island.
- **Écran dégagé en combat** (25/12/2026, demande du porteur ; testé en Play, A06, **à valider**), tactile seulement : `Window.toast` montre un message à la fois (file, 2 s chacun si
  d'autres attendent, doublons ignorés) ; carte d'objectif et repère masqués pendant une vague (`GuidePanel.setInWave`), un nouvel objectif se déplie à la fin.
- **QTE plus petits sur téléphone** (25/12/2026, demande du porteur ; testé en Play sur iPhone 17 Pro simulé avec de faux messages du serveur, **à valider**) :
  bulle 61 px au lieu de 96 (`PHONE_BUBBLE_SIZE`), cercle et titre en proportion ; texte d'aide dans la bande du haut (il cachait la bulle). Tablette et PC inchangés.
- **Disposition du bandeau dynamique** (25/12/2026) : `BattleHud` passe de `layoutDesktop` à `layoutTouch` à tout moment (`TouchLayout.onChanged`), plus seulement au démarrage
  (en simulateur, il restait en version PC). Testé en Play : PC, puis bascule vers iPhone 17 Pro, vague 1 ; **à valider**.
- Combat : « Commencer », « Meilleure équipe » et « Auto » sur une ligne en bas au centre. PC et manette : disposition inchangée (PC revu).
- Vérifié : Galaxy A06 paysage et portrait, iPad paysage ; vraies accroches, QTE affiché, vague 1 lancée. Non testé : vrai téléphone, plusieurs doigts à la fois,
  bouton Monture, iPad en portrait et en capture, fenêtres Boutique, Options, base et socle, manette.
- Piège MCP : sur téléphone simulé, les clics sont décalés par l'encoche (+47 px en X en paysage, +46 en Y en portrait).

### Bouton « Hub » (25/12/2026, retour des testeurs) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **🌀 Hub** (HUD, à gauche de 🏠 Base) : `RequestReturnToHub` sans argument, `LobbyService` téléporte au spawn du hub depuis n'importe où ; refusé
  pendant une capture, 2 s entre deux voyages. Une partie en cours continue. Les portails de retour restent.
- Les boutons à part (Hub, Base, Test) portent maintenant leur nom sous l'icône. L'objectif « Prends une base » cite ce bouton.
- Vérifié : clic réel depuis la Forêt, bouton masqué et demande refusée en capture (attribut posé à la main), faux arguments et 20 demandes d'affilée.
  Non testé : téléphone, pendant une vague, sur un parcours, plusieurs joueurs.

### Taille des boutons, mode gaucher, vibrations (25/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, téléphone et iPad simulés), **à valider par le porteur**
- Options, sur écran tactile : boutons Petits / Normaux / Grands (× 0,85 / 1 / 1,2) et mode gaucher ; hors clavier-souris : vibrations. Champs `touchSize`,
  `leftHanded`, `vibration` de `settings` (sans migration), validés par `SettingsConfig` (testé).
- `TouchLayout.configure` : place et taille multipliées ensemble depuis le coin de l'écran, donc aucun chevauchement nouveau ; miroir à gauche.
- `UI/RobloxTouchControls` : déplace le joystick et le saut de Roblox (`TouchGui`) sans copier leurs scripts ; la zone tactile du joystick suit son
  cadre. Roblox réécrit ses valeurs quand l'écran change : elles sont relevées puis adaptées. Dépend des noms `JumpButton`, `DynamicThumbstickFrame`,
  `ClassicThumbstickFrame` : à revérifier si Roblox les renomme. En portrait, la zone du joystick prend toute la largeur (comportement de Roblox).
- `Effects/Haptics` (`HapticEffect`, téléphone et manette) : un choc à l'accroche, deux coups secs sur une touche ratée. Remplace `HapticService`.
- Vérifié en gaucher et Grands : joystick, saut, prise en main, TIRER affiché, vraie accroche, passage en portrait ; iPad gaucher et droitier. Non testé :
  vibration ressentie (vrai appareil), manette, joystick classique, plusieurs doigts, sauvegarde réelle.

### Un grappin par zone, acheté en pièces (22/12/2026, choix du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- `GrappleStoreConfig` (pur, testé) : Forêt = Crochet de liane (500 pièces), Désert = Harpon d'ambre (1 500), Glace = Grappin de
  givre (5 000), Volcan = Croc de braise (12 000), Îles célestes = Ancre astrale (25 000), Dimension = Fil du destin (40 000).
  Ordre des zones du plan de progression. Zone absente de `ZoneConfig` = « 🔒 Zone à débloquer » (les six
  zones existent depuis le 23/12/2026 : tous les grappins peuvent être vendus).
- `GrappleStoreService` : `RequestGrappleBuy(grappleId)`, vérifie zone débloquée, possession, solde, débit. L'échange de
  fragments demande aussi la zone débloquée. Grappins déjà possédés : gardés.
- **Équipé dès l'achat** (28/12/2026, demande du porteur ; **pas testé en Play**) : `InventoryService.addGrapple`, sauf pendant une capture.
- **Puissance** (attraction et clic) : × 1,5 par zone (1 / 1,2 / 1,8 / 2,7 / 4 / 6 / 9) ; un grappin neuf dépasse le précédent
  au niveau 10 (× 1,45).
- **Difficulté par zone** (`Modules/CaptureLogic`, pur, testé) : `CaptureConfig.DIFFICULTIES` vaut pour la Forêt ; ailleurs, les
  stats du joueur sont divisées par celles du grappin de la zone. Une nouvelle zone est donc équilibrée sans réglage.
- Simulé (hors jeu, joueur moyen), grappin de la zone : niv. 1 = Légendaire 100 %, Mythique ~15 %, Secret 0 % ; niv. 5 =
  Mythique 100 %, Secret ~15 % ; niv. 10 = Secret 99 %. Liane niv. 5 dans le Désert : Légendaire 9 %.
- L'**Invocation** ne donne plus de grappins : elle est réservée aux familiers et aux montures (section suivante).

### Familiers (22/12/2026, choix du porteur : « petits bonus ») — testé en Play (1 joueur, MCP), **à valider par le porteur**
- `PetConfig` / `Modules/PetLogic` (purs, testés) : 6 familiers (noms provisoires), un seul actif, bonus sur les captures
  uniquement, jamais sur la capture elle-même ni au combat : Peu commun +3 % pièces, Rare +5 % EXP, Épique +8 % pièces,
  Légendaire +11 % EXP, Mythique +15 % pièces, Divin +20 % EXP (au moins +1).
- **Invocation** (`GachaConfig`, bannière `Pets`, « Œuf de familier ») : *paiement remplacé le 26/12/2026* ; taux
  et pity inchangés (45 / 30 / 15 / 7 / 2,5 / 0,5 %, 60e tirage). Doublon -> fragments ; échange direct (`RequestSummonExchange`).
- L'échange d'un **grappin** contre des fragments est passé dans `GrappleStoreService` (prix dans `GrappleStoreConfig`).
- `PetService` : champs `pets`, `equippedPet` (sans migration), attribut `EquippedPet`, `RequestEquipPet` ("" = ranger).
- Client : `PetController` (menu « 🐾 Compagnons », suivi local de tous les joueurs jusqu'à 120 studs), `UI/PetsPanel`.
  Modèle : `ReplicatedStorage.PetModels.<id>` (Model avec `PrimaryPart`, face vers −Z) ; absent = cube de couleur.
- Vérifié en Play (22/12/2026, joueur simulé : 6 clics/s, ~0,6 s par touche, 5 % d'erreurs ; un essai par combat) : achat et refus
  (solde, doublon, zone verrouillée ou absente), tirage gratuit puis ×10, fragments, refus d'échange, activer / ranger, suivi, bonus
  pièces et EXP exacts. Départ niv. 1 : Commun 9 s, Rare 16 s, Légendaire échappé (69 s), Mythique échappé (19 s) ; Liane niv. 1 :
  Légendaire 28 s, Mythique 65 s. Non testé : échange réussi, sauvegarde réelle, plusieurs joueurs, mobile, Désert, Secret.
- **Modèles 3D** (23/12/2026, d'après les planches du porteur ; modèles validés) : 5 sur 6 **en jeu**, testés en Play (1 joueur, MCP),
  **rendu en jeu à valider par le porteur** (le 6e, Solarion : section suivante). `tools/blender/pets/build_<nom>.py` (+ `pet_kit.py`) -> `assets/pets/<nom>/` :
  Brindillou = `Sprig` (8 800 triangles), Gouttelin = `Droplet`, Ambrelune = `Ambermoon`, Cristalou = `Crystalou`, Nocturnin = `Nightwisp`.
  - **Chaîne** : `export_monster_mesh.py -- assets/pets/<nom>/mesh <Id> <Collection> 1.0 "" 1024 0.5 0.3` (0.3 = émission minimale d'un
    bloc Neon), publication, `mesh/mesh_ids.json`, puis `make_monster_mesh_data.py src/server/World/PetMeshData.luau` + les paires.
    Assets : 99469624206193, 106310214812132, 121186468061666, 106133615529759, 110783690906166. Cristalou et Gouttelin ont un atlas
    renforcé (`boost_atlas.py`, le hub délave les pastels) : images 105489067566295 et 83135154877677.
  - **En jeu** : `World/PetModelBuilder` publie `ReplicatedStorage.PetModels` ; chaque client les copie et les anime
    (`Effects/PetAnimator`, angles dans `Modules/PetMotion`). `PetDef.motion` : `Walk` (au sol : Brindillou, Cristalou) ou `Fly`.
    Vignettes dans la fenêtre Compagnons. Menu Test : « Familier suivant » (aperçu, rien n'est sauvegardé).
  - Non testé : plusieurs joueurs, vrai mobile, R6, monture + familier.

### Familiers jouables : Solarion, flair, lien d'affection (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP), **à valider par le porteur**
- **Invocation et Compagnons rouverts, familiers seulement** : `FeatureConfig.MOUNTS_OPEN = false` masque les montures (onglets, œuf) et le serveur
  refuse tirage, échange, choix et selle. Rouvrir quand leurs modèles 3D existeront.
  Prix, chances, pity et bonus inchangés.
- **Solarion** (`Sunling`, d'après une planche du porteur) : lion ailé, `build_solarion.py`, 12 100 triangles, asset 140203060509340, `Walk`. Groupes
  nouveaux dans `PetMotion` : `AngelL/R` (grandes ailes lentes), `Sun` (soleil de queue, porté par `Tail`).
- **Flair** (`PetConfig.sense`, règles pures dans `PetLogic`, `docs/pets-plan.md`) : `PetSenseService` choisit une cible par joueur et par seconde et l'envoie
  (`PetSense`, serveur -> client) ; aucun nouveau remote client -> serveur, aucune chance d'apparition changée. Le familier crie, montre une bulle, se
  place du côté de la cible ; à moins de 35 studs il fait un tour et reprend sa place. Silence au hub, en capture, sur un parcours, en Campagne et Infini.
  Option « Signaux du familier » (`settings.petSignals`).
- **Familiers masqués pendant une capture** (27/12/2026, demande du porteur : ils bouchaient la vue ; testé en Play, 1 joueur, MCP, PC, **à valider par le porteur**) : tous, sur l'écran du joueur qui
  capture seulement, jusqu'au retour de la caméra (`CaptureSceneController.isActive`). La joie du familier après une capture attend qu'il soit revenu.
  Vérifié : une vraie capture réussie et une fuite (Falotin, familier `Sprig`, joueur simulé), cœurs après le retour. Non testé : rendu à l'écran (fenêtre de Studio réduite), plusieurs joueurs, téléphone.
- **Lien** (`petBonds`, sans migration ; attribut `PetBondLevel`) : +1 par capture, +3 si c'était la cible signalée, +10 par doublon ; 10 niveaux, +5 studs de
  flair chacun ; récompenses visuelles aux niveaux 2, 4, 6, 8, 10 (`Effects/PetFx`, réduites avec les effets).
- Menu Test : « Donner tous les familiers », « +30 points de lien ».
- Vérifié : tirage gratuit puis refus du second, ×10 (13 500 pièces, fragments et lien exacts), refus (œuf, échange et choix de monture, familier non possédé ou
  inconnu, échange sans fragments), 2 vraies captures (joueur simulé ; bonus pièces et EXP exacts, +1 et +3 de lien), les 6 modèles affichés, flair des
  familiers Brindillou, Gouttelin, Solarion et Cristalou (lieu secret), option coupée, silence au hub, lien 10, rangement, réapparition, effets
  Réduits et fenêtre Compagnons sur téléphone simulé (Galaxy A06).
- Non testé : vrai téléphone, plusieurs joueurs, sauvegarde réelle, échange réussi, silence en Campagne, en Infini et sur un parcours, flair d'Ambrelune et de
  Nocturnin en jeu, mouvements vus en direct. **Le cri (`PetCall`) est à valider à l'oreille.**

### Plus de fragments (26/12/2026, demande du porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur**
**Remplace tout ce qui est dit des fragments ailleurs dans ce fichier** (gains, doublons, échanges, « butin rare »).
- Retirés du jeu : un grappin s'achète en pièces seulement, un familier ne vient que d'un œuf. Remote `RequestFragmentExchange` supprimé.
- Doublon d'un œuf, gratuit ou en Étoiles : +10 de lien. Doublon de monture (fermées) : rien, à décider avant de les rouvrir.
- « Butin rare » des boss supprimé : il ne contenait que des fragments. `BattleRewards` n'a plus de hasard. Montants en pièces et en Étoiles inchangés
  (coffres, paliers d'événement, boss, primes).
- Champs `fragments` et `fragmentsEarned` retirés du profil, sans migration : une ancienne sauvegarde les garde, ignorés, sans compensation.
- Vérifié : œuf gratuit et ×10 Étoiles (doublons), 6 missions et 2 coffres, achat de la Liane, vague 1 de Campagne (+21 pièces). Non testé : mode Infini,
  palier d'événement réclamé, téléphone, sauvegarde réelle.

### Œufs : captures ou Étoiles, fenêtre Invocation refaite (26/12/2026, demandes du porteur) — testés en Play (1 joueur, MCP, PC et téléphone simulé), **à valider par le porteur**
**Remplace tout autre paiement des œufs cité dans ce fichier.** Plus de pièces ni de tirage gratuit du jour.
- **Deux façons, mêmes chances et même garantie** (`GachaConfig`, `GachaService.pay`) : la jauge remplie par les captures (`EGG_GAUGE` : 25 points = 1 œuf,
  environ 1 toutes les 14 captures ; `Modules/EggGauge`, pur, testé ; champs `eggGauge`, `freeEggs`, sans migration), ou 100 / 900 Étoiles (×1 / ×10).
- **Œuf en Étoiles = objet aléatoire payant** (politique Roblox revérifiée le 26/12/2026 : `create.roblox.com/docs/production/monetization/paid-random-items`) :
  chances des 6 familiers et garantie sur la même vue que le bouton ; joueur restreint ou politique illisible = Étoiles masquées et refusées
  (`PremiumGachaService.spendOnRandom`), il garde les œufs des captures.
- Boutons ×1 et ×10 en Étoiles toujours affichés (27/12/2026, demande du porteur ; **pas testé en Play**) : gris s'il manque des Étoiles, un clic ouvre alors la Boutique. Titre « With Stars », sans « (Robux) ».
- **Doublon payé en Étoiles** (26/12/2026, choix du porteur) : +10 de lien, **aucune Étoile rendue**. Lien déjà au maximum : il va au familier le moins avancé ; plus de place = achat refusé sans débit (politique
  Roblox : tout achat apporte un bénéfice non nul). Le coffre de cordes rend encore des Étoiles : à trancher par le porteur.
- Aucune mission d'invocation tirée (elle pousserait à payer). Quête annexe « Invoque ton premier familier » (`GuideConfig.SIDE_QUESTS`, champ
  `sideQuests`, 100 pièces) : montrée après 5 objectifs, seulement si un œuf est prêt ou un familier possédé ; ne décale pas `guideStep`.
- Carte des gains : ligne « Œuf gratuit : x / 25 ». Un cri par familier (`PetConfig.call`, Creator Store, **à valider à l'oreille**).
- **Fenêtre** (`UI/GachaPanel`) : œuf dans son nid devant une grotte de cristal ; résultats : séquence d'ouverture (section suivante).
  Images originales : `tools/blender/build_summon_art.py` -> `assets/ui_summon/` (ids dans `Config/SummonArtConfig`) ; une retouche = republier et changer l'id.
- Vérifié : refus (pièces, tirage du jour, ×10 œufs, monture, sans paiement, solde insuffisant), soldes exacts, quête, renvoi à la Boutique.
  Non testé : vrai achat en Robux (3 produits d'Étoiles à créer, ids à 0), joueur restreint, sauvegarde réelle, vrai téléphone, plusieurs joueurs.

### Étoiles gagnées en capturant (27/12/2026, demande du porteur : « très lentement, comme 50 Étoiles l'heure ») — testées en Play (1 joueur, MCP, PC), **à valider par le porteur**
- **1 Étoile par capture réussie, 50 par heure au plus** (`EconomyConfig.CAPTURE_STARS`, `Modules/StarFarm`, pur, testé), avec 3 d'avance au plus. Même gain pour toutes
  les raretés ; ni bonus, ni Game Pass. Champ `starFarmAt` (sans migration) : quitter et revenir ne remet pas la limite à zéro. Aucun remote.
- Affichage : carte des gains (« +1 Star » ou « Next Star in 45s ») et note sous les packs de la Boutique.
- Effet sur les ventes : Astral-Nexus (1 500 Étoiles) se gagne en 30 h de captures, un œuf (100) en 2 h.
- Vérifié : 7 vraies captures (joueur simulé), limite et reprise exactes. Non testé : sauvegarde réelle, téléphone, une heure entière en jeu (test Lune).

### Skins de grappin (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC), **à valider par le porteur**
- **8 objets originaux** à la place du modèle du grappin équipé, **jamais ses stats** (`SkinConfig`, pur, testé) : `Plunger` débouche-monstre 120, `Umbrella` parapluie 200,
  `FishingRod` canne 220, `Magnet` aimant 220, `SpringGlove` main à ressort 340, `Kraken` poulpe 360, `Dragonet` 600, `CosmicYoyo` 950 Étoiles. Noms et prix provisoires.
- **Achat direct, sans hasard** (`SkinService` : `RequestSkinBuy(id, prix affiché)`, `RequestEquipSkin(id ou "")`) ; champs `grappleSkins`, `equippedSkin` (sans
  migration), attribut `EquippedSkin`. Refusé pendant une capture. Un style de corde équipé garde ses couleurs. Boutique et Boutique cosmétique.
- **La tête de l'objet vole vraiment** au bout de la corde et tient le monstre (`Effects/SkinHead`, au tir comme dans la scène de capture).
- **Mouvements** : `Modules/SkinMotion` (pur, testé : repos, vol, prise, geste du bras au lancer), `SkinRig` (CFrame), `Effects/SkinAnimator`. `pullPitch` relève la canne quand le monstre tire.
- **Chaîne** : `tools/blender/skins/build_skins.py -- assets/skins [Id]`, puis `export_monster_mesh.py -- assets/skins/<Id>/mesh <Id> <Id> 1.0 "" 512 0.45 0.3`, publication, `mesh_ids.json`,
  `make_monster_mesh_data.py src/server/World/SkinMeshData.luau` + les paires. Nouveau skin = `SkinConfig`, `SkinMotion` (`GROUPS`, `MOVERS`) ; un test Lune compare avec les maillages.
- Aperçus : `ReplicatedStorage.GrapplePreviews.Skin_<Id>`. Ils arrivent quelques secondes après le démarrage : toute fenêtre passe par
  `ModelPreview.grappleOrIcon` / `grappleThumbLate`, qui remplacent l'icône dès l'arrivée du modèle. `Window.keepScroll` : une fenêtre redessinée garde son défilement. Menu Test : « Donner tous les skins de grappin ».
- Vérifié : achats et refus (solde, prix faux, NaN, inconnu, doublon, 20 demandes), 8 accroches réelles, une capture complète (`Kraken`, joueur simulé), rien ne reste, retrait.
  Non testé : sauvegarde réelle, plusieurs joueurs, vrai mobile, R6, première personne, mouvements vus en direct, achat d'Étoiles (produits à créer). Pas de bruitage propre à chaque skin.
- **Onglet « Skins » de la fenêtre Grappins** (26/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, PC et téléphone simulé, **à valider par le porteur**) :
  acheter, équiper, retirer, solde d'Étoiles et lien vers la Boutique. Mêmes cartes que la Boutique (`ShopPanel.renderSkins`), branchées par
  `MenuController.setSkinsTab` (ShopController détient l'état Premium). Serveur inchangé. Non testé : vrai téléphone, portrait, tablette.

### Effets des cordes et prix baissés (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC), **à valider par le porteur**
- **Prix** (`PremiumConfig`, Étoiles) : Braise et Lagon 80, Aurore 150, Améthyste 250, Or royal 450, Nébuleuse 800 (avant : 150, 150, 300, 600, 1 200, 2 500).
  Le prix du coffre en découle. Chances inchangées.
- **Un effet par corde**, en blocs Neon, plus riche avec la rareté : braises, vagues, voiles d'aurore, cristaux, chaîne d'or, galaxie ; halo autour du projectile, éclat au
  tir, à l'accroche et au retour. Mouvements : `Modules/RopeMotion` (pur, testé) ; affichage : `Effects/RopeFx` ; réglages : `STYLES[id].fx`. Aucune stat modifiée.
- Visible au tir, pendant toute la scène de capture, dans la cabine d'essayage du hub et sur les cartes de la Boutique (`ShopArt.liveRope`, immobile en effets
  réduits). Moins de blocs en Réduits (45 %) et Performance (25 %). Dans le monde, les couleurs sont assombries d'avance (`NEON_POWER`, `NEON_DIM`).
- Vérifié : achat au nouveau prix, faux prix refusé, capture complète avec Or royal, rien ne reste. Non testé : mobile, effets réduits, plusieurs joueurs, avec un skin.

### Sons des cordes, skins moins chers, Liane fleurie (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC), **à valider par le porteur**
- **Un bruit par corde** (`STYLES[id].sound` -> `SoundConfig` `Rope*`), ajouté au bruit du tir, pour tous les joueurs proches. Creator Store, Pro Sound Effects ; **à valider à l'oreille**.
- **Skins** (`SkinConfig`, Étoiles) : 120 / 200 / 220 / 220 / 340 / 360 / 600 / 950 (avant : 250 à 1 800). Prix choisis par l'assistant, au rythme des cordes.
- **Liane fleurie** (`Blossom`, Légendaire, mouvement `Vines`) : offerte quand le Bestiaire de la Forêt est complet (`Style.earnedZone`, `PremiumGachaService.grantEarned`), aussi à
  l'arrivée d'un joueur qui l'avait déjà complété. Jamais vendue, ni en offre, ni dans le coffre (`directPrice = 0`, `ShopLogic.priceOf` = nil, test Lune). Ajouter une corde à un
  autre monde = une entrée avec son `earnedZone` ; Boutique et Bestiaire l'annoncent seuls.
- Vignettes du coffre étoilé : vraies cordes animées aussi (`ShopArt.liveRope(…, true)`), animées seulement si visibles ; vues en Play.
- Vérifié : don au dernier monstre, achat et équipement refusés avant, rendu en capture et en Boutique. Non testé : don à la connexion d'un ancien joueur, mobile, plusieurs joueurs.

### Onglet Cordes et une corde par monde (26/12/2026, demande du porteur) — testés en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- **Fenêtre Grappins, onglet « Cordes »** (`ShopPanel.renderRopes`, branché avec les skins par `MenuController.setCosmeticTabs`) : cordes à gagner avec l'avancée du Bestiaire
  de leur monde (`MenuController.getCollection`), puis celles en vente. La Boutique ne montre plus que les cordes en vente.
- **Cinq cordes de plus**, même règle que la Liane fleurie (un test Lune en exige une par zone) : Désert `Sandstorm` « Souffle des dunes » (`Sand`), Glace `Icebound` « Givre éternel »
  (`Icicles`), Volcan `Magma` « Veine de lave » (`Lava`), Ciel `Thunder` « Fil d'orage » (`Storm`), Dimension `Rift` « Faille » (`Rift`, Mythique). Noms provisoires. Un bruit à chacune.
- Menu Test : « Donner toutes les cordes ».
- Vérifié : clics réels jusqu'à l'onglet, les 6 cordes de monde affichées, achat refusé, équipement des cinq nouvelles, sons chargés, coffre étoilé avec les vraies cordes, 60 images/s.
  Non testé : don à la fin des cinq autres Bestiaires (même code que la Forêt, testé), rendu en vraie capture, mobile, plusieurs joueurs, **sons à l'oreille**.

### Astral-Nexus, monstre payant (26/12/2026, d'après une planche du porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur**
- **1 500 Étoiles, achat direct, sans hasard**, toujours en haut de la Boutique ; offre de lancement −20 % (1 200) avec une vraie fin. Dates dans `PaidMonsterConfig`
  : *remplacée le 28/12/2026 par la rotation (section suivante)*.
- **Puissance = 150 % du meilleur autre monstre du joueur** (dégâts × 1,5, même portée, même cadence), recalculée à chaque niveau, mutation, collection ou capture.
  Une seule fonction serveur / interface : `Modules/DefenderRoster` ; règles pures `Modules/PaidMonster` (testées). Zone depuis le même jour : voir la section suivante.
  Toute nouvelle interface qui affiche une puissance passe par `DefenderRoster.stats`, jamais directement par `defenderStats`.
- Liste `PAID` de `MonsterConfig` (hors de `MONSTERS`, zone vide) et rareté `Transcendent` : ni apparition, ni capture, ni Bestiaire, ni mutation, ni niveau, ni EXP.
  Possession : champ `paidMonsters` (sans migration). `PaidMonsterService`, `RequestMonsterBuy(id, prix affiché)`.
- Modèle : `tools/blender/build_astral_nexus.py`, échelle 2.5, 10 studs, 13 932 triangles, asset 127249176731295. Attaque : anneau lancé (`Throw`, `Blade`, `Nova`), en secours seulement : voir la section suivante.
- Menu Test : « Monstres payants : donner / retirer ».
- Vérifié : clic d'achat (2 000 -> 800), refus (solde, prix faux, NaN, texte, autre id, second achat), pose, « Meilleure équipe », rapport de 1,5 avant et après un niveau,
  vague 1 tenue sans dégât, fiche au survol, choix du socle. Non testé : fin de l'offre en jeu (test Lune), suivi d'une mutation et d'une collection en jeu, sauvegarde réelle,
  téléphone, plusieurs joueurs, équilibre aux vagues tardives (non simulé).

### Spore-Sovereign et rotation des monstres payants (28/12/2026, d'après cinq planches du porteur) — testés en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
**Remplace l'offre de lancement d'Astral-Nexus** (`LAUNCH_*` supprimés).
- **Rotation** : tous les monstres de `PaidMonsterConfig.MONSTERS` (7 sur 7 : rotation complète) sont toujours en vente ; tous les 2 jours, le suivant de la liste est à −20 % (`PaidMonster.offer`,
  pur, testé ; même heure pour tous les serveurs, prix appliqué par le serveur). Ajouter un monstre = une ligne **à la fin** ; `OFFER_START` ne doit plus changer une fois publié.
- **Aucune limite de monstres payants par équipe** (décision du porteur, 28/12/2026) : ne pas la reproposer.
- Boutique : offre du moment en grand avec sa vraie fin et la suivante, les autres en cartes dessous (`renderPaidOthers`, couleurs `PAID_COLORS`). Stand du hub : modèle, nom et prix
  suivent l'offre (`HubDecorController.keepOffer`). Étiquette « −20% » masquée si le monstre en offre est déjà possédé.
- **Spore-Sovereign** (`SporeSovereign`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant). `tools/blender/build_spore_sovereign.py`, échelle 2.5, 10,4 studs,
  asset 81588433011777 ; lueurs assombries à la main dans `SporeSovereign_mesh.json` (à refaire après un export). `IdlePoser` anime maintenant les queues articulées.
- **Cinq attaques à lui** (`Effects/SporeAttackFx`) : `Braid` (3 coups, tresse de racines qui éclate), `FairyRing` (3, rond de sorcière et nuage-champignon), `SporeBomb` (2, spore géante qui
  sème des bombes), `Swarm` (4, champignons volants), `Bloom` (3, bourgeon de racines et champignon géant). Un test Lune interdit de partager une attaque longue entre deux monstres.
  Pièces : `build_spore_attacks.py`, asset 96422716354091, `Config/SporeFxData`. Attente : `IdleMotion.GESTURES.Spore`. 10 sons `Spore*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500 et 1 200, refus (faux prix, NaN, autre monstre, second achat), les deux tours de l'offre, stand provisoire, les cinq attaques filmées, vraie vague 1
  gagnée et suivantes lancées (60 images/s, 220 pièces au plus), modes Réduits et Performance, cible retirée en pleine attaque. Non testé : vrai stand du hub, changement d'offre pendant une partie
  (test Lune), équilibre avec plusieurs monstres payants dans l'équipe, téléphone, plusieurs joueurs.
- Piège : une image tout juste publiée peut échouer au premier chargement (« No asset content representation ») ; elle se charge un peu plus tard.

### Kintsu-Revenant, 3e monstre payant (28/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Renard de porcelaine fêlée réparée à l'or, neuf queues (`KintsuRevenant`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant), à la fin de la rotation (−20 % dès le 01/01/2027).
  `tools/blender/build_kintsu_revenant.py`, échelle 2.5, 10,6 studs, 35 574 triangles, asset 111208652378791 ; lueurs assombries à la main dans `KintsuRevenant_mesh.json` (à refaire après un export).
  Les queues sont deux paires d'« ailes » (`WingL/R`, `LowL/R`) et une queue (`Tail`).
- **Cinq attaques à lui** (`Effects/KintsuAttackFx`) : `InkStroke` (3 coups, pinceau géant qui enroule la cible d'encre), `SpiritSeal` (3, talisman, sceau, dôme d'encre fissuré d'or), `Procession` (4, lanternes
  qui tombent, puis une géante), `Kintsugi` (3, cible enfermée dans douze plaques de porcelaine qui éclatent), `NineTails` (3, queues d'encre sorties du sol).
  Pièces : `build_kintsu_attacks.py`, asset 102051339131019, `Config/KintsuFxData`. Attente : `IdleMotion.GESTURES.Kintsu`. 11 sons `Kintsu*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500, refus (faux prix, second achat), rangée de deux cartes en Boutique, les cinq attaques filmées à la vraie cadence, vague 1 gagnée sans dégât (60 images/s, 121 pièces au plus ; 66 en
  Réduits, 46 en Performance), cible retirée en pleine attaque. Attente mesurée, pas vue à l'écran. Non testé : vrai stand du hub, son achat au prix réduit, équilibre avec plusieurs monstres payants, téléphone, plusieurs joueurs.

### Aegis-Core, monstre payant (28/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Robot-forteresse aux ailes de cristal (`AegisCore`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant), 4e de la rotation (−20 % dès le 03/01/2027).
  `tools/blender/build_aegis_core.py`, échelle 2.5, 10,5 studs, 14 112 triangles, asset 89606782240368 ; lueurs assombries à la main dans `AegisCore_mesh.json` (à refaire après un export).
- **Cinq attaques à lui** (`Effects/AegisAttackFx`) : `CubeSalvo` (3 coups, cubes tirés à travers des anneaux, puis cage de huit cubes), `DiscForge` (4, disques, puis lanceur annulaire qui tombe), `SiegeCannon` (3, canon
  assemblé pièce par pièce, missiles, bouclier d'hexagones qui explose), `OrbitalStrike` (3, réticule, dôme, frappe du ciel, sol brûlé), `CoreOverload` (3, rayon continu, puis réacteur qui explose).
  Pièces : `build_aegis_attacks.py`, asset 77856283433552, palette 138283470106542, `Config/AegisFxData`. Attente : `IdleMotion.GESTURES.Aegis`. 12 sons `Aegis*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500, refus (faux prix, NaN, second achat), carte de la Boutique, les cinq attaques et les trois gestes d'attente filmés, vague 1 terminée sans dégât (60 images/s, 98 pièces au plus ; 118 en
  enchaînant les cinq attaques, 65 en Réduits, 43 en Performance), cible retirée en pleine attaque. Non testé : vrai stand du hub, achat au prix réduit, équilibre avec plusieurs monstres payants, téléphone, plusieurs joueurs.

### Mirage-Seraph, monstre payant (28/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Séraphin d'os et de cristal (`MirageSeraph`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant), à la fin de la rotation.
  `tools/blender/build_mirage_seraph.py`, échelle 2.5, 10,5 studs, 17 d'envergure, 24 464 triangles, asset 80375848875957 ; lueurs assombries à la main dans `MirageSeraph_mesh.json` (à refaire après un export).
- **Cinq attaques à lui** (`Effects/MirageAttackFx`) : `SandSpiral` (3 coups, spirale de sable, prismes, tornade), `PrismGate` (3, roue d'or et tresse de cristal), `CrystalDome` (3, cristaux du sol, dôme de verre,
  fleur géante), `HaloBlades` (4, auréoles lancées et lames), `Monoliths` (3, blocs de pierre, cube géant).
  Pièces : `build_mirage_attacks.py`, asset 99528031342204, `Config/MirageFxData`. Attente : `IdleMotion.GESTURES.Mirage`. 13 sons `Mirage*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500, refus (faux prix, NaN, second achat), carte de la Boutique, les cinq attaques filmées puis retouchées et refilmées, attente filmée, vagues 1 à 5 gagnées sans dégât (60 images/s, 117 pièces au plus ; 98 en
  enchaînant les cinq attaques, 60 en Réduits, 46 en Performance), cible retirée en pleine attaque, rien ne reste. Non testé : vrai stand du hub, achat au prix réduit, équilibre avec plusieurs monstres payants, téléphone, plusieurs joueurs.

### Glacier-Wyrm, monstre payant (28/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Serpent-dragon d'obsidienne et de glace dressé sur ses anneaux (`GlacierWyrm`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant), à la fin de la rotation.
  `tools/blender/build_glacier_wyrm.py`, échelle 2.45, 10,8 studs, 28 806 triangles, asset 115676822488447 ; lueurs assombries à la main dans `GlacierWyrm_mesh.json` (à refaire après un export).
  Le cou (`Neck`) porte la tête, la couronne et les écharpes de vent (`WingL/R`, `LowL/R`) ; les anneaux du corps s'appellent `Coil0` à `Coil3`, pas `Tail*` (le groupe `Tail` a une attente à lui).
- **Cinq attaques à lui** (`Effects/GlacierAttackFx`) : `FrostTornado` (3 coups, souffle couché qui se dresse en tornade), `AuroraBraid` (3, portail et tresse de ronces d'obsidienne), `GlacierTomb` (3, dôme alvéolé,
  éclairs violets, pic géant), `CrescentStorm` (4, croissants de glace), `FrozenStar` (3, couronne, cage de huit cubes, flocon géant).
  Pièces : `build_glacier_attacks.py`, asset 132021096815411, `Config/GlacierFxData`. Attente : `IdleMotion.GESTURES.Glacier`. 11 sons `Glacier*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500, refus (faux prix, second achat), carte de la Boutique, les cinq attaques filmées, vagues 1 à 3 gagnées, base intacte à la 3 (60 images/s, 77 pièces au plus à la vague 1 ; 137 en enchaînant les cinq attaques, 68 en
  Réduits, 52 en Performance), cible retirée en pleine attaque ; retouches (brume plus fine, éclats moins blancs, sphère republiée) refilmées en effets complets.
  Non testé : vrai stand du hub, achat au prix réduit, équilibre avec plusieurs monstres payants, téléphone, plusieurs joueurs.

### Sylvan-Sovereign, 7e et dernier monstre payant (28/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Cerf de la forêt aux bois en cerisier (`SylvanSovereign`) : 1 500 Étoiles, 150 % du meilleur monstre, zone de 8 studs (choix de l'assistant), à la fin de la rotation (−20 % dès le 09/01/2027).
  `tools/blender/build_sylvan_sovereign.py`, asset 93745556102674 ; lueurs assombries et une seule lampe (centrée) gardée à la main dans `SylvanSovereign_mesh.json` (à refaire après un export).
  Les quatre lanternes (`LampAL/AR/BL/BR`) suivent la tête (`rig.follow`) et se balancent.
- **Cinq attaques à lui** (`Effects/SylvanAttackFx`) : `WildBraid` (3 coups, tresse de racines qui éclate en cerisier), `PetalGalaxy` (3, disque de pétales qui bascule), `LanternSwing` (4, lanternes-balanciers, puis carrousel),
  `FlowerCrowns` (3, couronnes de fleurs et colonne de lumière), `SacredTree` (3, dôme fleuri, puis arbre sacré).
  Pièces : `build_sylvan_attacks.py`, asset 105374113422637, palette 85993430137789 (la première, trop pâle, est inutilisée), `Config/SylvanFxData`. Attente : `IdleMotion.GESTURES.Sylvan`. 12 sons `Sylvan*` (Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : achat à 1 500, refus (faux prix, NaN, second achat), carte de la Boutique, les cinq attaques filmées puis recolorées et refilmées, attente filmée, vague 1 gagnée (60 images/s, 91 pièces au plus ; 150 en
  enchaînant les cinq attaques, 65 en Réduits, 59 en Performance), cible retirée en pleine attaque, rien ne reste. Non testé : lampe unique vue à l'écran (changée après l'essai), vrai stand du hub, achat au prix réduit,
  équilibre avec plusieurs monstres payants, téléphone, plusieurs joueurs.

### Cinq attaques longues d'Astral-Nexus (26/12/2026, d'après quatre planches du porteur) — testées en Play (1 joueur, MCP, PC), **à valider par le porteur**
- `AttackConfig.COMBOS` : `Cannon` (2 coups, orbe de cristal à travers trois anneaux), `Helix` (3, rayon en double hélice), `Judgment` (3, colonne du ciel puis
  dôme qui explose), `Rings` (3, anneaux de feu), `Meteor` (2, cubes puis grand météore d'obsidienne). Un mouvement du corps à chacune (`AttackMotion.Nexus*`).
- **Dégâts de zone** (même jour, demande du porteur ; testés en Play, **à valider par le porteur**) : chaque coup blesse aussi à 50 % les ennemis à 8 studs de la cible
  (`AttackConfig.AREA_MONSTERS`), anneau doré au sol = zone exacte (`areaRing`). Les 150 % valent pour la cible ; la zone vient en plus, et la Boutique l'annonce.
  Simulé (5 équipes, 3 graines) : 0 à 3 vagues de Campagne de plus que sans zone, Infini presque inchangé.
- **150 % sur la cible, même cadence** : un coup = un temps de l'attaque. Le serveur tire l'attaque (jamais deux fois la même de suite,
  `Modules/AttackCombo`, pur, testé) et l'envoie dans `BattleShot` (`combo`, `beat`) ; `impact` fixe seulement l'instant des dégâts dans le coup.
- Effets : `Effects/NexusAttackFx`, 16 pièces 3D (`tools/blender/build_nexus_attacks.py`, asset 129605839359179, ids et tailles dans `Config/NexusFxData`), publiées par
  `World/NexusFxBuilder`. 420 pièces au plus (170 en Réduits, 80 en Performance) ; secousses selon l'option. `warm` : petit cristal caché à la pose, sinon le premier tir est gris.
- 9 sons `Nexus*` (Creator Store, Pro Sound Effects), **à valider à l'oreille**.
- Vérifié : les cinq attaques filmées, modes Réduits et Performance, vague 1 gagnée avec son boss (60 images/s, 128 pièces au plus), cible ou monstre disparu en pleine
  attaque, aucun reste. Non testé : cadence très rapide (équipe niv. 10), mobile, plusieurs joueurs, plusieurs Astral-Nexus côte à côte.

### Animation d'attente d'Astral-Nexus (26/12/2026, demande du porteur) — testée en Play (1 joueur, MCP, PC), **à valider par le porteur**
- `MonsterDef.anim.idle` (facultatif, seul Astral-Nexus en a une) -> `Modules/IdleMotion` (pur, testé). Respiration sans fin (chaque membre suit le corps en
  retard, halo qui tourne, braises des ailes), puis toutes les 4 s un geste, à tour de rôle : `Unfurl` (déploie ses ailes), `Watch` (surveille la route),
  `Gather` (charge son cœur). Un coup, une marche ou une capture l'efface en 0,25 s ; il revient en 1,1 s.
- Les membres sont désignés par leur groupe Blender (`Joint.group`), pas par leur rôle : les petites ailes suivent les grandes.
- Effets : `NexusAttackFx.flourish` (aucun en Performance) et `ember` (effets complets seulement). Lumières courtes : à 20 studs, tout le décor virait au rose. Aucun son.
- Vérifié : cycle entier filmé, vraie vague 1, 58 images/s, 27 pièces au plus au repos. Non testé : modes Réduits et Performance, mobile, plusieurs côte à côte.
- **Stand du hub et Boutique animés** (même jour, demande du porteur ; vus en Play sur PC, **à valider par le porteur**) : `Effects/IdlePoser` joue `IdleMotion` sur le modèle
  publié (`MonsterPreviews`, articulations dans l'attribut `Pivot`), sans effets ni lumière. Stand : `HubDecorController` ; les cubes se balancent au lieu de tourner
  (`sway`), sinon ils passaient devant le prix. Boutique : `ShopArt.liveMonster`, seulement si la bannière est visible ; 20 images/s en Réduits, immobile en Performance.
  Autre monstre avec `anim.idle` = animé aux deux endroits sans code. Prix inchangés. Non testé : téléphone, modes Réduits et Performance.

### Bonus d'amis (26/12/2026, demande du porteur) — testé en Play (1 joueur, amis simulés, MCP, PC, téléphones et iPad simulés), **à valider par le porteur**
- +5 % de pièces et d'EXP de capture par ami Roblox présent sur le serveur (10 % avant le 27/12/2026, demande du porteur), **plafonné à +15 %** soit 3 amis (28/12/2026, demande du porteur ; +30 % avant ; `EconomyConfig.FRIEND_BONUS_*`, valeurs choisies par
  l'assistant). Pas appliqué à la prime de première capture, ni au combat.
- **Bonus de capture additionnés** (28/12/2026, demande du porteur ; tests Lune OK, **pas testé en Play**) : série, parfaites, familier et amis font une seule somme, jamais multipliés entre eux
  (`EconomyConfig.withBonuses`, pur, testé ; tout au plafond : pièces +130 %, EXP +85 %). Tout nouveau bonus en % s'y ajoute. Zone, île et mutation fixent la base ; les Game Passes
  doublent toujours le total, comme annoncé à la vente.
- `FriendService` : `IsFriendsWithAsync` côté serveur à l'arrivée d'un joueur, puis toutes les 120 s ; **aucun remote client**, rien de sauvegardé.
  Attribut `FriendCount`. Demande en échec = pas de bonus, réessayée.
- Affichage : icône `:friends:` (deux chasseurs) partout ; pastille « 2 amis +10 % » sous les pièces (`UI/CoinsHud`, toujours visible, cadre bleu à « 0 ami +0 % », un clic ouvre l'invitation de Roblox (`HudController`, `PromptGameInvite`), sauf en capture ; la carte d'objectif descend si besoin), message à l'arrivée
  d'un ami, « Amis +10 % » sur la carte des gains.
- Menu Test : « +1 ami simulé (0 à 4) ». Non testé : deux vrais comptes amis, départ d'un ami, vrai téléphone.

### Séquence d'ouverture de l'œuf et du coffre (26/12/2026, demande du porteur) — testée en Play (1 joueur, MCP, PC et téléphone simulé), **à valider par le porteur**
- Une seule séquence, `Effects/ChestOpening`, pour l'œuf (Invocation) et le coffre (Invocation étoilée) ; elle remplace les anciens écrans de résultats.
  **Affichage seul** : le serveur a déjà tiré et accordé le butin ; chances et garanties inchangées.
- **Anticipation** : le joueur touche l'œuf ; tremblement, compression à volume constant, lumière des fissures (0,7 à 1,5 s selon la rareté) ; la rareté
  maximale est annoncée à 45 %. **Choc** : image figée 0,07 s, flash, étincelles, secousse, coup de zoom, éblouissement. **Retombée** : cartes en
  éventail devant un halo qui reste jusqu'à « Continuer ». Toucher pendant la montée = × 3 ; « Passer » = résultats tout de suite.
- **Fausse alerte** (15 %, dès Rare) : une rareté plus basse est annoncée, la lumière grésille, puis la vraie éclate. Toujours vers le haut.
- Réglages par rareté et **bruitages par moment** : `OpeningConfig` (`LEVELS`, `AUDIO`), noms de `SoundConfig` ; règles : `Modules/OpeningLogic` (purs, testés).
  Ajouter une rareté = une ligne dans `LEVELS`. `SoundPlayer.hold` = son en boucle à hauteur pilotée.
- Confort : option « Tremblement de caméra » coupée = ni secousse ni zoom, flash doux ; effets Réduits : moins d'étincelles, pas d'éblouissement.
- Une capture qui commence ferme la séquence. Le familier du joueur est masqué pendant l'ouverture (il dévoilait le butin).
- Essai : menu Test > « Séquence d'ouverture » (chaque rareté, fausse alerte ; rien n'est tiré). Images : `build_summon_art.py`.
- Vérifié : vrais tirages ×1 et ×10 (œuf) et ×10 (coffre), soldes exacts, « Passer », fausse alerte, zoom et éblouissement rendus. Non testé :
  **sons à valider à l'oreille**, fluidité vue en direct, vrai téléphone, portrait, manette, mode Performance.

### Annonce d'un monstre Secret (26/12/2026, demande du porteur) — testée en Play (1 joueur, MCP, PC), **à valider par le porteur**
- Message en haut de l'écran (7 s) avec le nom, la mutation et le lieu, plus le son `RareSpawn`, dès qu'un Secret apparaît (`MonsterService.announceSecret`,
  `ProgressEvent "SecretSpawned"`). Envoyé seulement aux joueurs qui peuvent l'accrocher : monde débloqué et vague de l'île validée
  (`ZoneService.hasClearedWave`, silencieux ; `canHook` envoie un message de refus, ne pas l'utiliser pour un simple contrôle).
- Vérifié avec le menu Test : annonce avec mutation, silence pour un monde ou une île verrouillés et pour un monstre ordinaire. Non testé : apparition
  naturelle (même code), téléphone, plusieurs joueurs, son à l'oreille. Un joueur qui arrive après l'apparition n'est pas prévenu.

### Montures (22/12/2026, choix du porteur) — code seul, sans modèle 3D, testé en Play (1 joueur, MCP), **à valider par le porteur**
- `MountConfig` / `Modules/MountLogic` (purs, testés) : 6 montures (noms provisoires), vitesse seulement (marche 16, sprint 26) :
  28 / 29 / 30 / 32 / 34 / 36 du Peu commun au Divin. Aucune endurance, pas de sprint en selle.
- **Invocation** : bannière `Mounts` (« Œuf de monture »), fermée, sans prix depuis le 26/12/2026 (à décider avant de la rouvrir), mêmes chances et pity (60e) que l'œuf de familier,
  compteur séparé. Doublons et prix en fragments × 2 (`fragmentMultiplier`).
  `Modules/SummonCatalog` = fiche commune familiers / montures (ids uniques entre les deux) ; échange : `RequestSummonExchange`.
- `MountService` : champs `mounts`, `equippedMount` (sans migration) ; `RequestEquipMount`, `RequestRide(boolean)`. Le serveur décide
  qui est en selle (attribut `RidingMount`, lu par `SprintService`) : jamais pendant une capture ni sur un parcours
  (`ParkourService.isOnCourse`) ; le joueur remonte tout seul après. `SecurityService` inchangé : sa marge à pied (51,6 studs/s)
  couvre la descente ; ne pas dépasser ~40 studs/s.
- Client : `MountController` (touche G, croix haut, bouton tactile « Monture »), monture locale sous le joueur, qui reste debout
  (hauteur et collisions inchangées), à la taille de ses jambes. Onglet `UI/MountsPanel` du menu « 🐾 Compagnons ».
  Modèle : `ReplicatedStorage.MountModels.<id>` (`PrimaryPart`, face vers −Z, dos à ~2,1 studs) ; absent = blocs de couleur.
- Non testé : bouton tactile, manette, plusieurs joueurs, sauvegarde réelle, échange réussi.

### Capture parfaite et ciel par biome (22/12/2026, demandes du porteur) — testé en Play (1 joueur), **à valider par le porteur**
- **Capture parfaite** : aucune erreur sur tous les QTE depuis l'accroche, final compris (`totalMisses`, compté par le serveur).
  +25 % de pièces et d'EXP de monstre, +5 % par parfaite d'affilée, **plafonné à +50 %** (`EconomyConfig.PERFECT_BONUS_*`,
  `getPerfectBonus`) ; s'ajoute au bonus de série (au plus × 2 à eux deux). Une capture imparfaite ou une fuite remet la série
  de parfaites à zéro, pas une annulation. 4e argument de `CaptureService.Captured` et 5e de « Ended ». Bonus d'événement inchangé.
- **Ciel (skybox) du hub et de la Forêt** : `SkyConfig` (6 images par ciel, id vide = ciel de la place) et `SkyController`
  (local, change l'objet `Sky` ; brume et heure inchangées). Images originales voxel générées par
  `tools/blender/generate_skies.py` -> `assets/skies/<Ciel>/` (les ciels du Creator Store viennent souvent d'autres jeux).
  **Désert** (22/12/2026) : lumière dorée, brume, étalonnage et rafales de sable (`light`, `haze`, `grade`, `sandWind`, facultatifs
  par monde) ; ses 6 images sont publiées. Volcan : publié le 23/12/2026. Glace, Ciel et Dimension : publiés le 23/12/2026. 12 images publiées sur le compte du
  porteur le 22/12/2026 (`assets/skies/image_ids.json`). Pièges d'orientation : `SkyboxLf` est à l'EST (+X), `SkyboxRt` à l'ouest, Up et Dn sont
  tournées d'un quart de tour (relevé avec une mire, écrit dans le générateur). Vérifié en Play
  (MCP, 1 joueur) : hub -> Forêt -> hub, images et raccords à l'écran. Non testé : passage à pied par le
  parcours ou le portail, mobile. Une fenêtre Studio réduite donne des captures grises.
  **Forêt un peu plus sombre** (demande du porteur) : `light` facultatif par monde (soleil 1,4 au lieu de 3, ombres, lumière
  du ciel 0,6), fondu de 1,5 s, lumière de la place rendue au hub ; l'image du ciel n'est pas assombrie.
  Herbe plus courte en Forêt : voir « Forêt enchantée refaite ». Brume et étalonnage propres à la Forêt (`haze`, `grade`).
- Vérifié en Play (MCP) : 4 captures (parfaites +25 % puis +30 %, une avec erreur = pas de bonus et série de parfaites à zéro,
  puis +25 %), montants exacts. Non testé : fuite, plafond en
  jeu (test Lune seulement), plusieurs joueurs, mobile, rendu du bandeau à l'écran.
- **En attente (porteur)** : socles spéciaux, ciel d'événement. **À faire ensuite** : points de caractéristiques par espèce,
  socles répartis le long de la voie avec déblocage au choix (un seul rééquilibrage pour les deux).

### Boutique refaite (22/12/2026, d'après une vidéo du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- **Style** : `Window` option `bar` (barre de titre pleine largeur, fond sombre) + `chip` (solde) ; `UI/ShopArt` (rayons, reflets,
  corde aux couleurs du style, étoiles et coffre voxel : tout en code, aucune image) ; `UI/ShopPanel`. Boutique et Boutique
  cosmétique. Contenu à vendre inchangé (3 packs, bannière, 6 styles). Rouverte (« WIP » retiré) le 22/12/2026.
- **Offre de la semaine retirée** (27/12/2026, demande du porteur ; tests Lune OK, **pas vue en Play**) : plus de bandeau, de −20 % tournant ni d'icône « Offer ».
  Les cordes se vendent à prix fixe (`directPrice`). Seule offre limitée : la rotation des monstres payants (`PaidMonsterConfig`).
  `RequestStyleBuy(styleId, prix affiché)` : le prix reçu sert seulement à refuser un achat plus cher qu'affiché.
- Étiquettes calculées : « Meilleure offre » depuis les vrais prix Robux (`getPackBonuses`, rien si un prix manque), −10 % du ×10.
- Vérifié : refus (prix faux, absent, NaN, style hors offre), achat normal et en offre, tirage, résultat, largeur de téléphone
  simulée. Non testé : prix en Robux (produits à créer), changement de semaine en jeu, compte restreint, vrai mobile.
- Piège : Studio réduit = aucune 3D rendue, même dans les `ViewportFrame`.

### Boutique sur une page, colonne d'icônes (26/12/2026, demande du porteur) — testée en Play (1 joueur, MCP, PC et téléphone simulé), **à valider par le porteur**
- Tout est sur une seule page. À gauche, une icône par section (Monster, Boosts, Chest, Skins, Stars, Ropes) : un clic fait défiler jusqu'à elle, et celle
  qu'on regarde est en bleu (`ShopPanel.SECTIONS`, `renderSide`). Un essai en quatre onglets a été remplacé le même jour : ne pas y revenir.
- `Window.Options.side` = largeur d'une colonne fixe à gauche du contenu, à remplir par `Window.getSide()`. Téléphone en paysage : deux colonnes d'icônes ;
  en portrait : colonne fine et cartes un peu moins larges, pour en garder deux par ligne.
- Tout lien « Get Stars » passe par `ShopController.openStars()`, qui ouvre la page sur les packs. Joueur restreint : pas d'icône Chest.
- Contenu, prix et serveur inchangés ; la Boutique cosmétique du hub n'a pas de colonne. Essayage (« Try ») proposé, écarté pour l'instant par le porteur.
- Non testé : achat, joueur restreint, vrai téléphone, tablette, manette.

### Bouton Boutique mis en valeur (27/12/2026, demande du porteur) — testé en Play (1 joueur, MCP, PC et Galaxy A06 simulé), **à valider par le porteur**
- `MenuEntry.featured` (une seule entrée : la Boutique) -> `UI/SideMenu` : bouton doré, plus large, reflet et balancement de l'icône toutes les 5 s (rien en
  mode Performance). Au doigt, il sort de la liste repliée : rangée du haut, ou sous le bouton principal si la rangée ne tient pas (portrait).
- Étiquette « −20% » : `ShopLogic.bestDiscount` (pur, testé), vraie offre de lancement (rien après sa fin), masquée si le joueur possède déjà l'article. Jamais de texte fixe.
- Vérifié : clic, reflet, masquage pendant une capture (attribut posé à la main), paysage et portrait. Non testé : liste ouverte en portrait, étiquette qui
  disparaît après un achat en jeu (test Lune), iPad, manette, vrai téléphone, pendant un combat.

### Game Passes x2 pièces et x2 EXP (27/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC, pass simulés), **à valider par le porteur**
- Deux Game Passes permanents, en Robux, section « Boosts » de la Boutique : `PassConfig` (pur, testé), `PassService`. Créés chez Roblox le 27/12/2026 : 299 Robux (2134022953) et
  199 Robux (2134107167). Le prix se règle dans le Creator Dashboard, jamais dans le code.
- Doublés, après tous les autres bonus : gains de capture (première capture comprise) et pièces de la Campagne (paliers compris) et de l'Infini. **Jamais** : primes uniques, Étoiles, jauge d'œuf.
- Possession demandée à Roblox à l'arrivée, après un achat et toutes les 30 s, **jamais sauvegardée** (essai gratuit, remboursement). Aucun remote. Toute nouvelle source de pièces
  répétable passe par `PassService.multiplier`.
- `MAX_SINGLE_GAIN` : 1 M -> 5 M ; une capture Secret prismatique exceptionnelle dépassait déjà 1 M, et le gain entier était refusé.
- Menu Test : « Pass x2 pièces », « Pass x2 EXP ». Équilibre des joueurs avec pass non simulé. Vérifié : trois vraies captures (sans pass, x2 pièces, les deux) et vague 1 (42 pièces au lieu de 21), carte de la Boutique. Non testé : vrai achat, Infini, téléphone, plusieurs joueurs.

### Tutoriel guidé (22/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- 13 objectifs dans l'ordre (`GuideConfig`) : capturer 1 puis 5 monstres, prendre une base, poser un monstre, lancer le combat
  (vague 1, bouton « Commencer »), vague 3, base niv. 2, vague 5, Crochet de liane, monstre niv. 2, base niv. 3, vague 10, vague 15 (condition du Désert). Primes uniques :
  1 525 pièces en tout.
- **Améliorer son grappin et prendre un portail** (27/12/2026, demande du porteur ; testé en Play dans la vraie map, 1 joueur, MCP, PC, **à valider par le porteur**) : deux objectifs après le
  2e monstre posé, 50 pièces chacun, dans `GuideConfig.SIDE_QUESTS` pour ne décaler aucun `guideStep` (en-tête propre : `header`). N'importe quel grappin niv. 2 compte ;
  le portail (`LobbyService.hasUsedPortal`) est retenu pour la session, puis l'objectif fini est sauvegardé. Un joueur plus avancé les reçoit aussi, une fois.
- **Flèches sur les boutons** (27/12/2026, demande du porteur ; testées en Play, 1 joueur, MCP, PC et iPhone simulé, **à valider par le porteur**) : `UI/GuideArrow`, flèche animée et cadre doré autour du
  bouton à toucher. `StepDef.arrows` = boutons du plus précis au plus général (ex. `{ "upgrade", "grapples" }`), le premier visible est montré ; au doigt, liste repliée = bouton du menu.
  Nouveau bouton : `GuideArrow.register(id, bouton, "Window" | "Hud")` à chaque construction. Boutons de menu déjà déclarés (id de `addEntry`).
  Non testé : achat du Vine Hook, œuf (Summon), atelier, flèche réduite sur téléphone (32 px, changée après l'essai), portrait, vrai téléphone.
- `GuideService` compare chaque seconde le profil à l'objectif (`Modules/GuideLogic`, pur, testé) : **aucun remote client**, un
  joueur avancé est rattrapé d'un coup. Champ `guideStep` (sans migration) : un objectif acquis le reste.
- Client : `GuideController`, `UI/GuidePanel` (carte sous les pièces, un clic la réduit, masquée pendant une capture ; repère
  avec distance, au bord de l'écran quand l'endroit est hors champ, vers le parcours, la base ou le magasin, position envoyée par le serveur à cause du streaming).
- Vérifié en Play : les 12 premiers objectifs conçus (avant « Lance le combat »), dans l'ordre, primes exactes (1 525), vraie capture, base, pose, vague 1, achats et
  améliorations réels ; vagues suivantes par le menu Test. Non testé : mobile, plusieurs joueurs, sauvegarde réelle, parcours à pied.
- **Corrigé** : l'invite « Prendre cette base » de 6 bases sur 8 était à l'atelier (deux pièces s'appellent `Sign`) ;
  `BaseService` prend maintenant celle de `Entrance`.
- La vague du Désert est écrite dans `ZoneConfig` et `GuideConfig.ZONE_WAVES` : un test Lune vérifie l'égalité.

### Quêtes de progression après le tutoriel (23/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **à valider par le porteur**
- Suite du tutoriel, même carte, même service, même champ `guideStep` : `GuideConfig.CHAPTERS`. Chapitre 1 = tutoriel (13 objectifs), un chapitre
  de 11 objectifs par monde (Désert à Dimension), puis un épilogue de 5. **73 objectifs en tout**, toujours aucun remote client.
- Un chapitre de monde (`WORLD_QUESTS`, `addWorld`) : débloquer, parcours, 3 espèces, grappin, vague de la 3e île, base (4 à 8), grappin
  niv. 3, 6 espèces, vague de la 4e île, le Légendaire, dernière vague. Vagues, prix et noms lus dans `ZoneConfig` et `GrappleStoreConfig`.
- Primes : 1 500 pièces × multiplicateur du monde par chapitre ; épilogue (secrets, collections, monstre Secret) : 192 000.
- `guideStep` est un simple nombre : ajouter **à la fin** seulement ; insérer ou retirer un objectif décale les joueurs plus avancés.
- Un vieux grappin n'est jamais exigé : le niveau 3 est rempli d'office avec le grappin d'un monde suivant (sinon la suite se bloquait en simulation).
- Repère « World » (`LobbyService.getGuidePoint`) : portail du monde, départ du parcours s'il est fermé, portail de retour depuis un autre monde.
- Menu Test : « Quête suivante (sans la prime) ». `economy_sim` affiche la fin de chaque chapitre : joueur moyen 0,5 / 0,8 / 2,6 / 4,6 / 5,9 / 8,9 h ;
  les quêtes font 2 % de ses pièces, mais jusqu'à 11 % dans un monde pour un joueur occasionnel.
- Vérifié en Play : chapitre 2 (primes, achat et améliorations du grappin réels ; captures et vagues par le menu Test), fin de chapitre, repères depuis
  le hub et deux mondes, carte masquée à la fin. Non testé : parties réelles, épilogue rempli pour de vrai, mobile, plusieurs joueurs, sauvegarde réelle.

### Bases individuelles + mécanicien (demande du 21/12/2026) — plan global et base **validés**, **chantier terminé et validé** (étapes 1 à 7, 21/12/2026)
Méthode imposée par le porteur : analyse → plan global → base détaillée → 1 base construite → améliorations →
reproduction → tests ; **attendre la validation à chaque étape**. Remplace les 6 voies actuelles de `BattleArena`.
- **Plan validé** : 8 parcelles parallèles nord → sud de 56 × 300 studs, entraxe 60 (centres X −210 à 210), séparation 4 ;
  extension à 12 : X ±270 et ±330. Par parcelle : grotte d'apparition (Z −503…−523), route droite de 10 de large jusqu'à la
  ligne de défense (Z −271), 8 socles 12 × 12 en 2 colonnes de 4 de part et d'autre de la route (X ±16, Z −280 / −298 /
  −316 / −334, jamais sur la route), base Z −271…−241 avec atelier du mécanicien au coin ouest, promenade existante (Y 8.2).
  Îlot à agrandir, `LobbyConfig.HUB_AREA` à repousser vers Z −560.
- Niveaux 1 à 8 = 1 à 8 socles utilisables ; prix proposés (pièces, niveaux 2 à 8) : 250, 800, 2 000, 5 000, 12 000,
  28 000, 60 000. Attribution automatique de la base à l'arrivée (remplacée le 22/12/2026 par la prise de base par le joueur) ; propriétaire décidé par le serveur seul
  (`RequestBaseUpgrade` sans argument) ; champs de sauvegarde prévus `baseLevel`, `basePlacements`.
- Architecture prévue : `BaseConfig` + `BaseLogic` (purs, testés), `BaseService`, `BattleService` adapté, `BaseController`,
  `UI/BaseUpgradePanel`. Proposé (non tranché) : monstres posés plafonnés à 12 studs ; mode Campagne = chantier séparé.
- **Conception d'une base validée** (21/12/2026) : estrade Y 2.65 (4 marches de 0.6 de chaque côté du cœur), cœur sur la
  ligne de défense, escalier de 10 marches vers la promenade sous une arche + enseigne « BASE N » / propriétaire, atelier
  + mécanicien au coin sud-ouest, jardin à l'est ; socles débloqués en alternant gauche / droite depuis la base ; décors de
  niveau dans `Tiers/Tier2…Tier8` (attribut `Tier`).
- **Générateur** : `tools/studio/build_base.luau` (hors Rojo, ne tourne pas en jeu) construit `Workspace.Map.Bases.Base<N>`
  à l'identique pour chaque parcelle (~335 pièces, 9 lumières). À lancer via le MCP `execute_luau` en Edit :
  `local BaseBuilder = (function() <fichier> end)() ; return BaseBuilder.build(N)` (`{ replace = true }` pour refaire) ;
  aussi `overlaps(N)` (ce qui gêne dans `Workspace.Map`, sans rien modifier), `audit(N)` (faces superposées),
  `clearance(N)` (hauteur libre < 7.5). Tags posés : `LaneBase`, `LaneSlot` (+ `Slot`), `LaneDefenseLine`,
  `LaneEnemySpawn`, `BaseCore`, `BaseMechanic`, `BaseArrival`, `DecorSpin` ; attribut `Lane` sur `Base<N>`.
  Vérifié hors ligne (Lune + émulation Roblox) : 8 bases construites, 0 face superposée, rien sur la route ni hors
  parcelle. **Base 4 construite dans Studio** (21/12/2026, version de place 191, validée par le porteur le 21/12/2026) :
  `Lane2`…`Lane4` et `Walls.Separator_2/3` de `BattleArena` supprimés, balcon et `EnemyCliff` coupés en `_W` / `_E`
  autour de la parcelle (X −60…0) ; état d'avant = version de place 189 (pas de copie `.rbxm`). Contrôles : 0 face
  superposée, hauteur libre seulement sous des objets hors passage, test à pied OK (avatar max). `BattleService` voit
  maintenant 4 voies (1, 5, 6 + base 4). Lancement : générateur mappé temporairement par Rojo dans `ServerStorage`
  (Studio refuse `HttpService` vers 127.0.0.1), puis `require`.

- **Étape 5 : améliorations (21/12/2026, choix du porteur : base attribuée à l'arrivée)** :
  - `BaseConfig` (niveaux 1 à 8, prix 250 / 800 / 2 000 / 5 000 / 12 000 / 28 000 / 60 000 pièces, décor de chaque niveau) et
    `BaseLogic` (pur : `clampLevel`, `slotsFor`, `isSlotUnlocked`, `nextCost`, `canUpgrade`, `sanitizePlacements` ; 4 tests Lune).
  - `BaseService` (enregistré après `BattleService`) : lit `Workspace.Map.Bases.Base<N>` (attribut `Lane`), attribue la base libre
    de plus petit numéro au chargement du profil, la libère au départ. Attributs répliqués `OwnerUserId` (0 = libre) et
    `BaseLevel` ; enseigne = `DisplayName` ; décors `Tier2…TierN` et anneaux des socles débloqués visibles, cadenas des autres ;
    ce qui est caché est rangé dans `ServerStorage.HiddenBaseDecor` (non répliqué).
  - **Mécanicien privé** : invite `MechanicPrompt` (attribut `BaseAction` = `Mechanic`) ; le serveur vérifie que celui qui la
    déclenche est le propriétaire, puis envoie `BaseUpdated` avec `open = true`. `RequestBaseUpgrade` **sans argument**
    (tout argument est ignoré) : base = `baseOf[player]`, distance au mécanicien ≤ 25, solde, débit par
    `CurrencyService.spend`, `baseLevel` + 1, débit limité (3 / 4 s).
  - Sauvegarde : `baseLevel` (1) et `basePlacements` (numéro du socle en texte -> espèce), sans migration.
  - `BattleService` : la voie d'un joueur = celle de SA base (plus de « première voie libre ») ; `SLOTS_PER_LANE` = 8 ; pose
    refusée au-delà de `BaseService.slotsFor` ; poses mémorisées et rétablies en rejoignant un mode ; `BattleState.unlockedSlots`.
  - Client : `BaseController` (masque les invites des mécaniciens des autres bases, fenêtre cachée `base`),
    `UI/BaseUpgradePanel` ; `BattleController` ne montre que les invites des socles débloqués de sa voie.
  - **Testé en Play via le MCP (un joueur)** : base 4 attribuée (propriétaire, niveau 1, 7 cadenas, aucun décor), amélioration
    refusée sans pièces puis accordée (250, Tier2 visible, cadenas 2 retiré), 5 demandes d'affilée sans solde suffisant
    refusées, demande loin du mécanicien refusée (avec de faux arguments), socle 3 refusé au niveau 2, poses sur 1 et 2
    gardées après « Quitter » puis rétablies, seules les invites des socles 1 et 2 visibles, aucune erreur.
    **Non testé** : ouverture de la fenêtre par l'invite (à faire à la main), plusieurs joueurs (une seule base construite),
    sauvegarde réelle (Studio sans accès aux API).
  - Étape 5 validée par le porteur le 21/12/2026.
- **Étape 6 : reproduction (21/12/2026, version de place 195 ; avant : 193)** : bases 1, 2, 3, 5, 6, 7, 8 générées par
  `build(N)` (335 pièces chacune, 0 face superposée), dessous rocheux `Bases.Underside` (`buildUnderside()`, 10 pièces) sous
  les parties qui dépassent de `BattleIsland` (X ±167, Z −523). Retirés : `BattleArena.Lane1/5/6`, `Walls`, `Balcony`,
  `EnemyCliff_W/E` et les terrasses `Surroundings.HillW_1…3` / `HillE_1…3` (copie
  `assets/map-backups/BattleArena_v193_old_lanes.rbxm`, tags dans `_BackupTags`, vérifiée avec Lune). `BattleArena` ne
  contient plus que `BattleIsland`. `LobbyConfig.HUB_AREA.minZ` = −560 (fond des bases). Promenade continue de X −240 à 240,
  le pont du hub y arrive en X 0. 8 `LaneBase`, 64 `LaneSlot`, 8 mécaniciens. Testé en Play : marche avec l'avatar max du
  pont à la promenade, base 1 (escalier, mécanicien, marches avant, champ, grotte), promenade entière jusqu'à la base 8
  (escalier, socles, grotte) ; base 1 attribuée au joueur, campagne lancée sur sa voie (vague 1, 5 ennemis) ; aucune
  erreur.
- **Collines autour des bases (22/12/2026, version de place 199)** : à la demande du porteur, « les mêmes collines que le
  hub » : Smooth Terrain de chaque côté des parcelles (X ±240 à ±320) et derrière les falaises (Z −540 à −580), herbe
  animée / sol / roche, ~53 000 voxels, plus `Bases.HillVegetation` (clones de `Hub.HillVegetation` : 34 arbres, 3 sapins,
  95 buissons, 75 fleurs, 24 rochers ; 584 pièces). Outil `tools/studio/build_base_hills.luau`, recette dans le skill
  `terrain-hills`. Un premier essai en paliers de Parts a été refusé et retiré.
- **Prise de base par le joueur (22/12/2026, demande du porteur : « le joueur peut locker une base pour lui »)** : plus
  d'attribution automatique à l'arrivée. Invite « Prendre cette base » (attribut `BaseAction` = `Claim`, maintien 0,5 s)
  sous l'arche d'entrée de chaque base libre (repère invisible `ClaimAnchor` créé par `BaseService`, désactivé quand la base
  est prise). Le serveur vérifie : base libre, joueur sans autre base, à moins de 20 studs. La base reste à lui jusqu'à son
  départ ou « Libérer ma base » (bouton rouge à confirmer dans la fenêtre du mécanicien ; `RequestBaseRelease` sans
  argument) ; niveau et monstres posés restent sauvegardés. `BaseService.Released` -> `BattleService` arrête la partie de sa
  voie. Rejoindre un mode sans base : refus avec message. Testé en Play (1 joueur) : aucune base à l'arrivée, prise de la
  base 3, 2e base refusée, libération avec faux arguments (base 3 « Libre »), prise de la base 4, Campagne refusée sans base
  puis lancée, libération pendant la partie = partie arrêtée. Non testé à 2 joueurs (prise d'une base déjà prise).
- **Étape 7 : tests multijoueur (21/12/2026, Studio « Clients and Servers », 2 joueurs, pilotés par le MCP)** : bases 1 et 2
  attribuées (enseignes Player1 / Player2), chacun ne voit que l'invite de SON mécanicien ; Player2 devant le mécanicien de
  la base 1 : amélioration avec faux arguments refusée (« Parle au mécanicien de ta base »), invite forcée et déclenchée
  refusée par le serveur (« Ce mécanicien travaille pour Player1. », aucune fenêtre) ; Player1 : fenêtre ouverte par
  l'invite, niveau 2 (base 2 inchangée, décor Tier2 seulement chez lui) ; Campagne (base 1) et Infini (base 2) en même temps,
  ennemis et défenseurs chacun sur sa voie, socle verrouillé refusé chez Player2 ; départ de Player2 : base 2 « Libre »,
  décors retirés, voie vidée, partie de Player1 continue ; aucune erreur. Non testé : 8 joueurs, 9e joueur sans base,
  sauvegarde réelle (accès aux API désactivé dans Studio).

### Champs de bataille refaits (22/12/2026, demande du porteur) — testé en Play (1 joueur, MCP), **décor validé par le porteur le 22/12/2026**
- Décor seulement : hydre de pierre à 8 têtes (une par voie, les ennemis sortent de la gueule), crêtes entre les voies, sol qui se
  corrompt vers les têtes, fort à la couleur de chaque base, socles hexagonaux, décors de niveau 2 à 8 refaits.
  **Géométrie du combat, tags, équilibrage et prix inchangés** ; remplace l'aspect décrit dans « Bases individuelles » ci-dessus.
- `tools/studio/build_base.luau` : `build(N)`, `buildRidges()`, `buildHydra()`. Détail, mesures et reste à tester : `docs/map-log.md`.

### Comptoirs des boutiques, missions (21/12/2026, demandés par le porteur) — code fait, **à tester dans Studio**
- **Invites des comptoirs** : `LobbyService` pose une invite `ShopPrompt` (attribut `LobbyAction` = `Shop`, + `ShopId` / `Wing`)
  sur chaque pièce taguée `ShopCounter` de la nouvelle map ; `LobbyController` ouvre la fenêtre indiquée par
  `LobbyConfig.SHOP_COUNTERS` (clé `ShopId` ou `ShopId:Wing`). Le serveur ignore l'action (aucun achat par l'invite).
  Fenêtres sans bouton dans la barre (`MenuEntry.hidden`) : `grappleStore`, `upgrades`, `cosmetics`, `missions` ;
  invocation gratuite -> `gacha`, Premium -> `shop`, Bestiaire -> `bestiary`. Monument des classements : pas de comptoir.
- **Magasin de grappins** (`UI/GrappleStorePanel`) : catalogue des 7 grappins, stats, équiper, échange de fragments
  (achat direct, sans hasard) ; lien vers l'invocation. **Atelier** (`UI/UpgradesPanel`) : grappins possédés, équipé en
  premier, stats niveau actuel -> suivant, coût. **Boutique cosmétique** (`ShopPanel.renderCosmetics`) : styles en achat
  direct seulement (aucune probabilité à afficher : rien d'aléatoire ici).
- *Missions remplacées le 26/12/2026 : voir « Quêtes : jour, semaine, succès ».* **Missions quotidiennes** (`MissionConfig`, `Modules/MissionLogic` purs et testés, `MissionService`) : 3 missions par jour
  (minuit UTC, vrai délai), au plus une par groupe, tirées par le serveur ; progression via `CaptureService.Captured`,
  `GachaService.Pulled`, `BattleService.WaveCleared`, `InventoryService.Upgraded` ; récompense en pièces par mission +
  coffre (500 pièces + 10 fragments) quand les trois sont réclamées. Champ `missions` du profil.
- Remotes `RequestMissionClaim` (index 1..3, 0 = coffre) ; état par `ProgressUpdated` (`Missions`), notification
  `MissionDone`. Client : `MissionsController`, `UI/MissionsPanel`,
  `Window.progressBar`. Lève, pour ce système, la règle « aucune mission pendant le chantier Map ».
- Vérifié : StyLua, Selene, 5 tests Lune (48 au total), luau-lsp strict. **Non vérifié dans Studio** (Play occupé par
  d'autres sessions).

### Quêtes : jour, semaine, succès, compteur d'Étoiles (26/12/2026, demande du porteur) — testés en Play (1 joueur, MCP, PC et téléphone simulé), **à valider par le porteur**
- **Bouton « Quêtes »** du HUD (entre Base et Test), pastille rouge = récompenses à réclamer (`SideMenu.setBadge`). Fenêtre à quatre onglets, Login en premier (`UI/MissionsPanel`) ;
  le comptoir du Bureau des missions ouvre la même.
- **Jour** et **Semaine** (`MissionConfig.PERIODS`, mêmes règles) : 5 missions chacune (3 avant le 27/12/2026), remises à zéro à minuit UTC et le lundi 00:00 UTC, payées en Étoiles (montants : dernier point
  de cette section). Champs `missions`, `weeklyMissions`.
- **Succès** (`AchievementConfig`, `Modules/AchievementLogic`, purs, testés ; `AchievementService`) : 13 objectifs permanents à paliers, payés en Étoiles,
  **725 en tout** (un test Lune plafonne à 800 ; catalogue complet : environ 4 800). Progression recalculée depuis le profil : un ancien joueur est
  crédité, mais doit réclamer. Champ `achievements` (paliers réclamés), sans migration.
- Remotes : `RequestMissionClaim("Daily" | "Weekly", index, 0 = coffre)`, `RequestAchievementClaim(id)`. Étoiles gagnées en jeu : `PremiumGachaService.grantStars` seulement.
- **Compteur d'Étoiles** au-dessus des pièces (`UI/CoinsHud`, attribut `Stars`). Menu Test : « Accomplir les missions (jour et semaine) ».
- Montants choisis par l'assistant. Les Étoiles gagnées achètent aussi des œufs et des coffres : leurs règles d'objets payants (joueur restreint) ne changent pas.
- Vérifié : montants exacts, coffre refusé trop tôt, doubles réclamations et faux arguments refusés, réclamation au clic. Non testé : missions remplies en
  jouant vraiment, changement de jour ou de semaine en jeu, vrai téléphone, portrait, plusieurs joueurs, sauvegarde réelle.

- **Cinq quêtes par jour et par semaine, avec rotation** (27/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, PC, **à valider par le porteur**) :
  tirées parmi 23 (jour) et 23 (semaine), au plus une par groupe, **jamais une mission de la période précédente** (`MissionLogic.pick`, testé). Garder au
  moins deux missions par groupe. Deux types nouveaux : `PerfectStreak` (parfaites d'affilée) et `LevelUp` (niveaux de monstres).
  - Jamais de mission impossible : améliorations et niveaux restants comptés par `MissionService.limitsOf`. Liste d'un ancien profil (3 missions) complétée sans
    rien effacer, sauf si le coffre est déjà ouvert.
  - **Payées en Étoiles seulement** (même jour, demande du porteur ; montants choisis par l'assistant), coffres compris : jour 1 à 3 par mission + coffre 5 (~13 par jour),
    semaine 5 à 8 + coffre 20 (~52), soit ~145 par semaine complète (un test Lune plafonne à 210). Plus d'échelle par monde (`ZoneConfig.scaleReward` supprimé).
    Le tutoriel et les chapitres (`GuideConfig`) paient toujours en pièces. Simulé sans les pièces des missions : joueur moyen inchangé, occasionnel arrivé au Volcan en 4,5 h au lieu de 3,9 h.
  - **Objectifs de la semaine augmentés** (même jour, demande du porteur ; valeurs choisies par l'assistant) : × 1,3 à 2,5, ex. 100 / 150 / 200 captures, 30 à 50 vagues.
  - Vérifié : montants exacts en Étoiles (jour 8 + 5, semaine 33 + 20), aucune pièce versée, vrai passage de minuit UTC (cinq missions nouvelles, semaine inchangée).
    Non testé : missions remplies en jouant vraiment, changement de semaine en jeu, téléphone, plusieurs joueurs, sauvegarde réelle.

- **Calendrier de connexion sur 7 jours** (27/12/2026, demande du porteur ; testé en Play, 1 joueur, MCP, PC, **à valider par le porteur**) : onglet « Login » de la fenêtre Quêtes.
  - `DailyRewardConfig`, `Modules/DailyRewardLogic` (purs, testés), `DailyRewardService`, `RequestDailyReward` sans argument, champ `dailyReward` (sans migration). Une par jour UTC :
    5 Étoiles / 10 / 1 œuf / 10 / 15 / 20 + 1 œuf / **monstre exclusif**. Montants choisis par l'assistant. Un jour manqué ne fait rien perdre (pas de fausse urgence).
    Le calendrier recommence ; le monstre n'est donné qu'une fois, puis le 7e jour donne 50 Étoiles.
  - **Monstre `DailyChampion`, « Chrono-Kraken » : section suivante** (garder l'id, il est sauvegardé). Dégâts = 125 % du
    meilleur monstre capturé (choix de l'assistant ; Astral-Nexus, payant : 150 %), ni niveau, ni mutation, ni capture.
  - `ExclusiveMonsterConfig.POWER` = liste des monstres exclusifs ; possession dans `paidMonsters`. En ajouter un = une ligne ici + `MonsterConfig` (`EXCLUSIVE`), `AttackConfig`, `EscapeConfig`.
  - Menu Test : « Récompense de connexion suivante ».
  - Vérifié : semaine entière et retour au jour 1, deuxième demande du même jour et faux arguments refusés, monstre posé sur une base, vague 1 lancée. Non testé : équilibre avec
    le monstre (non simulé), avec Astral-Nexus dans la même équipe en jeu (test Lune), téléphone, plusieurs joueurs, sauvegarde réelle.

- **Bouton « Claim all »** (27/12/2026, demande du porteur ; testé en Play, place d'essai sans la map, 1 joueur, MCP, PC, **à valider par le porteur**) : sous les onglets de la fenêtre
  Quêtes, dès deux récompenses en attente. Un clic prend tout, sur les quatre onglets : connexion, missions, coffres, tous les paliers de succès atteints. `QuestClaimService`,
  `RequestClaimAllQuests` sans argument ; un seul versement d'Étoiles, une seule annonce. Une nouvelle source de récompenses de cette fenêtre s'ajoute dans ce service.
  Vérifié : total exact (71 Étoiles), 21 demandes d'affilée payées une fois, palier de succès. Non testé : œuf et monstre du calendrier par ce bouton, sauvegarde réelle.
  - **Étoiles qui volent et bandeau fixe** (même jour, demande du porteur ; testés en Play, PC et Galaxy A06 simulé, **à valider par le porteur**) : `StarBurst` vers le compteur
    (`ProgressEvent "AllQuestsClaimed"`, `HudController`) ; onglets et « Claim all » restent en haut pendant le défilement (`Window.Options.header`, `Window.getHeader()`, utilisable
    par toute fenêtre). Non testé : effets Réduits et Performance, portrait, vrai téléphone, son à l'oreille.

- **Événement hebdomadaire retiré** (26/12/2026, demande du porteur ; fenêtre Quêtes vue en Play, 1 joueur, MCP, PC, **à valider par le porteur**) : onglet « Event », bonus de pièces, paliers,
  `EventService`, `EventConfig`, `EventLogic` et le remote `RequestEventClaim` supprimés. Champ `event` retiré du profil, sans migration : une ancienne
  sauvegarde le garde, ignoré, et les paliers non réclamés sont perdus.

### Cadeau de remerciement et invitation à liker (27/12/2026, demande du porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur**
- Roblox n'offre aucun moyen de savoir qui a mis un like. Choix du porteur : 25 Étoiles offertes à **tout le monde**, une seule fois, après 10 captures ; la petite carte
  en bas de l'écran invite à liker **sans condition**. Ne jamais écrire « like pour recevoir » (des développeurs disent que Roblox l'interdit ; aucun texte officiel trouvé).
- `ThanksConfig` (pur, testé), `ThanksService`, `RequestThanksGift` sans argument, champ `thanksGift` (sans migration). Client : `ThanksController`, `UI/ThanksPopup`.
- Discret : après 6 s sans capture, fenêtre, ouverture d'œuf ni combat ; s'efface seul après 25 s. Fermé ou ignoré, il revient à la session suivante.
- Accepter le cadeau ouvre la fenêtre **favoris** de Roblox (`AvatarEditorService:PromptSetFavorite`, demande du porteur). La réponse n'est pas lue : les Étoiles sont acquises dans tous les cas.
  Rien d'équivalent pour le like. Vérifié en Play : fenêtre ouverte avec le nom du jeu (invisible sur `screen_capture`, lue dans `CoreGui`). Non testé : réponse Oui / Non, joueur qui a déjà le jeu en favori, téléphone.
- Menu Test : « Cadeau de remerciement (pop-up) ».
- Vérifié : refus avant 10 captures, clic réel (+25), 21 demandes de plus sans second versement, croix, masquage en capture (attribut posé à la main). Non testé : apparition après
  une vraie 10e capture, combat, téléphone, sauvegarde réelle.

### Remerciement après un achat (28/12/2026, demande du porteur) — **pas testé en Play**, vérifications hors Studio OK
- Achat en Robux (pack d'Étoiles, Game Pass) : carte « Thank you, <nom>! » au centre de l'écran pendant 6 s (`UI/PurchaseThanksCard`), son d'achat, étoiles vers le compteur pour un
  pack. Envoyée au seul acheteur, après l'attribution par le serveur (`ProgressEvent "PurchaseThanks"`, `HudController`) ; attend la fin du chargement et d'une capture.
- Achat direct en Étoiles (monstre, skin, corde) : « thank you » ajouté au message habituel. Œufs et coffre : inchangés.
- Menu Test : « Merci après un achat (aperçu) », rien n'est donné.

### Menu admin (27/12/2026, demande du porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur**
- Bouton « Admin » du HUD, actif aussi en jeu publié, visible des seuls comptes de `AdminRules.USER_IDS` (le jeu appartient à un groupe : aucun admin automatique). En français.
  Choix d'un joueur du serveur, puis : pièces, Étoiles, remise à zéro, expulsion, ban (1 jour, 7 jours, à vie), message à ce serveur. Second clic demandé pour les actions graves.
- `AdminService` revérifie le compte à CHAQUE demande (`RequestAdminAction`) ; `src/server/AdminRules` (pur, testé, jamais envoyé aux clients) valide tout. Un admin ne peut être ni expulsé
  ni banni. Chaque action est écrite dans l'Output du serveur.
- Remise à zéro : `DataService.reset` vide la même table, garde les reçus Robux, puis le joueur est expulsé ; refusée pendant un achat. Irréversible.
- Message : filtré par Roblox (`TextService`), un par minute (règle de Roblox), `ProgressEvent "Announcement"`. Ban : `Players:BanAsync`, comptes secondaires compris ; se lève dans le Creator Dashboard.
- Vérifié : compte hors liste (ni menu, ni effet), dons exacts, montants faux refusés, message et délai, remise à zéro par deux clics ; sauvegarde vide au retour (test Lune, faux DataStore).
  Non testé : expulsion et ban d'un autre joueur, jeu publié, téléphone.

### Statistiques de jeu (AnalyticsService) (28/12/2026, demande du porteur) — testées en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur dans le jeu publié**
- `TelemetryService` est le SEUL à appeler `AnalyticsService` (un test Lune l'exige) ; noms et étapes dans `AnalyticsConfig` (pur, testé). Aucun remote, rien de sauvegardé.
- **Entonnoirs** : tutoriel (arrivée d'un profil neuf, puis les 13 objectifs de « First Steps ») et `WorldProgress` (première capture, 5 mondes débloqués, vague 120).
- **`FirstMinutes`** (29/12/2026, demande du porteur ; tests Lune avec le vrai `TelemetryService`, **pas testé en Play**) : arrivée, premier pas (`Moved`, donc chargement fini : vitesse mesurée
  par le serveur), parcours de la Forêt commencé, fini, premier tir, premier monstre accroché, première capture. Joueurs sans aucune capture seulement. Un tir avant la fin du parcours n'est pas
  envoyé : Roblox valide d'office les étapes sautées. Quêtes annexes : un événement chacune, `SideQuest_<id>`, créé tout seul depuis `GuideConfig.SIDE_QUESTS`. Entonnoir du tutoriel inchangé.
- **Économie** : Coins et Stars, solde après l'opération. **Tout nouveau gain ou achat donne un identifiant fixe** (`sku`, « Famille_Détail », en anglais) à `CurrencyService.add` / `spend`,
  `BattleNet.grant`, `PremiumGachaService.grantStars` / `spend` / `spendOnRandom`. Dons admin : type « Admin », à filtrer.
- **Événements** : `CaptureOutcome` (réussie / échappée, rareté, monde), `CampaignDefeat` (vague), `EndlessRun` (niveau).
- Débit limité par Roblox (120 + 20 par joueur et par minute) : tout versement répété se regroupe, comme l'Infini (une fois par minute). Une fois publié, ne rien renommer ni renuméroter.
- Studio n'enregistre rien chez Roblox. Pour voir les envois dans l'Output : attribut `LogAnalytics` = vrai sur Workspace.
- Vérifié : 2 captures (réussie, ratée), achats en pièces et en Étoiles, achats refusés (aucun envoi), Désert débloqué, Infini, vague 120 gagnée puis perdue. Non testé : réception dans le
  Creator Dashboard, vrai achat d'Étoiles, coffre, parcours, secrets, collections, plusieurs joueurs. Ouvertures de la Boutique non mesurées (demanderait un remote).

### Quêtes bloquées sur « Loading quests… » (corrigé le 27/12/2026, signalé par le porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur dans le jeu publié**
- **Cause** : les messages d'un `RemoteEvent` arrivés avant le démarrage du client vont tous au **premier** script connecté. Neuf contrôleurs écoutaient
  `ProgressUpdated` : si le profil était chargé avant le client, `MenuController` recevait tout et les autres rien.
- `src/client/ProgressFeed` est le seul écouteur ; il garde le dernier état de chaque partie (`Modules/StateFeed`, pur, testé) et le redonne à qui se branche.
  Un contrôleur écrit `ProgressFeed.connect(...)`, jamais `Remotes.getEvent("ProgressUpdated")` (un test Lune l'interdit). Serveur inchangé.
- **Règle** : un état envoyé une seule fois au chargement ne doit avoir qu'un écouteur côté client.
- Vérifié avec un client retardé de 12 s : les 4 onglets de Quêtes, réclamation du jour 1, tutoriel, Boutique, aucune erreur ; un écouteur témoin à l'ancienne n'a reçu
  aucun message. Non testé : jeu publié, téléphone, fenêtres Invocation, Compagnons et Options ouvertes.

### Chrono-Kraken, monstre du calendrier de connexion (27/12/2026, d'après cinq planches du porteur) — testé en Play (place d'essai sans la map, 1 joueur, MCP, PC), **à valider par le porteur**
- Pieuvre-horloge (`DailyChampion`), 9,2 studs de haut, 25 196 triangles, asset 92400601701871. `tools/blender/build_chrono_kraken.py` et `clock_kit.py`, échelle 2.3. Aiguilles, hublots et rouages tournent (rôle `wheel`) ;
  les pendules suivent leur tentacule. La planche porte un badge « Robux exclusive » : le porteur en a fait la récompense du 7e jour, jamais vendue.
- **Cinq attaques à lui** (`AttackConfig.COMBOS`, effets `Effects/KrakenAttackFx`) : `TimeStop` (2 coups, cible figée dans une bulle qui éclate), `Gates` (3, cadrans-portails), `Midnight` (3, horloge au sol
  et colonne du ciel), `Pendulum` (4, balancier géant), `Tentacles` (3, tentacules sortis du sol). Dégâts, cadence et zone (7 studs) inchangés.
- Pièces : `build_kraken_attacks.py`, asset 134694264598714, `Config/KrakenFxData` ; réserve commune `Effects/PiecePool` (420 / 170 / 80 pièces au plus). L'importeur tourne les maillages d'un demi-tour (`TURNED`).
- Attente : `IdleMotion.GESTURES.Kraken` (`Chime`, `Peer`, `Unwind`). Effets par monstre : table `COMBO_FX` de `MonsterVisualsController`.
- Teintes du cadran assombries à la main dans `DailyChampion_mesh.json` (Neon noyait les aiguilles) : à refaire après un export.
- **Corrigé pour tous les monstres** : l'animation attend que chaque articulation ait sa pièce (`hasAllParts`) ; sinon l'attente propre était perdue.
- 11 sons `Kraken*` (Creator Store, Pro Sound Effects ; `KrakenBlast` et `KrakenDome` déjà utilisés par Astral-Nexus), **à valider à l'oreille**.
- Vérifié : 7 jours réclamés, fenêtre Quêtes, pose, les cinq attaques filmées, vague 1 gagnée (60 images/s), modes Réduits et Performance, aucun reste. Non testé : combat dans la vraie map, téléphone, plusieurs
  joueurs, sauvegarde réelle, cadence rapide, équilibre (non simulé).
- **Exposé au hub et en grand dans Quests > Login** (27/12/2026, demande du porteur ; testé en Play dans la vraie map, 1 joueur, MCP, PC, **à valider par le porteur**) : podium-cadran `DailyPodium` devant la
  Boutique ; son invite (`ShopCounter` `Missions:Login`) ouvre le calendrier. `Effects/IdlePoser` gère maintenant les roues (`rig.axes`) et les pièces portées (`rig.follow`). Non testé : téléphone.
- **Piège** : lancer Play avec toute la map a fait planter Studio par manque de mémoire (Roblox et un 2e Studio ouverts). Place d'essai : `rojo build`, puis `build_base.luau` `build(4)` dans un dossier `Workspace.Map.Bases`.

### Animation de capture manga (23/12/2026, demande du porteur) — étapes 1 à 5 validées ; **branchée sur la capture des 20 monstres du jeu**, testée en Play (1 joueur, MCP), **à valider par le porteur**
- **En jeu** : `CaptureSceneController` (client seul : ni serveur ni remote modifiés) écoute `GrappleEvent`, `CaptureEvent` et
  `CaptureSnapshot`, choisit le clip (`Modules/CaptureSceneLogic`, pur, testé), rapproche le monstre sur l'écran du joueur, dessine
  câble et effets (`Effects/CaptureFx`), puis remet tout en place. Réglages : `Config/CaptureSceneConfig` (SporeFox,
  BrambleBunny, SaplingTurtle, BrierBoar, SylvaStag, ElderwoodStag, CactusPug, EclipseJackal). Clips faits sur le Spore-Fox, adaptés aux
  autres par `CaptureMotion.settle` (tête et corps jamais dans le sol) ; caméra reculée pour un monstre de plus de 9 studs.
- **Volants (Rune-Owl)** : `tools/blender/capture/flyer.py` (chorégraphie, ailes) et `build_flyer.py` (contrôles, planches,
  `assets/capture_anim/capture_flyer.blend`) ; clips `CaptureMotion/Clips/Flyer`, qui ne remplacent que le monstre et les effets :
  **mêmes 8 animations du joueur**. Un autre volant = deux ailes, pattes d'un seul bloc (`Legs`), une ligne dans la config.
- **Secrets (Primordial-Wyrm, Pyramid-Wyrm)** : monstre à taille réelle (27 et 22 studs), filmé d'en bas, caméra propre à chaque clip ;
  `tools/blender/capture/secret.py` et `build_secret.py` (`capture_secret.blend`) -> `CaptureMotion/Clips/<Id>` (+ `Rig`) ; **mêmes 8
  animations du joueur**. `Effects/CaptureEpic` : bandes de cinéma, titre, ciel assombri, image d'impact, secousses ; `CaptureFx` :
  rugissement, choc au sol, chaînes, braises. Couleurs : `CaptureSceneConfig.SECRETS`. Le monstre garde sa vraie place si elle convient.
  Vérifié en Play (1 joueur, MCP) : captures des deux (dont une touche ratée), fuite et effets réduits (Pyramid-Wyrm). Non testé : place
  insuffisante, Secret géant, mobile, avec les vrais sons (publiés après ce test).
- **Formes particulières** (Falotin, Sand-Puff, Grimopaille, Dune-Scarab, Sun-Scarab, Sandstorm-Scorpion, Mirage-Cobra,
  Sarcophagus-Cobra, Dune-Sphinx) : clips à chacun, `tools/blender/capture/creature_poses.py` (poses), `creature.py` (sol, pattes),
  `build_creature.py` (contrôles, planches, `capture_creatures.blend`) -> `CaptureMotion/Clips/<Id>` + `Rig` ; caméra commune,
  reculée selon la taille ; **mêmes 8 animations du joueur**. `Rig` porte les articulations exactes (en jeu, celle d'une tête de serpent
  est à la base du cou). Vérifié en Play (1 joueur, MCP) : une vraie capture lancée pour chacun, dont touches ratées
  (Sarcophagus-Cobra, Dune-Sphinx), fuites et Mirage-Cobra géant. Le Mirage-Cobra n'a pas été capturé jusqu'au bout. Non testé :
  mobile, plusieurs joueurs, manette, fluidité vue en mouvement.
- **Nouveau monstre** : il lui faut sa scène (un test Lune le vérifie) : une ligne dans `CaptureSceneConfig.MONSTERS` s'il est
  quadrupède ou volant, sinon ses clips dans `creature_poses.py` et son id dans `OWN` (`CaptureMotion/init.luau`).
- Les autres monstres qui passent entre la caméra et le monstre accroché sont masqués, sur cet écran seulement, puis rendus.
- **Panneau réduit** pendant la scène (`CaptureGui.setCompact`) ; **aura selon la rareté** (QTE final). Vérifié en Play :
  captures du Rune-Owl (dont une touche ratée) et de l'Elderwood-Stag. Non testé : panneau réduit en tactile, Rune-Owl géant.
  Monstre non prévu, R6, joueur en l'air, place insuffisante ou animation absente = affichage habituel.
- **Animations du joueur publiées** (23/12/2026, Open Cloud, compte du porteur) : 8 ids dans `CaptureSceneConfig.ANIMATIONS` ; copie Studio
  supprimée, un test Lune refuse un id vide (la scène était absente du jeu publié). Retouche des clips = republier et changer
  l'id (`assets/capture_anim/roblox/INTEGRATION.md`). Vérifié en Play (Falotin capturé) ; jeu publié **à vérifier par le porteur**.
- Vérifié en Play : captures réussies, touche ratée, QTE final raté, fuite, mort en pleine capture, renard géant, effets réduits,
  place insuffisante ; rien ne reste après ; temps par image inchangé (20 ms avec et sans la scène dans Studio). Non testé : mobile,
  plusieurs joueurs, manette, avatars variés, fluidité vue en mouvement. Limite : une plante non détectable (`CanQuery` faux) peut
  traverser le câble (vu dans les Ruines).
- **Sept auras, une par rareté** (24/12/2026, d'après sept planches du porteur) — vues dans une place d'essai (1 joueur, MCP, scène jouée par de
  faux messages du serveur), **à valider par le porteur** : `Effects/CaptureAura`, tout en blocs, **pendant toute la capture**. Commun anneaux blancs,
  Peu commun lianes, Rare couronne de runes, Épique sol brisé et colonne, Légendaire tas d'or, Mythique tourbillon de feu, Secret trou noir.
  Pièces à part de `CaptureFx` (157 à 327, moins de 0,5 ms par image ; Mythique 442, ~0,75 ms) ; **version légère en Réduits**
  (49 à 136 pièces, Mythique ~170, sans paroi transparente ; `kit.few`), aucune en Performance. Posée sur `PGROUND` : les pieds passent sous le sol. Taille : `SCALE`
  (0,75 : au-delà, elle cache le monstre). `forNeon` assombrit les teintes vives. Un Secret n'utilise plus sa propre couleur.
  **Mythique refaite** (24/12/2026, demande du porteur ; vue en Play au hub, 1 joueur, MCP, clip et caméra réels mais lancés par un script, **à valider par le
  porteur**) : tourbillon derrière le joueur vu de la caméra (jamais entre les deux), disque de braise, pointes, deux comètes. Couleur selon la place du
  bloc, pas au hasard. `Frame.side` = côté du monstre à l'écran : l'aura s'y amincit pour le laisser visible. `Look.exact` = couleur Neon sans `forNeon`.
  **Toute la capture** (24/12/2026, demande du porteur, **à valider**) : `CaptureFx` ouvre l'aura à l'accroche (`AURA_DELAY`), force `AURA_CALM` (0,8), 1 pendant la
  traction finale, extinction en 0,25 s à la réussite, coupée net à la fuite. Vue en Forêt avec Grimopaille (messages du serveur simulés), 58 images/s avec et sans.
  Non testé : vraie capture jouée jusqu'au bout, les autres raretés pendant toute la capture, mobile, plusieurs joueurs.
- **Export Roblox** (`export_roblox.py` -> `assets/capture_anim/roblox/`, non mappé par Rojo) : `CapturePlayerAnimations.rbxmx`
  (8 KeyframeSequence R15, à publier), module `CaptureMotion` (monstre, grappin, câble, caméra, dates des effets, dans `src/client/Effects/CaptureMotion`), place de
  démonstration `CaptureDemo.rbxl` (Play). Testé dans une place à part (1 joueur, avatar de référence) : poses à 0,002 stud de
  Blender, joueur et monstre à 0,008 s près. Avatar aux bras très courts (celui du porteur) : la main gauche n'atteint pas le grappin.
- `tools/blender/capture/` : `build_prototype.py` (scène), `player_rig.py` (squelette R15 relevé dans Studio, héros de
  démonstration), `manga_kit.py` (aplats, contour), `decor.py` (vraies pièces de la Forêt) ; **`clips.py` (chorégraphie : poses clés
  du joueur ET du monstre dans le même clip), `solver.py` (IK, prise, câble, sans physique), `build_animation.py`**
  (écrit les actions, contrôle, planches, vidéo). Sorties : `assets/capture_anim/` (`capture_animations.blend`, `capture_demo.mp4`).
- 8 duos à 30 images/s : Launch (`Player_Launch` / `Monster_Hooked`), Pull_1 à 3 (`Player_Pull_N` / `Monster_Resist_N`, boucles),
  Flee (`Player_OffBalance` / `Monster_Flee`), Struggle (`Player_Hold` / `Monster_Struggle`, boucle), Power (`Player_PowerPull` /
  `Monster_Dragged`), Exhausted (`Player_Finish` / `Monster_Exhausted`, boucle). Tous sauf Launch et Exhausted commencent et
  finissent sur la même pose. `Gear_*` = grappin et câble, `Camera_*` = caméra ; os `DEMO_*` (écharpe) jamais exportés.
- **Effets** : liste datée `FX` de `clips.py` (effet, début, fin, ancre, force ; à réutiliser telle quelle dans Roblox), dessinés image par
  image par `effects.py` (un objet par dessin, collections `FX_<clip>`) : poussière, lignes de vitesse (bords de l'écran seulement),
  éclat d'impact, traits de choc, tension et éclairs du câble, onde au sol, aura (derrière le joueur), gouttes, surprise, souffle.
- Choix validés avec le prototype : monstre rapproché à ~11 studs, à l'écran du joueur seulement ; en fuite il se tourne puis est
  ramené face au joueur.
- Un seul rendu Blender à la fois : quatre en parallèle ont fait planter le pilote de la carte graphique.
- Le joueur en jeu garde son avatar : les animations visent le R15 (articulations `AnimationConstraint` dans cette place).
  Les monstres n'ont pas de peau : un os = une articulation Motor6D, pattes d'une seule pièce.

### Jeu en anglais (26/12/2026, demande du porteur) — testé en Play (1 joueur, MCP, PC), **à valider par le porteur**
- Tous les textes vus par les joueurs sont en anglais, écrits directement dans le code et dans `Workspace.Map` (panneaux, PNJ). Les noms français cités ailleurs
  dans ce fichier ne sont plus affichés : le nom actuel est dans la config. Restent en français : Output, menu Test et « Réglages » (Studio), commentaires.
- Vocabulaire : grapple, Coins, Stars, Summon, bond, slot (socle), Campaign, Endless Mode, wave, Workshop, rope, mount, « Shellport » (Port-Écaille).
  Nombres `12,345`, pourcentages `10%`, durées `1d 8h`. Une mutation se place avant le nom (« Golden Rune-Owl »).
- `Falotin` s'affiche « Lantern-Cap » et `Grimopaille` « Grimoire-Scarecat » (choix du porteur ; ids internes et sauvegardes inchangés). Aucune autre langue : une version française passerait par les outils de localisation de Roblox.
- `tools/studio/*.luau` écrit aussi les panneaux en anglais.
- Non testé : textes d'un combat, d'une capture et du mécanicien vus à l'écran, téléphone (débordements), socles, achats.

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

### Nouvelle map : chantier « Map » (résumé — journal complet dans [`docs/map-log.md`](docs/map-log.md))
**Lire `docs/map-log.md` avant tout travail sur la map** (coordonnées, hauteurs, versions de place, contenu de chaque
quartier, ce qui est en réserve) et le compléter à chaque étape (skill `map-building`). Ce résumé ne garde que l'essentiel.
- **Décisions** : style **voxel** ; construction guidée dans Studio (souvent via le MCP) ; seuls les **décors** sont
  construits (aucun système de combat, de boss, de boutique ou de mission pendant ce chantier) ; Fonderie retirée ;
  monstres de la Forêt et du Désert à remplacer par de nouveaux (noms originaux).
- **La map vit dans le fichier de place** (pas dans Rojo) : sauvegarder souvent ; copies de secours en `.rbxm` dans
  `assets/map-backups/` (non mappé par Rojo), jamais gardées dans la place (`MapBackups_v123.rbxm` contient les
  anciennes copies `ServerStorage.MapBackups.*`). Une copie garde ses tags dans l'attribut `_BackupTags`, sans vrais tags.
- **Bascule** (`World/MapMode`) : si `Workspace.Map` existe au démarrage, l'ancien camp et les anciennes zones ne sont pas
  construits, seuls les `SpawnLocation` de `Workspace.Map` restent actifs, les dalles `Baseplate*` sont supprimées
  (vide), et la zone sûre = `LobbyConfig.HUB_AREA`.
- **État** (23/12/2026, version de place 361 : les six mondes sont construits) : **hub refait de zéro, « Port-Écaille »**, une ville sur le dos d'une tortue
  géante dans une mer de nuages — testé via le MCP (1 joueur), **à valider par le porteur**. Écailles hexagonales à 3 niveaux
  autour de (0, 60) : place et Premier Grappin, 7 boutiques ouvertes + classements, spawn au sud (0, 162), 3 portails par quai,
  bases par la queue, belvédère sur la tête ; les pattes portent les pontons vers les mondes. Outils :
  `tools/studio/build_hub.luau` puis `build_hub_town.luau` (demandent `ServerStorage.HubKit`, à garder) ; ancien hub :
  `assets/map-backups/Hub_v1_quarters.rbxm`. Arène des boss, collines du hub et points d'accroche retirés. 6 îles des mondes
  (~750 × 750) reliées au hub par des ponts ; **Forêt enchantée** (refaite le 22/12/2026) = grande île à 3 niveaux
  (Clairière, Ruines, Arbre-mère avec salle secrète) + Bois sombre + îlot du Sanctuaire. **Désert** (22/12/2026, étapes 1 à 5 construites, plan : `docs/desert-plan.md`) = une île
  principale à 3 niveaux + le Canyon + 2 îlots, à 220 studs du hub ; sol complet, décor des 4 lieux, pas de monstres ; secret du tombeau à brancher (étape 7). **Volcan** (23/12/2026, version 339, zone ouverte sans monstres, grotte secrète,
  à valider par le porteur) = cratère flottant rempli de lave, 4 plateaux et un belvédère ; ciel de cendre publié. Le porteur autorise à réduire l'île du hub si un quartier reste vide.
  **Stand de la Boutique** à la place du Pavillon des événements, Astral-Nexus exposé avec son prix (tag `ModelShowcase`) le 26/12/2026 (testé en Play, 1 joueur, MCP), **à valider par le porteur**.
  **Podium du Chrono-Kraken** devant la Boutique le 27/12/2026 (version 611), **à valider par le porteur**.
  **Portique « LES BASES » agrandi, avatars du podium (tag `PodiumSpot`, `Effects/PodiumStars`) et bruits des boutiques (`Effects/ShopAmbience`,
  `SoundConfig.SHOP_CALLS`)** le 26/12/2026 (version 507 ; testés en Play, 1 joueur, MCP ; rendu du podium jamais vu), **à valider par le porteur**.
  **Bâtiments du hub détaillés** le 26/12/2026 (version 504 : boutiques, maisons, six barques, tortue qui ronronne ; testé en Play, 1 joueur, MCP), **à valider par le porteur**.
  **Tortue et pontons du hub détaillés** le 26/12/2026 (version 502 ; testés en Play, 1 joueur, MCP), **à valider par le porteur**. **Île du hub refaite** le 26/12/2026 (bord en écailles, pavage, maisons, phare, ballon, façades ; testé en Play, 1 joueur, MCP), **à valider par le porteur**. **Spawn du hub refait** le 26/12/2026 (rosace des mondes, canal, fontaines-tortues, griffes, porte du port ; testé en Play, 1 joueur, MCP), **à valider par le porteur**.
- **Code lié à la nouvelle map** : `ZoneConfig.world` + `World/WorldAreas` (îles d'un monde, rayon marchable mesuré ;
  monstres par île) ; `LobbyService` : invites « Voyager » / « Retour au hub » (tags `PortalMembrane`,
  `WorldReturnPortal`, `WorldEntry`), invites `LobbyAction` = `Soon` (« bientôt ») et `Bestiary`, panneaux
  `LeaderboardPanel` (attribut `Stat`), **sauvetage dans le vide** (sous Y −42 : entrée du dernier monde ou spawn ;
  `FallenPartsDestroyHeight` = −300) ; `SecretService` (volumes tagués `SecretZone`, `ZoneConfig.world.secrets`) ;
  `HubDecorController` (décor animé local : `DecorSpin`, `DecorSway` (palmes, toiles), `TitanEye` (yeux de la tortue), `EnergyLine` (câbles), `SummonCircle`, `GrappleDisplay`, `EquippedGrappleShowcase`,
  `DecorPiston`, `UpgradeSparkPoint`, `MarqueeLights`, `StylePreview`, `DecorPulseLight`, `ConfettiZone`, `WavingNpc`,
  `FireworkLauncher`, `PortalGlowTile`). Repères pour les systèmes futurs : `LaneBase`, `LaneDefenseLine`, `LaneSlot`,
  `LaneEnemySpawn`, `PortalPad`, `ShopCounter` (+ `ShopId`, `Wing`), `BossSpawnPoint`, `SecretMonsterSpawn`.
- **Règles de construction** (détail dans la skill `map-building`) :
  - repères : nord = −Z (regard à l'apparition) ;
  - **avatar de référence = R15 standard à l'échelle max** (3.82 × 6.34, HipHeight 2.77), jamais celui du porteur ;
    hauteur libre ≥ 7.5 sur tout passage (jamais < 6.8), largeur ≥ 5 ; tests à pied avec cet avatar
    (`HumanoidDescription` + parties du corps par défaut, `LoadCharacter` plutôt que téléporter) ;
  - marches franchissables : 0.6 de haut au plus, 1.5 de profondeur ;
  - jamais moins de **0,05 stud** entre deux faces parallèles qui se recouvrent ; jamais de poutre au milieu d'une fenêtre ;
    un parvis ne déborde pas sur une avenue au même niveau ;
  - `StreamingEnabled` actif ; budgets indicatifs : grand bâtiment ~400 parts, portail ≤ 150, monde ≤ 7 000.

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
├── assets/enemies/        # Planches de contrôle des ennemis des vagues 61 à 120
├── assets/ui_icons/       # Planches d'icônes de l'interface et leurs ids publiés
├── assets/ui_summon/      # Images de la fenêtre Invocation et leurs ids publiés
├── assets/sounds/          # Sons du champ de bataille fournis par le porteur (.mp3), publiés
├── assets/skins/           # Skins de grappin : .blend, rendus, maillages et ids publiés
├── assets/monsters/
│   ├── fbx/                # Modèles générés par Blender, à importer dans Studio
│   ├── previews/           # Rendus de contrôle (un par monstre + _lineup.png)
│   └── models/             # .rbxm sauvés depuis Studio -> ServerStorage.MonsterModels (Rojo)
├── tools/
│   ├── generate_ui_icons.py # Icônes de l'interface (SVG) -> planches PNG et IconConfig.luau
│   ├── generate_sounds.py  # Synthèse des effets sonores : py tools/generate_sounds.py assets/sounds
│   ├── dump_enemy_models.luau # Ennemis voxel -> JSON pour blender/preview_enemy_models.py (planches de contrôle)
│   ├── studio/build_base.luau # Générateur des bases, des crêtes et de l'hydre (lancé dans Studio via le MCP, hors Rojo)
│   ├── studio/build_hub.luau # Hub « Port-Écaille » : tortue, écailles, pontons, Premier Grappin, nuages (hors Rojo)
│   ├── studio/build_hub_town.luau # Hub : spawn, boutiques, portails, hameaux, à lancer après build_hub
│   ├── studio/build_parkour.luau # Générateur des parcours hub -> monde (remplacent les ponts, hors Rojo)
│   ├── studio/build_forest.luau # Forêt : sol, falaises, escaliers, ponts-racines (hors Rojo)
│   ├── studio/build_forest_decor.luau # Forêt : arbre géant, décor de chaque lieu, brume du vide, à relancer après build_forest
│   ├── studio/build_forest_grass.luau # Forêt : herbe animée sur le sol des îles (hors Rojo)
│   ├── studio/build_desert.luau # Désert : sol, falaises, escaliers, ponts de corde (hors Rojo)
│   ├── studio/build_desert_decor.luau # Désert : décor lieu par lieu (Oasis, éoliennes, Canyon, Temple), à relancer après build_desert
│   ├── studio/build_upper_worlds.luau # Montagnes glacées, Îles célestes, Dimension : sol, décor, secrets (hors Rojo)
│   ├── studio/build_volcano.luau # Volcan : cratère, lave, plateaux et décor en une fois (hors Rojo)
│   ├── studio/apply_slim.luau # Silhouettes SLIM des mondes : un modèle par monde, décor animé dans Live (hors Rojo)
│   ├── studio/build_base_hills.luau # Collines en Smooth Terrain + végétation autour des bases (skill terrain-hills)
│   └── blender/
│       ├── generate_monsters.py   # Modèles lisses des monstres (ancien style, Blender en ligne de commande)
│       ├── build_<monstre>.py     # Un script par monstre (falotin, bramble_bunny, spore_fox…) : modèle, rendus, animations
│       ├── build_nexus_attacks.py # Pièces des attaques d'Astral-Nexus -> assets/monsters/astral_nexus/attacks
│       ├── clock_kit.py           # Aides d'horlogerie (cadran, chiffres, rouages) du Chrono-Kraken
│       ├── build_kraken_attacks.py # Pièces des attaques du Chrono-Kraken -> assets/monsters/chrono_kraken/attacks
│       ├── build_spore_attacks.py # Pièces des attaques de Spore-Sovereign -> assets/monsters/spore_sovereign/attacks
│       ├── build_kintsu_attacks.py # Pièces des attaques de Kintsu-Revenant -> assets/monsters/kintsu_revenant/attacks
│       ├── build_aegis_attacks.py # Pièces des attaques d'Aegis-Core -> assets/monsters/aegis_core/attacks
│       ├── build_glacier_attacks.py # Pièces des attaques de Glacier-Wyrm -> assets/monsters/glacier_wyrm/attacks
│       ├── build_mirage_attacks.py # Pièces des attaques de Mirage-Seraph -> assets/monsters/mirage_seraph/attacks
│       ├── build_sylvan_attacks.py # Pièces des attaques de Sylvan-Sovereign -> assets/monsters/sylvan_sovereign/attacks
│       ├── world_kit.py           # Aides des monstres du Volcan et des Îles célestes
│       ├── mesh_kit.py            # Boîte à outils des monstres en maillages (volumes, tubes, toiles, comparaison)
│       ├── export_voxel_model.py  # Modèle voxel .blend -> module Luau de blocs (Config/VoxelModels)
│       ├── export_monster_mesh.py # Modèle voxel .blend -> maillages par articulation + atlas cuit (.glb)
│       ├── generate_skies.py      # Ciels voxel originaux (6 faces par ciel) -> assets/skies
│       ├── build_currency_icons.py # Étoile et pièce voxel -> assets/ui_icons/voxel
│       ├── build_ui_icons.py      # Les autres icônes : dessins SVG -> relief voxel -> assets/ui_icons/voxel
│       ├── build_summon_art.py    # Grotte, nid, œuf, coffre et halos de l'Invocation -> assets/ui_summon
│       ├── skins/                 # Skins de grappin : build_skins.py (8 objets) et skin_kit.py
│       └── make_monster_mesh_data.py # ids publiés -> World/MonsterMeshData.luau
├── docs/map-log.md        # Journal détaillé du chantier « Map » (sorti de ce fichier)
├── docs/desert-plan.md    # Plan du Désert (lieux, étapes, consignes du porteur)
├── docs/progression-plan.md # Plan de progression sur 10 h (zones, prix, monstres, mutations)
├── docs/campaign-plan.md # Plan de la Campagne : 15 vagues par zone, 90 vagues (découpage remplacé par 20 par zone) (proposé, à valider)
├── docs/monster-descriptions.md # Descriptions des monstres et ennemis manquants, pour les planches (proposé, à valider)
├── docs/monetization-plan.md # Plan des ventes en Robux (proposé, à valider)
├── docs/pets-plan.md     # Familiers : flair et lien d'affection (codé le 26/12/2026, à valider)
├── tools/sim/             # Simulateur d'équilibrage du champ de bataille (Lune) : battle_sim, opening_sim (slimes et gobelins), infinite_sim (mode Infini), calibrate, economy_sim (partie complète, modèle dans EconomyModel)
├── tests/run.luau          # Tests de la logique pure (Lune) : probabilités du gacha, pity, tirage pondéré
└── src/
    ├── server/                         # -> ServerScriptService.Server
    │   ├── init.server.luau            # Crée les remotes, init()/start() des services
    │   ├── AdminRules.luau             # Comptes admin et validation des demandes (pur, testé)
    │   ├── Battle/                     # Champ de bataille : EnemyRuntime, CampaignMode, InfiniteMode, BattleNet, BattleTypes
    │   ├── World/
    │   │   ├── LobbyBuilder.luau       # Camp des chasseurs (lobby de spawn) et portails de retour
│   │   ├── MapMode.luau            # Bascule ancienne map (code) / nouvelle map (Workspace.Map faite à la main)
    │   │   ├── ZoneUnlockButton.luau   # Borne « débloquer le monde » au départ de chaque parcours
    │   │   ├── WorldAreas.luau         # Îles d'un monde de la nouvelle map (lues et mesurées dans Workspace.Map)
    │   │   ├── GrappleModelBuilder.luau # Modèle 3D du grappin équipé dans l'outil (griffes en Motor6D)
    │   │   ├── GrappleModelData.luau   # GÉNÉRÉ : meshes, couleurs, positions et charnières des grappins
    │   │   ├── EnemyModelBuilder.luau  # Ennemis voxel du champ de bataille (slimes) : gabarits clonés, un joint animé
    │   │   ├── MonsterBuilder.luau     # Construit le Model d'un monstre (maillages, modèle Blender importé ou Parts)
    │   │   ├── MonsterMeshBuilder.luau # Monstre en maillages texturés (préchargés), repli sur les blocs
    │   │   ├── MonsterMeshData.luau    # GÉNÉRÉ : meshes, atlas, positions et pivots des monstres en maillages
    │   │   ├── PetModelBuilder.luau    # Publie les familiers en maillages (ReplicatedStorage.PetModels)
    │   │   ├── PetMeshData.luau        # GÉNÉRÉ : meshes, atlas, positions et pivots des familiers
    │   │   ├── ModelPublisher.luau     # Suit la publication des modèles 3D (attribut ModelsReady)
    │   │   ├── NexusFxBuilder.luau     # Publie les pièces 3D des attaques des monstres exclusifs
    │   │   ├── SkinModelBuilder.luau   # Outil habillé d'un skin de grappin, aperçus publiés
    │   │   ├── SkinMeshData.luau       # GÉNÉRÉ : meshes, atlas, positions et pivots des skins
    │   │   ├── MonsterModelStyle.luau  # GÉNÉRÉ par le script Blender : couleurs / rôles des morceaux
    │   │   ├── IslandBuilder.luau      # Île flottante voxel de la Forêt enchantée (sol, arbre géant, ruines, pont)
    │   │   └── ZoneBuilder.luau        # Sol et décor généré d'une zone
    │   └── Services/
    │       ├── SprintService.luau      # Endurance + WalkSpeed (autorité)
    │       ├── SecurityService.luau    # Garde-fou de déplacement (anti-téléportation / vitesse)
    │       ├── DataService.luau        # Profils DataStore : verrou de session, migrations, sauvegardes
    │       ├── CurrencyService.luau    # Solde de pièces (add / spend, serveur uniquement)
    │       ├── FriendService.luau      # Amis présents sur le serveur : bonus de capture
    │       ├── RewardService.luau      # Récompense des captures + statistiques
    │       ├── InventoryService.luau   # Grappins possédés / équipé, améliorations
    │       ├── BestiaryService.luau    # Bestiaire, récompenses de collection
    │       ├── ZoneService.luau        # Déblocage des zones, barrières, contrôle d'accès
    │       ├── PetService.luau        # Familiers : possédés, actif, bonus des captures
    │       ├── PetSenseService.luau   # Flair du familier actif : cible à signaler, points de lien des captures
    │       ├── MountService.luau      # Montures : possédées, choisie, qui est en selle
    │       ├── GrappleStoreService.luau # Achat des grappins en pièces (un par zone)
    │       ├── GachaService.luau       # Gacha gratuit : tirages, pity, doublons -> lien
    │       ├── LeaderboardService.luau # Classements mondiaux (OrderedDataStore) : écriture, lecture, noms
    │       ├── LobbyService.luau       # Camp : portails, zone sûre, tableau des meilleurs
    │       ├── PurchaseService.luau    # ProcessReceipt idempotent (achats Robux)
    │       ├── PassService.luau        # Game Passes : possession demandée à Roblox, multiplicateur de gains
    │       ├── PremiumGachaService.luau # Étoiles, styles cosmétiques, bannière Premium, PolicyService
    │       ├── PaidMonsterService.luau # Monstres payants : achat direct en Étoiles
    │       ├── SkinService.luau        # Skins de grappin : achat direct en Étoiles, choix du skin porté
    │       ├── SettingsService.luau    # Options du joueur (validées, sauvegardées)
    │       ├── MutationService.luau    # Mutations capturées et mutation active par espèce
    │       ├── SecretService.luau      # Zones secrètes des mondes (découverte, récompense)
    │       ├── ParkourService.luau     # Parcours hub -> monde : checkpoints, prime unique, portail débloqué
    │       ├── GuideService.luau       # Tutoriel guidé : objectifs, primes, repère
    │       ├── MissionService.luau     # Missions du jour et de la semaine
    │       ├── DailyRewardService.luau # Calendrier de connexion (7 jours)
    │       ├── TelemetryService.luau  # Statistiques envoyées à Roblox (entonnoirs, économie, événements)
    │       ├── ThanksService.luau      # Cadeau de remerciement, une seule fois
    │       ├── AdminService.luau       # Menu admin : dons, remise à zéro, sanctions, message (comptes d'AdminRules)
    │       ├── AchievementService.luau # Succès permanents payés en Étoiles
    │       ├── QuestClaimService.luau  # Bouton « Claim all » de la fenêtre Quêtes
    │       ├── BaseService.luau        # Bases individuelles : attribution, propriétaire, mécanicien, niveaux
    │       ├── BattleService.luau      # Champ de bataille : voies, pose, coups, base (modes dans Battle/)
    │       ├── CaptureService.luau     # Simulation serveur du mini-jeu de capture (clics + QTE)
    │       ├── DebugTuningService.luau # Réglage de la difficulté en direct (Studio uniquement)
    │       ├── DebugCheatsService.luau # Menu Test : pièces, Étoiles, captures, zones (Studio uniquement)
    │       ├── GrappleService.luau     # Outil Grappin + validation des tirs
    │       ├── MonsterService.luau     # Apparition pondérée, IA (promenade / fuite / téléportation)
    │       └── TestTargetService.luau  # Mannequins de test (désactivables)
    ├── client/                         # -> StarterPlayer.StarterPlayerScripts.Client
    │   ├── init.client.luau            # init()/start() des contrôleurs
    │   ├── AssetPreloader.luau         # Télécharge tous les assets pendant l'écran de chargement
    │   ├── ProgressFeed.luau           # Seul écouteur de ProgressUpdated : redonne l'état du joueur à chaque contrôleur
    │   ├── Controllers/
    │   │   ├── HudController.luau      # Compteur de pièces, gains / dépenses
    │   │   ├── MenuController.luau     # Menus (liste, ouverture), fenêtres, notifications, barrières locales
    │   │   ├── PetController.luau      # Menu Compagnons, familiers qui suivent les joueurs
    │   │   ├── MountController.luau    # Montures : monter / descendre, affichage local
    │   │   ├── GachaController.luau    # Menu Invocation, demandes de tirage, révélation
    │   │   ├── LobbyController.luau    # Panneaux des portails, autel, indicateur de zone sûre
    │   │   ├── BattleController.luau   # Champ de bataille : état de sa voie, invites des emplacements, coups
    │   │   ├── ShopController.luau     # Menu Boutique (Premium) + fenêtre Boutique cosmétique
    │   │   ├── GuideController.luau    # Tutoriel guidé : carte et repère
    │   │   ├── MissionsController.luau # Bouton et fenêtre Quêtes
    │   │   ├── ThanksController.luau   # Cadeau de remerciement : affiché dans un moment calme
    │   │   ├── AdminController.luau    # Bouton et fenêtre Admin, si le serveur l'annonce
    │   │   ├── SettingsController.luau # Menu Options (volumes, effets, noms)
    │   │   ├── SprintController.luau   # Entrées (Shift / bouton tactile / L3), FOV
    │   │   ├── GrappleController.luau  # Visée (clic / toucher / R2), prédiction, tirs des autres
    │   │   ├── CaptureSceneController.luau # Scène de capture manga (affichage seul, tous les monstres)
    │   │   ├── CaptureController.luau  # Entrées du mini-jeu (clics, touches QTE), tutoriel, sons
    │   │   ├── DebugController.luau    # Panneau « Réglages » (Studio uniquement)
    │   │   ├── MonsterVisualsController.luau # Animations procédurales, noms, effet de téléportation
    │   │   ├── ParkourController.luau  # Parcours : champignons rebondissants, dalles qui s'effondrent
    │   │   ├── PromptController.luau   # Invites du monde (« appuie sur E ») au style du jeu
    │   │   ├── SkyController.luau      # Image du ciel et musique : hub et mondes (local)
    │   │   ├── EnemyVisualsController.luau # Ennemis voxel (six familles) : mouvements, effets des capacités
    │   │   ├── MonsterInspectController.luau # Fiche de stats au survol (monstres posés, ennemis)
    │   │   └── HubDecorController.luau # Décor animé de la map (rotation, cercle d'invocation, stats, vitrine)
    │   ├── Effects/
    │   │   ├── GrappleVisual.luau      # Projectile, corde, impact, surbrillance, attraction
    │   │   ├── GrappleHolster.luau     # Grappin équipé dans le dos tant qu'il n'est pas en main
    │   │   ├── RopeFx.luau             # Effets des styles de corde, en blocs (tir, capture, cabine, Boutique)
    │   │   ├── SkinHead.luau           # Tête d'un skin au bout de la corde (tir, scène de capture)
    │   │   ├── SkinAnimator.luau       # Skin en main et geste du bras au lancer
    │   │   ├── GrappleToolAnimator.luau # Animation locale des grappins en main (griffes, lueur)
    │   │   ├── PetFx.luau             # Familier : bulle de flair, réactions, aura et traînée du lien
    │   │   ├── PetAnimator.luau       # Animation locale des familiers (pivots, BulkMoveTo)
    │   │   ├── CompanionModel.luau     # Modèles locaux des familiers et montures (ou blocs provisoires)
    │   │   ├── CaptureMotion/          # Clips de capture GÉNÉRÉS par export_roblox.py + lecture (init.luau)
    │   │   ├── CaptureFx.luau          # Effets manga de la scène de capture (réserve de pièces)
    │   │   ├── ChestOpening.luau       # Séquence d'ouverture plein écran : œuf de familier, coffre étoilé
    │   │   ├── CaptureAura.luau        # Aura du joueur pendant toute la capture, une par rareté (blocs)
    │   │   ├── CaptureEpic.luau        # Mise en scène des monstres Secret (bandes, titre, ciel, impact)
    │   │   ├── BattleFx.luau           # Destruction / reconstruction d'une base du champ de bataille
    │   │   ├── MonsterAttackFx.luau    # Effets d'attaque par monstre (événements datés, bourrasque)
    │   │   ├── AttackFx.luau           # Attaques au champ de bataille : frappes et impacts (réserve de pièces)
    │   │   ├── NexusAttackFx.luau      # Les cinq attaques longues d'Astral-Nexus (pièces 3D)
    │   │   ├── KrakenAttackFx.luau     # Les cinq attaques longues du Chrono-Kraken
    │   │   ├── SporeAttackFx.luau      # Les cinq attaques longues de Spore-Sovereign
    │   │   ├── KintsuAttackFx.luau    # Les cinq attaques longues de Kintsu-Revenant
    │   │   ├── AegisAttackFx.luau     # Les cinq attaques longues d'Aegis-Core
    │   │   ├── GlacierAttackFx.luau   # Les cinq attaques longues de Glacier-Wyrm
    │   │   ├── MirageAttackFx.luau    # Les cinq attaques longues de Mirage-Seraph
    │   │   ├── SylvanAttackFx.luau   # Les cinq attaques longues de Sylvan-Sovereign
    │   │   ├── PiecePool.luau          # Réserve de pièces 3D des effets d'attaque
    │   │   ├── EscapeFx.luau           # Effets des fuites spéciales (traînées, butte, leurres)
    │   │   ├── IdlePoser.luau          # Attente propre d'un monstre sur un modèle d'aperçu (stand du hub, Boutique)
    │   │   ├── MutationFx.luau         # Particules et lumière des monstres mutés
    │   │   ├── AshFall.luau            # Pluie de cendres autour de la caméra (Volcan)
    │   │   ├── ParkourPlatforms.luau   # Glace, nuages, vent et dalles intermittentes des parcours
    │   │   ├── ParkourHazards.luau     # Geysers et lave des parcours
    │   │   ├── SandWind.luau           # Sable et rafales autour de la caméra (Désert)
    │   │   ├── TitanEye.luau           # Regard de la tortue géante du hub (suit le joueur, cligne)
    │   │   ├── Culling.luau            # Ce qui est proche ou visible : évite d'animer le reste
    │   │   ├── Haptics.luau            # Vibrations du téléphone et de la manette (désactivables)
    │   │   ├── CameraShake.luau        # Secousse brève de la caméra (impacts proches, désactivable)
    │   │   ├── StarBurst.luau          # Étoiles qui filent vers le compteur (palier du mode Infini, « Claim all »)
    │   │   ├── ShopAmbience.luau       # Bruits de métier au comptoir proche (hub)
    │   │   ├── PodiumStars.luau        # Avatars des trois meilleurs chasseurs du monde sur le podium du hub
    │   │   ├── AmbiencePlayer.luau     # Ambiance sonore de chaque monde (fond et bruits isolés)
    │   │   ├── SoundPlayer.luau        # Lecture des effets sonores de SoundConfig (volumes du joueur)
    │   │   └── QualityManager.luau     # Effets réduits, mode Performance (mobile), noms des monstres
    │   └── UI/
    │       ├── CaptureGainsHud.luau    # Carte des gains d'une capture (barre d'EXP animée)
    │       ├── CoinsHud.luau           # Compteur de pièces + gains animés
    │       ├── Theme.luau              # Style « cartoon fantasy » : couleurs, polices, reliefs, pièce, barres, échelle
    │       ├── ModelPreview.luau       # Aperçus 3D (monstres, grappins, familiers, base) et vignettes
    │       ├── Logo.luau               # Logo du jeu (écran de chargement)
    │       ├── SideMenu.luau           # HUD : liste des menus (fixe sur PC, dépliable au doigt), boutons Hub, Base, Quêtes, Test
    │       ├── Window.luau             # Boîte à outils : fenêtre modale, cartes, boutons, notifications
    │       ├── GrapplesPanel.luau      # Fenêtre Grappins (équiper, améliorer)
    │       ├── BestiaryPanel.luau      # Fenêtre Bestiaire (découvertes, niveaux, mutations)
    │       ├── PetsPanel.luau         # Onglet Familiers de la fenêtre Compagnons
    │       ├── MountsPanel.luau       # Onglet Montures
    │       ├── GachaPanel.luau         # Fenêtre Invocation (probabilités exactes, pity, résultats)
    │       ├── ShopPanel.luau          # Fenêtre Boutique (monstre payant, boosts, bannière Premium, Étoiles, styles)
    │       ├── ShopArt.luau            # Visuels de la Boutique dessinés en code (rayons, corde, étoiles, coffre)
    │       ├── SettingsPanel.luau      # Fenêtre Options
    │       ├── GrappleStorePanel.luau  # Fenêtre Magasin de grappins (catalogue, achat en pièces)
    │       ├── UpgradesPanel.luau      # Fenêtre Atelier (niveau actuel -> suivant)
    │       ├── GuidePanel.luau         # Carte de l'objectif en cours et repère flottant
    │       ├── GuideArrow.luau         # Flèche du tutoriel sur le bouton à toucher
    │       ├── MissionsPanel.luau      # Fenêtre Quêtes (connexion, jour, semaine, succès)
    │       ├── PurchaseThanksCard.luau # Carte de remerciement après un achat en Robux
    │       ├── ThanksPopup.luau        # Petite carte du cadeau de remerciement
    │       ├── AdminPanel.luau         # Fenêtre du menu admin
    │       ├── BattleModesPanel.luau  # Fenêtre « Combat » : choix Campagne / Infini
    │       ├── MonsterCard.luau        # Fiche de stats qui suit le curseur
    │       ├── BattleHud.luau          # Bandeau Campagne / Infini, barre du boss, annonces, résultats, choix du monstre
    │       ├── CampaignEndingScreen.luau # Écran de fin de la Campagne (équipe, bilan, confettis)
    │       ├── LoadingScreen.luau      # Écran de chargement (jusqu'à la fin des assets et du profil)
    │       ├── StaminaBar.luau         # Barre d'endurance (construite en code)
    │       ├── GrappleHud.luau         # Surbrillance de visée + barre de recharge
    │       ├── TouchLayout.luau        # Places des boutons tactiles, autour du saut (téléphone, tablette)
    │       ├── RobloxTouchControls.luau # Joystick et saut de Roblox : mode gaucher, taille
    │       ├── TouchActions.luau       # Boutons tactiles ronds : courir, monture
    │       ├── TouchReticle.luau       # Viseur « Griffes » et bouton LANCER (tactile)
    │       ├── IconText.luau           # Icônes `:nom:` au milieu des textes, à la place des emojis
    │       ├── KeyCap.luau             # Touche en relief (invites du monde, bulle des QTE)
    │       ├── KeyLabel.luau           # Nom d'une touche selon le clavier du joueur (QWERTY, AZERTY…)
    │       ├── DifficultyBadge.luau    # Pastille FACILE / MOYEN / DIFFICILE / EXTRÊME (visée et capture)
    │       └── CaptureGui.luau         # Interface du mini-jeu + bouton TIRER + bandeau de résultat
    └── shared/                         # -> ReplicatedStorage.Shared
        ├── Constants.luau              # Nom du jeu, noms d'attributs
        ├── Remotes.luau                # Déclaration centralisée des RemoteEvents
        ├── Types.luau                  # Types partagés (PlayerData…)
        ├── Config/
        │   ├── AnalyticsConfig.luau   # Statistiques : entonnoirs, événements, types de transaction (pur, testé)
        │   ├── IconConfig.luau         # GÉNÉRÉ : icônes de l'interface (planche, case)
        │   ├── FeatureConfig.luau      # Menus en travaux (« WIP »), pur, testé
        │   ├── SprintConfig.luau       # Toutes les valeurs du sprint
        │   ├── EconomyConfig.luau      # Monnaie, récompenses de capture, bonus de série
        │   ├── GachaConfig.luau        # Bannières, poids, pity (module pur, testé)
        │   ├── OpeningConfig.luau      # Séquence d'ouverture : intensité et bruitages par rareté (pur, testé)
        │   ├── SummonArtConfig.luau    # Images publiées de la fenêtre Invocation et de la séquence d'ouverture
        │   ├── LeaderboardConfig.luau  # Classements mondiaux : statistiques, fréquence, comptes masqués (pur, testé)
        │   ├── LobbyConfig.luau        # Camp : position, portails, autel, tableau, zone sûre
        │   ├── BaseConfig.luau         # Bases individuelles : niveaux, prix, décors (pur, testé)
        │   ├── MonsterLevelConfig.luau # Niveaux des espèces au champ de bataille : EXP et prix (pur, testé)
        │   ├── BattleConfig.luau       # Champ de bataille (commun) : types d'ennemis, formules, force des monstres (pur)
        │   ├── CampaignConfig.luau     # Mode Campagne : vagues, boss de fin de vague (pur)
        │   ├── InfiniteConfig.luau     # Mode Infini : niveau sans plafond, Chaos, champions, boss (pur, testé)
        │   ├── BossConfig.luau         # Familles de boss : apparence, stats, capacité (pur)
        │   ├── EnemyModelConfig.luau   # Modèles voxel des slimes, réunis à ceux des gobelins (pur, testé)
        │   ├── GoblinModelConfig.luau  # Modèles voxel des gobelins, membres articulés (pur, testé)
        │   ├── AshenModelConfig.luau   # Modèles voxel des Cendreux (pur, testé)
        │   ├── SkyGuardModelConfig.luau # Modèles voxel de la Garde des nuées (pur, testé)
        │   ├── EchoModelConfig.luau    # Modèles voxel des Échos (pur, testé)
        │   ├── FrozenModelConfig.luau  # Modèles voxel des Gelés, membres articulés (pur, testé)
        │   ├── EnemyModelKit.luau      # Boîte à outils des modèles d'ennemis : types, pièces, pointes, membres (pur)
        │   ├── BattleRewardConfig.luau # Récompenses distinctes Campagne / Infini (pur)
        │   ├── GuideConfig.luau        # Tutoriel guidé et quêtes par monde : objectifs, chapitres, primes (testé)
        │   ├── MissionConfig.luau      # Missions du jour et de la semaine : liste, récompenses, coffres (pur, testé)
        │   ├── DailyRewardConfig.luau  # Calendrier de connexion : récompenses, monstre final (pur, testé)
        │   ├── ThanksConfig.luau       # Cadeau de remerciement : captures, Étoiles (pur, testé)
        │   ├── AchievementConfig.luau  # Succès : paliers et Étoiles (pur, testé)
        │   ├── PremiumConfig.luau      # Produits Robux, styles cosmétiques, bannière Premium (module pur, testé)
        │   ├── PassConfig.luau         # Game Passes x2 pièces et x2 EXP (pur, testé)
        │   ├── PaidMonsterConfig.luau  # Monstres payants : prix, puissance, rotation des offres (pur, testé)
        │   ├── ExclusiveMonsterConfig.luau # Monstres exclusifs (payant, calendrier) et leur puissance (pur, testé)
        │   ├── SkinConfig.luau         # Skins de grappin : prix, couleurs, geste (pur, testé)
        │   ├── QualityConfig.luau      # Niveaux de qualité visuelle, détection d'un appareil lent (pur, testé)
        │   ├── SettingsConfig.luau     # Options du joueur : défauts et validation (module pur, testé)
        │   ├── GrappleConfig.luau      # Stats des grappins, portée, recharge, visuel
        │   ├── PetConfig.luau         # Familiers : rareté, bonus, suivi (pur, testé)
        │   ├── MountConfig.luau       # Montures : rareté, vitesse (pur, testé)
        │   ├── GrappleStoreConfig.luau # Magasin : zone et prix de chaque grappin (pur, testé)
        │   ├── CaptureSceneConfig.luau # Scène de capture : monstres, ids des animations, seuils (pur, testé)
        │   ├── CaptureConfig.luau      # Difficulté par rareté, touches du QTE, réseau du mini-jeu
        │   ├── MonsterConfig.luau      # Monstres : rareté, poids, comportement, modèle en Parts / voxel
        │   ├── VoxelModels/            # GÉNÉRÉS par export_voxel_model.py (ex. Lycanforge.luau)
        │   ├── AttackConfig.luau       # Attaque de chaque monstre au champ de bataille (pur, testé)
        │   ├── NexusFxData.luau        # Pièces 3D publiées des attaques d'Astral-Nexus
        │   ├── KrakenFxData.luau       # Pièces 3D publiées des attaques du Chrono-Kraken
        │   ├── SporeFxData.luau        # Pièces 3D publiées des attaques de Spore-Sovereign
        │   ├── KintsuFxData.luau       # Pièces 3D publiées des attaques de Kintsu-Revenant
        │   ├── AegisFxData.luau        # Pièces 3D publiées des attaques d'Aegis-Core
        │   ├── GlacierFxData.luau      # Pièces 3D publiées des attaques de Glacier-Wyrm
        │   ├── MirageFxData.luau       # Pièces 3D publiées des attaques de Mirage-Seraph
        │   ├── SylvanFxData.luau       # Pièces 3D publiées des attaques de Sylvan-Sovereign
        │   ├── EscapeConfig.luau       # Méthode de fuite de chaque monstre (pur, testé)
        │   ├── MutationConfig.luau     # Mutations : chances, bonus, effets, apparence (pur, testé)
        │   ├── SpawnConfig.luau        # Îles des mondes par palier : cap, poids par rareté, EXP (pur, testé)
        │   ├── ZoneConfig.luau         # Zones : emplacement, taille, monstres max, décor
        │   ├── SkyConfig.luau          # Ciel, lumière, brume, étalonnage, vent : hub et mondes
        │   ├── RarityConfig.luau       # Raretés : noms, couleurs, ordre
        │   └── SoundConfig.luau        # Ids et volumes des effets sonores
        └── Modules/
            ├── RateLimiter.luau        # Anti-spam par joueur (seau à jetons)
            ├── Signal.luau             # Événements entre modules d'un même côté
            ├── PreloadLogic.luau       # Écran de chargement : ids des configs, pourcentage (pur, testé)
            ├── PromptTimer.luau        # Chrono d'une touche du QTE, lancé à l'affichage (pur, testé)
            ├── MessageOrder.luau       # Écarte les états arrivés en retard (UnreliableRemoteEvent) (pur, testé)
            ├── StateFeed.luau          # Dernier état reçu de chaque partie, redonné aux écouteurs tardifs (pur, testé)
            ├── PetMotion.luau         # Angles des parties mobiles des familiers (pur, testé)
            ├── PetLogic.luau          # Règles des familiers : actif, bonus (pur, testé)
            ├── MountLogic.luau        # Règles des montures : choix, droit de monter (pur, testé)
            ├── SummonCatalog.luau     # Fiche commune familiers / montures pour l'Invocation (pur, testé)
            ├── CaptureSceneLogic.luau  # Choix du clip de la scène de capture (pur, testé)
            ├── CaptureLogic.luau       # Difficulté de capture selon la zone (pur, testé)
            ├── ShortNumber.luau        # Grands nombres lisibles : 12,345 puis 1.24M (pur, testé)
            ├── ShopLogic.luau          # Coffre étoilé, prix des cordes, étiquette de réduction (pur, testé)
            ├── GachaLogic.luau         # Règles du tirage : pool, probabilités exactes, pity (pur, testé)
            ├── OpeningLogic.luau       # Séquence d'ouverture : déroulé, fausse alerte, éventail (pur, testé)
            ├── StarFarm.luau           # Étoiles des captures, 50 par heure au plus (pur, testé)
            ├── EggGauge.luau           # Jauge d'œuf remplie par les captures (pur, testé)
            ├── SaveLogic.luau          # Règles de sauvegarde : format, verrou, migrations (pur, testé)
            ├── SessionGate.luau        # Un seul passage par joueur dans ce serveur : retour rapide (pur, testé)
            ├── MoveGuard.luau          # Règles du garde-fou de déplacement (pur, testé)
            ├── ReceiptLedger.luau      # Reçus Robux en cours de traitement (pur, testé)
            ├── BaseLogic.luau          # Règles des bases : socles débloqués, coût, poses sauvegardées (pur, testé)
            ├── ParkourTiming.luau      # Cycle des geysers et rideaux de lave (pur, testé)
            ├── ParkourLogic.luau       # Règles des parcours : checkpoints dans l'ordre (pur, testé)
            ├── BattleLogic.luau        # Règles du champ de bataille : ciblage, résistance, pose (pur, testé)
            ├── GuideLogic.luau         # Règles du tutoriel guidé (pur, testé)
            ├── LeaderboardLogic.luau   # Classement mondial corrigé par les joueurs présents (pur, testé)
            ├── MissionLogic.luau       # Règles des missions : tirage, progression, réclamation (pur, testé)
            ├── DailyRewardLogic.luau   # Règles du calendrier de connexion (pur, testé)
            ├── AchievementLogic.luau   # Règles des succès : palier en cours, réclamation (pur, testé)
            ├── BattleDifficulty.luau   # Difficulté des deux modes (pur, testé)
            ├── AttackShots.luau        # Tirs en vol : dégâts à l'impact, dégâts de zone (pur, testé)
            ├── AttackMotion.luau       # Mouvements d'attaque des monstres posés (pur, testé)
            ├── AttackCombo.luau        # Attaques longues : choix et temps en cours (pur, testé)
            ├── EnemyGait.luau          # Démarches des ennemis à membres (pur, testé)
            ├── EnemyAbilities.luau     # Capacités des ennemis et boss, communes serveur / simulateur (pur, testé)
            ├── BattleRewards.luau      # Récompenses des deux modes (pur, testé)
            ├── CampaignEnding.luau    # Bilan de fin de Campagne, calculé par le serveur (pur, testé)
            ├── BattleSim.luau          # Simulation du champ de bataille pour l'équilibrage (pur, objectifs testés)
            ├── AimAssist.luau          # Assistance à la visée tactile : classement des cibles (pur, testé)
            ├── RayBox.luau             # Rayon contre boîte : monstre sous le curseur (pur, testé)
            ├── EscapeLogic.luau        # Trajets de fuite : avancée, hauteur, efforts (pur, testé)
            ├── IdleMotion.luau         # Attente propre à un monstre : respiration et gestes (pur, testé)
            ├── MonsterGait.luau        # Démarches des monstres selon la distance parcourue (pur, testé)
            ├── MutationLogic.luau      # Règles des mutations : tirage, collection, effets des coups (pur, testé)
            ├── SteerLogic.luau        # Choix de direction des monstres, marge de détection (pur, testé)
            ├── RopeMotion.luau         # Mouvements des blocs autour des cordes stylées (pur, testé)
            ├── SkinMotion.luau         # Mouvements des skins de grappin (pur, testé)
            ├── SkinRig.luau            # Poses des skins en CFrame, commun serveur / client
            ├── TailMotion.luau        # Mouvement des queues articulées (pur, testé)
            ├── WorldShape.luau         # Emprise au sol d'un monde : îles et espace entre elles (pur, testé)
            ├── PaidMonster.luau        # Monstre payant : prix à une date, stats (pur, testé)
            ├── DefenderRoster.luau     # Stats d'un monstre posé, commun serveur / interface
            ├── ZonePower.luau          # Rang de zone des monstres, monté par les collections complètes (pur, testé)
            ├── SpawnShape.luau         # Forme d'une aire de monstres : disque + rectangles (pur, testé)
            ├── SpawnLogic.luau         # Poids et chances d'apparition par île (pur, testé)
            ├── MonsterLevelLogic.luau  # Règles des niveaux des espèces : coût, EXP, réclamation (pur, testé)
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
| `terrain-hills` | Collines « comme au hub » en Smooth Terrain + végétation clonée de `Hub.HillVegetation` (outil `tools/studio/build_base_hills.luau`, pièges : décalage d'affichage de 2, `task.wait` avant les rayons) |
| `map-building` | Chantier Map : construire / corriger des décors dans `Workspace.Map` via le MCP (avatar max, gabarits des objets, marches, écart de 0,05, tags, copie `.rbxm`, relevé des superpositions, test à pied, mise à jour de `docs/map-log.md`) |
| `roblox-vfx` | Effets visuels (particules, Beam, Trail, lumières, Highlight) : côté client, déclenchés par le serveur, compatibles avec les effets réduits (`QualityManager`, `Emit` ignore `Enabled`), couleurs de rareté, recettes, vérification dans Studio |
| `roblox-building` | Construire / corriger la map via le MCP : z-fighting, interstices, collisions, assets du Store, éclairage — tiers, MIT |

Skills tiers : source et version dans `.claude/skills/THIRD_PARTY.md` ; en cas de conflit, ce fichier prévaut.

**Plugin `roblox-dev`** (Anthropic Directory, communauté, activé le 21/12/2026 sur le compte claude.ai du porteur du projet) :
skills Luau qui se déclenchent seuls (`roblox-architecture`, `roblox-security`, `roblox-datastores`, `roblox-performance`,
`roblox-ui`, `roblox-testing`, `luau-strict-typing`, `new-system`, `review`, `setup`) et agent `roblox-reviewer`.
**Ce fichier et les skills du projet priment toujours** : architecture (un seul Script / LocalScript, enregistrement
explicite des modules, remotes déclarés dans `Remotes.luau`), sauvegarde (`DataService` / `SaveLogic`, verrou de session ;
pas de ProfileService ni d'autre bibliothèque), tests (Lune), conformité du gacha, style d'interface (`UI/Theme`).
Ne jamais lancer ses commandes `setup` ou `new-system` telles quelles : elles créeraient une autre structure de projet.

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
  InventoryService     (6)  grappins possédés / équipé, améliorations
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
- **Suite plus rapide** : `lune run tests/run i/8` lance une part ; les huit en parallèle = toute la suite (45 s au lieu de 1 min 40).
- Tests automatisés : `lune run tests/run` (logique pure : gacha gratuit et Premium, tirage pondéré, sauvegarde), aussi lancés par la CI. Les modules
  testés ne doivent utiliser aucune API Roblox (le chargeur de `tests/run.luau` simule `script.Parent` et les chemins
  d'instances à toute profondeur, ex. `script.Parent.Parent.Config.X`).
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
