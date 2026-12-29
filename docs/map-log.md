# Journal du chantier « Map » — Hook Hunters

Sorti de `CLAUDE.md` le 21/12/2026 pour alléger le contexte chargé à chaque session (contenu inchangé).
À lire avant tout travail sur la map ; à compléter à chaque étape (voir la skill `map-building`).
Le résumé et les règles à connaître sans ouvrir ce fichier restent dans `CLAUDE.md` (section « Nouvelle map »).

## Panneaux et PNJ en anglais (26/12/2026, version de place 564)
- 190 textes et attributs de `Workspace.Map` traduits (enseignes, portails, noms d'îles, bases, PNJ). Aucune géométrie modifiée ; pour revenir en arrière, reprendre une version de place antérieure à la 564.
- Restent en français : les panneaux cachés de `ServerStorage.HubChantier` (inutilisés). Les générateurs de `tools/studio/` écrivent maintenant en anglais.
- Vu en Play (1 joueur, MCP), à valider par le porteur.

## Nouvelle map : chantier « Map » (plan général validé le 19/12/2026)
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
  - **21/12/2026 : les repères du champ de bataille sont lus par `BattleService`** (défense de voie, voir CLAUDE.md) :
    numéro de voie = attribut `Lane` du Model `LaneN` (absent de `Base`, `DefenseLine`, `EnemySpawn`) ; emplacements
    numérotés `Slot` 1 à 6 sans trou ; route = du centre de `EnemySpawn` (Z −473, dessus 0.6) au centre de
    `DefenseLine` (Z −263). Les emplacements 2 et 5 sont sur l'axe de la route : les ennemis les traversent.
    Ne pas déplacer ni renommer ces repères sans relancer un test du champ de bataille.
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
  - **Refonte du hub en quartiers (plan validé le 20/12/2026, d'après le texte du porteur du projet : son image de
    référence, différente, a été écartée par lui)**. Nord en haut (−Z), contour et deux niveaux de l'île gardés (sol 8.2 au
    nord de Z 149, terrasse 12.2 au sud), ponts vers les mondes et champ de bataille inchangés. Quartiers :
    place centrale (0, 60) R 80 (cristal monumental, spawn) ; **portails** nord-ouest (X −340 à −40, Z −160 à −20,
    plateforme circulaire à 12.2 centrée vers (−190, −85)) ; **village** nord-est (X 40 à 340, Z −160 à −20, place vers
    (190, −85)) ; **arène des boss** ouest (X −340 à −95, Z 15 à 150, centre vers (−225, 80), entrée à l'est) ;
    **services** est (rue marchande Z 72 à 88 : Magasin de grappins et Atelier au nord, Invocation et Cosmétiques au sud) ;
    **administratif** sud-est sur la terrasse (X 100 à 330, Z 155 à 250 : Missions, Classements, Événements) ;
    **jardins + Bestiaire** sud-ouest (proposition, absent du texte) ; sud : grand escalier et promenade. L'îlot de l'est
    (ancienne arène) deviendra un belvédère d'où part le pont de la Dimension. Bannières au nom de **Hook Hunters**.
    Ordre : 1 sol et chemins → 2 place et cristal → 3 portails → 4 services → 5 arène → 6 village → 7 administratif →
    8 sud-ouest et décor. Une étape validée avant la suivante.
    - **Étape 1 faite (version de place 139 ; avant : version 137)** — testée via le MCP, à valider :
      - **En réserve** dans `ServerStorage.HubChantier` (rien de supprimé, tags gardés) : `Shops` (les 8 bâtiments),
        `Hub` (`Monument`, `Props`, `Gardens`), `Town` (maisons, places, marché, lampadaires, PNJ), `OldPaths`
        (anciens chemins). Les 6 arches des portails (voyage vers la Forêt) et l'arène des boss restent en place jusqu'à
        leurs étapes. Pendant le chantier, les comptoirs, le pupitre du Bestiaire et les panneaux de classement sont
        donc absents de la map.
      - 14 trous de la terrasse comblés (restes des collines supprimées, X ±56 à ±186, Z 245 à 340 : on voyait le vide à
        travers l'île) : herbe + roche, attribut `FilledHole`.
      - Place (bandes + motifs) et spawn déplacés de +60 en Z et +0.05 en Y (dessus 8.65) : spawn en (0, 9.15, 60).
      - `Hub.Paths.QuarterPaths` (pavés `beaa87`, escaliers `d6c4a0`) : vers le pont du champ de bataille (X ±8), portails
        et village (diagonales de 12), arène (Z 72 à 88), rue marchande jusqu'à X 340 + raccord vers l'avenue est et
        l'îlot, avenues est / ouest prolongées jusque sous la place (X ±31), pied du grand escalier ; deux escaliers de
        7 marches (0.57 × 1.57, X ±92 à ±108, Z 138 à 149) vers la terrasse ; sur la terrasse : promenade (X ±8), bandes
        X ±92 à ±108, ceinture sud (Z 302 à 318), allées vers les ponts de la Forêt et de la Glace, raccords dans l'axe
        des ponts du Désert, du Volcan, de la Forêt et de la Glace. Hauteurs : avenues et chemins droits 8.6, place 8.65,
        diagonales 8.7 ; terrasse 12.6 / 12.65 / 12.7. Les chemins des portails, du village et de l'arène s'arrêtent
        là où ces quartiers seront construits.
      - Le bord de la terrasse est à **Z 149** (et non 150) : dernière marche de l'escalier existant ramenée à Z 149.
      - Testé à pied avec l'avatar max (6.34, HipHeight 2.77) : les 11 trajets depuis le spawn (pont du champ de
        bataille, bouts des chemins des portails / du village / de l'arène, pont des Îles célestes, îlot est, ponts du
        Désert, du Volcan, de la Forêt et de la Glace), les 3 escaliers dans les deux sens. Relevé des faces
        superposées : 0 cas.
    - **Étape 2 faite (version de place 143)** — testée via le MCP, à valider. Demande du porteur du projet : intégrer
      aussi les suggestions de l'assistant à chaque étape. `Hub.Plaza` :
      - `Pattern` : anneau intérieur R 31.5 (ardoise, 1 bloc sur 5 en néon violet, dessus 8.75), anneau extérieur R 59.5
        (brique), 9 **rayons aux couleurs des quartiers** de R 33.6 à 57.4 qui pointent vers les sorties (pas de rayon
        sud : le spawn est dessus). Anciens motifs en réserve (`HubChantier.Hub.PlazaInlays_old`).
      - `CrystalMonument` (52 pièces) : socle octogonal à 3 gradins (« HOOK HUNTERS » sur les 4 faces, liseré néon),
        **grand cristal flottant** (verre + cœur néon `6a4dff`, pointes, lumière, étincelles ; sommet ~46) qui tourne et
        flotte (`DecorSpin`), 6 éclats fixes penchés, 2 anneaux flottants qui tournent en sens inverse. Sans collision
        au-dessus du socle.
      - `WorldSockets` : **6 socles des mondes** à R 23, chacun tourné vers le départ de son pont (nom sur la face
        extérieure, liseré et gemme tournante à la couleur du monde, attribut `WorldId`).
      - Spawn déplacé en **(0, 9.15, 110)**, au sud du cristal, tourné vers lui (nord).
      - `IslandMapBoard` : panneau **« Plan de l'île »** en (22, 98), devant à droite du spawn (`SurfaceGui` : quartiers,
        ponts, « Tu es ici »). Emplacement choisi pour ne couper aucun trajet du spawn vers une sortie.
      - `Decor` : 4 jardins dans les espaces libres entre les sorties (−11°, 54°, 126°, 191° ; plate-bande, arbre en
        fleurs roses, buissons, fleurs, cristaux lumineux), 4 bancs (`Seat`, jardins nord seulement : ceux du sud
        coupaient le trajet spawn → escaliers sud-est / sud-ouest), 6 lanternes, **8 bannières Hook Hunters**.
      - `Thresholds` : **seuil coloré à l'entrée de chaque quartier** (dalle de 12 à la couleur du quartier, lanternes de
        la même couleur, panneau au nom du quartier côté place et « Place centrale » côté quartier). Couleurs : champ de
        bataille `8a8f99`, portails `8e7cc3`, Îles célestes `e2d6a8`, arène `c0563f`, village `d9a45b`, Dimension
        `9b6bd6`, boutiques `4fb3a9`, administratif `5b86c4`, sud `e8d8b0`, jardins `7fb069`. Les seuils des avenues
        sont à X ±112–124, après le croisement avec les diagonales ; les diagonales des portails et du village n'ont de
        lanterne que du côté opposé à l'avenue.
      - Place : ~640 pièces, 22 lumières. Boîte à outils des scripts MCP : `_G.HB` (non versionnée).
      - Testé à pied avec l'avatar max : apparition (regard au nord), les 10 sorties depuis les passages du spawn, tour
        du cristal, banc. Côté client : le cristal, les anneaux et les gemmes tournent. Relevé des superpositions : 0 cas.
    - **Étape 3 faite (version de place 144)** — testée via le MCP, à valider. `Hub.PortalQuarter` (attributs `Center`
      = (−192, 12.2, −80), `Radius` = 52) :
      - `Platform` : disque Ø 104 en bandes (roche + dessus pavé `c9c2dc` à 12.2) et avancée dans l'axe de la diagonale ;
        `Stairs` : 6 marches de 0.59 × 1.5 (14 de large) du chemin (8.7) à 12.25 ; `Path_NW_Portals` raccourci jusqu'au
        pied de l'escalier. `Balustrade` (R 51, gemmes violettes sur les poteaux), ouverte devant l'escalier (31.8°).
      - `EntranceArch` : grande arche « PORTAILS » au-dessus de la diagonale (passage 17 × ~22), cristaux au sommet.
      - **Les 6 arches** (`Map.Portals.Portal_<Id>`, déplacées depuis la terrasse) sur un cercle R 40, tournées vers le
        centre, esplanade (`PortalPad`) devant ; ordre (sens horaire depuis l'escalier, même ordre que les ponts) :
        Dimension 61.8°, Forêt 121.8°, Désert 181.8°, Volcan 241.8°, Glace 301.8°, Îles célestes 1.8°. Attributs
        ajoutés : `DisplayName`, `PlatformAngle`. Sous-modèle `Dressing` : liserés lumineux, clé de voûte éclairée et
        décor du monde de chaque côté (champignons, cactus, basalte et lave, pics de glace, colonnes et nuages,
        obélisques à éclats flottants `DecorSpin`). L'arrière des arches n'est pas un passage (décor et lanternes).
      - `GlowRing` : 6 arcs de 7 dalles en verre à R 18 (tag `PortalGlowTile`, attribut `WorldId`) : celles d'un monde
        passent en néon quand le joueur est sur l'esplanade de son arche (`HubDecorController`, local).
      - `CompassDais` : socle à 2 gradins, cristal-boussole flottant qui tourne, 6 pointeurs fixes aux couleurs des mondes.
        `Lanterns` : 5 lanternes entre les arches.
      - **Arches des mondes pas encore jouables** : invite « Bientôt » (`LobbyAction` = `Soon`, `LobbyService`) qui
        affiche « 🚧 <nom> : bientôt disponible ! » (2 s minimum entre deux notifications ; tout `ProximityPrompt` posé dans la map avec l'attribut `LobbyAction` = `Soon` fait de même, nom = `ObjectText`). Forêt : « Voyager ».
      - Testé à pied avec l'avatar max : spawn → arche d'entrée → escalier → les 6 esplanades → dais → sortie ;
        invite « Bientôt » de la Dimension (notification reçue), dalles allumées sur l'esplanade, voyage vers la Forêt
        depuis la nouvelle arche. Relevé des superpositions : corrigé (marches, linteau). Terrasse sud libérée.
    - **Étape 4 faite (version de place 146)** — testée via le MCP, à valider. Rue marchande (quartier des boutiques) :
      - **Rue déplacée** : `Path_East_Market` en Z 60.5 à 76.5 (au lieu de 72 à 88), de la place à X 298 (au-delà, le bord
        de l'île passe sous la rue) ; `Path_East_Link` déplacé en X 282 à 298 (Z 9 à 68.5) vers l'avenue est ;
        `Threshold_Services` suit la rue. Raison : au sud, les **ailes de la terrasse** (12.2) commencent à Z 125 pour
        X 150 à 275, et le bord de l'île est à X ~295 dès Z 80 : les bâtiments du sud doivent s'arrêter avant Z 125.
      - **4 grands bâtiments** sortis de `HubChantier.Shops` vers `Map.Shops`, portes face à face :
        nord (façade au sud, Z 44.45) `Hall_GrappleStore` (porte en X 150) et `Hall_Upgrades` (X 250) ; sud (façade au
        nord, Z 92.55) `Hall_Summoning` (X 150) et `Hall_Cosmetics` (X 250). **Parvis raccourcis à 16 studs** devant la
        façade (dalles et bordures recoupées, lampadaires avancés de 10, incrustations avancées de 5, étal de
        l'Invocation et incrustations au-delà supprimés, bancs de l'Invocation avancés). Restent en réserve : Missions,
        Classements, Événements, Bestiaire.
      - `Hub.MarketStreet` (~170 pièces) : `StreetArch` « RUE DES CHASSEURS » à X 108 (enseigne des deux côtés, linteau à
        ~27, lanternes) ; `Garlands` : 4 paires de lampadaires (X 120, 182, 218, 282) reliées par des guirlandes d'ampoules
        au-dessus de la rue (≥ 18 du sol) ; `FountainSquare` : place pavée R 18 en (200, 68.5) **sur l'axe de la rue**
        (on contourne la fontaine), fontaine à 3 vasques avec jets d'eau et **grappin doré qui tourne** (`DecorSpin`),
        4 bancs en diagonale à R 15.5 (à R 12, ils fermaient le tour de la fontaine), 2 étals au bord nord et sud.
      - Testé à pied avec l'avatar max : spawn → arche → les 5 comptoirs (grappins, invocation gratuite et Premium,
        atelier, cosmétique), tour complet de la fontaine, bout de la rue → avenue est → place. Relevé des
        superpositions entre éléments assemblés : 0 cas.
    - **Étape 5 faite (version de place 148)** — testée via le MCP, à valider. `Hub.BossQuarter` (attribut `Center` =
      (−212, 0, 78) ; ~630 pièces) : amphithéâtre de pierre rouge **R 46**, entrée à l'est (le bord ouest de l'île est à
      X ~−310 et l'aile sud de la terrasse commence à Z 125 : l'arène s'arrête à Z 124).
      - `Amphitheater` : piste de sable R 22 (dessus 8.6) avec emblème, 3 gradins de 2 studs (10.6 / 12.6 / 14.6 : on les
        monte en sautant), **chemin de ronde** R 37 à 43.5 (16.6), parapet en brique (19.6) à créneaux, couloir de la porte
        (12 de large, murs `PassageWalls` qui ferment aussi les deux bouts du chemin de ronde : on en fait le tour par
        l'ouest).
      - `Stairs` : 2 escaliers extérieurs à ±35° (14 marches de 0.57 × 1.5, 8 de large, murets) du sol au chemin de ronde,
        d'où l'on voit la piste : c'est la tribune ouverte.
      - `Gatehouse` : 2 tours crénelées, linteau « ARÈNE DES BOSS », œil lumineux, torches (`Fire`), **herse fermée**,
        panneau « Combats de boss bientôt ! » et invite « Bientôt » (prompt posé dans la map, `LobbyAction` = `Soon`).
      - `Banners` (6 bannières de boss sur la façade), `Braziers` (7 braseros sur les créneaux), `BossStage` : estrade à
        l'ouest de la piste ; **`BossSpawnPoint` (tag) déplacé ici** depuis l'ancienne arène.
      - `Path_West_Arena` recentré sur Z 78 (Z 70 à 86) et `Threshold_Arena` avec lui.
      - **Ancienne arène** de l'îlot est rangée dans `ServerStorage.HubChantier.OldBossArena` (entrée, plateforme, gradins,
        scène) ; restent sur l'îlot : `Mesa`, `Causeway`, `BossIsland` (départ du pont de la Dimension, futur belvédère).
        **Supprimée de la réserve le 22/12/2026** à la demande du porteur (15 pièces ; copie relue avec Lune :
        `assets/map-backups/OldBossArena_removed.rbxm`). `Hub.BossQuarter` n'est pas touché.
      - Testé à pied avec l'avatar max : spawn → porte, escalier sud-est, tour complet du chemin de ronde, escalier
        nord-est, descente des gradins jusqu'à la piste, remontée en sautant, retour à la place ; invite « Bientôt » de la
        herse (notification reçue). Relevé des superpositions : braseros posés sur les créneaux, 0 cas.
    - **Étape 6 faite (version de place 151)** — testée via le MCP, à valider. `Hub.Village` (attribut `SquareCenter` =
      (200, 0, −75) ; ~1 170 pièces) :
      - `WellSquare` : place du puits de la réserve (pavage 60 × 44, dessus 8.6, puits, 2 étals, chariot, massifs, bancs),
        déplacée en (200, −75) ; l'étal ouest est dans le coin sud-ouest (il bloquait l'arrivée de la diagonale), les deux
        arbres sont sur l'herbe à côté des maisons 06 et 05 (ils bloquaient leurs portes).
      - `Houses` : 9 maisons visitables de la réserve, façade vers la place : rangée nord (Z −110, X 116 à 228 :
        `House_01`, `02`, `17`, `03`, `04`), sud (Z −40 : `House_06` X 176, `House_05` X 224), est (X 252 : `House_18`
        Z −88, `House_07` Z −62). Restent 13 maisons en réserve (`HubChantier.Town.Houses`).
      - `NPCs` : 6 PNJ de la réserve (Rosalie, Tobin, Gaspard, Mila, Fenouil, Odette), `WavingNpc` gardé. `Lamps` : 8
        lampadaires.
      - `Garden` : **potager** clôturé (X 64 à 108, Z −95 à −68, entrée à l'est) : 4 planches de légumes (citrouilles,
        choux, carottes, baies ; légumes sans collision, on traverse), épouvantail, cabane à outils, panneau « 🥕 Potager ».
      - `Pen` : **enclos des petits monstres** (X 240 à 278, Z −126 à −104, entrée au sud) : abreuvoir, bottes de foin,
        clapier, panneau ; 4 petits monstres apprivoisés en décor (`Critters` : Moussette, Champichou, Luciolon, Cailloux,
        tag `DecorSpin` : ils tournent sur eux-mêmes et flottent ; aucun système, pas des monstres capturables).
      - Chemins : `Path_NE_Village` prolongé jusqu'à la place (X 170) ; `Path_Village_Lane` (X 194 à 206, Z −53 à −9)
        relie la place à l'avenue est.
      - **Belvédère de l'îlot est** (`Map.BossArena.Belvedere`, 241 pièces, sur la `Mesa`, dessus 12.2) : allée depuis la
        chaussée, place ronde R 18 en (505, 0), kiosque octogonal en marbre à toit bleu (lanterne, orbe violet), 4 bancs
        tournés vers le large, 3 longues-vues, poteau « BELVÉDÈRE » (→ Dimension (bientôt), → Hub), 3 jardinières,
        garde-corps sur le pourtour (ouvert vers la chaussée et le pont), allée jusqu'au portique du pont de la Dimension.
      - Testé à pied avec l'avatar max : spawn → diagonale → place, maisons 03, 07 et 06 (entrée, intérieur, sortie),
        enclos, potager, ruelle → avenue est → pont de l'îlot → belvédère → kiosque → départ du pont de la Dimension,
        longue-vue, retour. Petits monstres animés côté client. Relevé des superpositions : 0 cas visible.
    - **Étape 7 faite (version de place 153)** — testée via le MCP, à valider. Quartier administratif sur la terrasse
      sud-est (dessus 12.2), autour de l'esplanade `Hub.AdminQuarter` (attribut `Center` = (180, 12.2, 207), 132 pièces),
      posée sur `Path_SE_Forest` (la diagonale vers le pont de la Forêt la traverse) :
      - Sortis de `HubChantier.Shops` vers `Map.Shops`, montés de 4 (plateau → terrasse) et tournés vers l'esplanade :
        `Hall_Missions` (centre (132, 168), façade au sud, porte en Z ~171), `Monument_Leaderboards` (centre (198, 168),
        façade au sud), `Hall_Events` (centre (172, 243), façade au nord). Le bord de la terrasse (X ~240 à Z 160, X ~200
        à Z 260) limite l'emprise. Reste en réserve : `Hall_Bestiary` (étape 8).
      - `Esplanade` : disque pavé R 22 (dessus 12.8), bordure bleue (dessus 12.62 : sous les allées et la diagonale),
        anneau bleu, rose des vents dorée. `ClockTower` : tour de l'horloge au centre (base en marbre, fût en brique,
        4 cadrans à 10 h 10, toit bleu à gradins, flèche et drapeau « HH », plaques « HOOK HUNTERS »). `Decor` : 4 bancs
        (65°, 155°, 245°, 285°), 4 lampadaires (deux éclairent), 3 mâts à drapeaux bleu / or / rouge entre les Missions
        et le monument.
      - Allées (`Hub.Paths.QuarterPaths`) : `Walk_Missions` (X 128 à 136, dessus 12.65, de la porte à la diagonale),
        `Walk_Leaderboards` (X 194 à 202) et `Walk_Events` (X 168 à 176) jusqu'à l'esplanade (dessus 12.75).
      - Testé à pied avec l'avatar max : spawn → escalier sud-est → terrasse → Bureau des missions (comptoir), tour de
        l'horloge, marches et tapis du monument, entrée et piste des Événements, pont de la Forêt, promenade sud. Les
        3 panneaux de classement se remplissent (tag `LeaderboardPanel`). Relevé des superpositions : 0 cas visible.
    - **Étape 8 faite (version de place 155)** — testée via le MCP, à valider. Jardins + Bestiaire sur la terrasse
      sud-ouest, en miroir du quartier administratif, autour de `Hub.GardenQuarter` (attribut `Center` =
      (−180, 12.2, 207), ~330 pièces), posé sur `Path_SW_Ice` (la diagonale vers le pont de la Glace la traverse) :
      - `Hall_Bestiary` sorti de la réserve vers `Map.Shops`, monté de 4 : centre (−172, 243), façade au nord (marche
        en Z ~236), pupitre « Ouvrir le bestiaire » (`LobbyAction` = Bestiary) et comptoir intacts. `HubChantier.Shops`
        est maintenant vide.
      - `WorldGarden` : disque pavé R 22 (dessus 12.8, bordure verte à 12.62), **cadran solaire** au centre, **6 parterres
        aux couleurs des mondes** à R 13.5 (Forêt champignon, Désert cactus, Volcan basalte et braise, Glace cristaux,
        Îles célestes nuages, Dimension éclat lumineux ; pancarte au nom du monde). `Decor` : 3 bancs, 4 lampadaires.
      - `Greenhouse` : **serre** en verre et métal blanc (X −147 à −117, Z 160 à 176, porte au sud 7 × 9, toit à deux
        pans de 28°, enseigne « 🌿 SERRE ») ; intérieur : table de semis, tables latérales à champignons lumineux, arbre
        tropical au centre, lumière.
      - `HedgeMaze` : **labyrinthe de haies** 6 × 3 cases de 7 (X −219.5 à −176.5, Z 157 à 179, couloirs de 6, haies de
        6.5 de haut, sol en gravier à 12.3), labyrinthe parfait généré une fois (graine 1207, figé dans la place), arche
        fleurie « 🌳 Labyrinthe » au sud ; au fond (case nord-ouest), **coin caché** : banc, lanterne, roses, plaque
        « Bravo, tu as trouvé le coin caché ! ». Décor seulement (aucune récompense, aucun système).
      - Allées : `Walk_Greenhouse` (X −136 à −128, dessus 12.65, de la porte à la diagonale), `Walk_Maze` (X −199 à
        −191) et `Walk_Bestiary` (X −176 à −168) jusqu'au jardin (dessus 12.75).
      - Testé à pied avec l'avatar max : spawn → escalier sud-ouest → serre (tour des tables et de l'arbre), tour du
        cadran solaire, labyrinthe jusqu'au coin caché et retour, portique et pupitre du Bestiaire (invite à portée),
        pont de la Glace, promenade sud. Relevé des superpositions : 0 face visible.
    - **Relevé complet du hub (version de place 157, 21/12/2026)** — après les 8 étapes :
      - Pièces : Map 11 550 (Hub 3 960, Shops 1 635, Worlds 4 928, BattleArena 458, BossArena 418, Portals 138),
        164 lumières, 7 émetteurs, 14 feux. `StreamingEnabled` déjà actif. Réserve `HubChantier` : 2 147 pièces
        (`Shops` vide ; restent 13 maisons, anciens décors et chemins).
      - Faces superposées (Hub, Shops, Portals, BossArena, BattleArena ; dessus, dessous et côtés des pièces alignées,
        visibles seulement) : 20 + 58 cas corrigés (mousse des bords des 3 îles, dessous rocheux, bases et zones
        d'apparition des voies, panneaux de l'enclos et du potager, façade et imposte de la serre, chaussée de l'îlot).
        Relevé final : 0 cas.
      - Hauteur libre : rien sous 6.8 sur un sol ; maisons du village 7.45 sous le plafond (le linteau de porte empêche
        de monter le plafond), porte de la Cosmétique 7.0. Auvents des étals de la place du puits +0.6 (7.0 → 7.6).
      - Accès à pied (Play, avatar max, PathfindingService puis ligne droite par les portes) : les 8 comptoirs, les
        6 aires de portail, le pied du monument des Classements, le pupitre du Bestiaire et les départs des 6 ponts
        vers les mondes. `PathfindingService` ne trouve pas seul l'intérieur de l'Atelier, des Missions et du Bestiaire
        (marches et portes justes) : à savoir pour de futurs PNJ qui marchent.
    - **Relief de l'île du hub (version de place 162, 21/12/2026 ; état avant = version 157, colline seule = 160)** —
      testé via le MCP, à valider. Choix du porteur du projet parmi 4 propositions : A (couronne de falaises) + D (colline
      du sud) + suggestions (points d'accroche, île réduite, îlots flottants). ~580 pièces, 2 lumières.
      - `Hub.SouthHill` (156 pièces) : colline voxel sur la terrasse entre les bandes X ±92, Z 162 à 290 ; deux moitiés
        (`EastHalf`, `WestHalf`) de 3 paliers de 3 studs (dessus 15.2 / 18.2 / 21.2, retraits de 4 côté gorge), roche
        `7d7468` + herbe. **Gorge** au centre : `Path_South_Promenade` (X ±8) reste à plat, hill à partir de |X| 9.
        Montée en lacets par moitié : 3 volées de 5 marches (0.6 × 1.5, 8 de large, murets) en X ±40..48 (Z 162.5–170),
        ±20..28 (Z 176.5–184), ±36..44 (Z 190.5–198) ; replats de 6.5 devant chaque volée. `Bridge` : pont entre les
        sommets (X ±18, Z 226–234, dessus 21.25, dessous 20.65 : 8.05 de hauteur libre sur la promenade), garde-corps ;
        murets le long de la gorge aux sommets. `Belvedere` (sommet est, (38, 230)) : kiosque en marbre à toit bleu à
        gradins (7.55 sous le toit), lanterne, orbe, 2 longues-vues, 2 bancs, plaque. `AnchorStone` (sommet ouest,
        (−36, 230)) : pilier et anneau lumineux, tag `GrappleAnchor` (`AnchorId` = SouthHill). `Decor` : massifs,
        rochers au pied, lanternes et panneaux « ↑ BELVÉDÈRE » / « ↑ PIERRE D'ACCROCHE » au pied des montées.
      - **Île réduite** : les bandes du `Top` qui dépassaient |X| 306 sont rognées à X ±298–306 (contour irrégulier) ;
        restent deux **promontoires** de 36 de large (bandes Z −18 à 18, jusqu'à X ±352, épaulement à ±316) pour les
        départs des ponts de l'arène / belvédère (est) et des Îles célestes (ouest). `Edge` (mousse, lianes) suit le
        nouveau bord, `Underside.Rock1` rogné à 4 en retrait ; `Island.Promontories` : mousse des flancs et dessous des
        promontoires. Bords : X ±300 à Z −40 / 40 (avant ±336–352). `LobbyConfig.HUB_AREA` inchangée (plus grande).
      - `Hub.EdgeCliffs` (248 pièces) : couronne de colonnes voxel 8 × 8 (roche + herbe, attribut `CliffHeight` 3 / 6 / 9)
        sur les deux cellules du bord, seulement là où le sol est libre (aucune pièce à moins de 3), hors chemins et à plus
        de 42 studs des 7 départs de ponts ; hauteur en bruit lisse le long du bord, un palier de moins vers l'intérieur.
      - `Hub.GrappleAnchors` : 6 points d'accroche (pilier + anneau néon tourné vers le centre) sur des falaises de 9,
        tag `GrappleAnchor` + `AnchorId` (`Cliff1`…`6`). **Décor seulement** : aucun code ne lit ce tag.
      - `Hub.FloatingIslets` : 8 îlots (herbe, terre, 3 paliers de roche, pointe ; arbre en fleurs ou cristaux néon) dans
        le vide autour de l'île, hors des axes des ponts ; tag `DecorSpin` (`SpinSpeed` 0, `BobHeight` 1.5) : ils flottent
        côté client dans la distance d'animation (160 studs, 80 en effets réduits).
      - Relevé des superpositions : 6 cas (falaises contre le bout des bandes à X 300) corrigés, 0 cas. Testé à pied avec
        l'avatar max : spawn → grand escalier → gorge → ceinture sud ; montées est et ouest jusqu'aux sommets, kiosque,
        pont des sommets, pierre d'accroche, descentes ; avenues est et ouest jusqu'aux deux promontoires et ponts.
    - **Vraies collines en terrain lisse (version de place 164, 21/12/2026 ; état avant = 162)** — testé via le MCP, à
      valider. Demande du porteur du projet : « des VRAIES collines », « plus grand avec des différences de terrain pour
      le sol », végétation herbe + buissons. **Remplace** les paliers en Parts de la colline du sud et `Hub.EdgeCliffs`
      (supprimés, 318 pièces) par du **Smooth Terrain** (premier terrain de la place) :
      - Relevé en cellules de 4 × 4 sur toute l'île : sol (`Island.Top`), cellules occupées par une pièce (jusqu'à 40 au
        dessus du sol), distance aux objets et au vide. Hauteur ajoutée = max de : **vallons** (≥ 1.2 partout où c'est
        libre) et **grandes collines** (bruit, jusqu'à ~25) qui s'effacent à moins de 28 studs de toute pièce (rien à
        moins de 4 studs : chemins, bâtiments, ponts restent dégagés) ; **montagnes du bord** (18 à 34 près du vide) ;
        **colline du sud** (profil propre, sommet plat à +15 = 27.2, gorge de la promenade X ±8 laissée libre).
      - Herbe en surface (herbe animée `Terrain.Decoration`), roche dans les pentes > 0.9 et au-dessus de +26.
        Couleurs : Grass `6fae4b`, Rock `857c70`, Ground `8a6a45`. **Le terrain s'affiche ~2 studs au-dessus de
        l'occupation écrite** (`WriteVoxels`, résolution 4) : écrire hauteur − 2.
      - `Bridge`, `Belvedere`, `AnchorStone` remontés de 6 (sommets à 27.2, 6.8 à 9 sous le pont depuis le terrain voisin,
        14 au-dessus de la promenade) ; `Decor` de la colline et les 6 `GrappleAnchors` reposés sur le terrain (points
        d'accroche sur la plus haute bosse à 16 studs près, Y 30 à 44).
      - `Hub.HillVegetation` (2 349 pièces, sans collision sauf les troncs) : 105 arbres (feuillages roses, verts,
        turquoise ; sapins sur les hauteurs), 461 buissons, 294 touffes de fleurs, 109 rochers sur la roche.
      - Vérifié : aucun chemin de `Hub.Paths` ni repère (`ShopCounter`, `PortalPad`, `PortalMembrane`, `WorldEntry`,
        `LeaderboardPanel`, `BossSpawnPoint`, `LaneSlot`) recouvert (451 points). À pied avec l'avatar max : gorge →
        ceinture sud ; montée est par la pente → belvédère → pont → pierre ; descente ouest ; avenues jusqu'aux deux
        promontoires et ponts. Console sans erreur.
    - **Collines et végétation × 1,5 (version de place 165, 21/12/2026 ; état avant = 164)** — testé via le MCP, à
      valider. Demande du porteur du projet : « toutes les collines / déco (arbres) en × 1,5 ». Hauteur ajoutée du
      terrain × 1,5 partout (relief max 50 ; montagnes du bord jusqu'à ~60 de Y ; colline du sud : sommet à 34.7) ;
      zones dégagées autour des objets inchangées (pentes plus raides près d'eux). `Bridge`, `Belvedere`, `AnchorStone`
      remontés de 7.5 (dessus du pont 34.75, 22 au-dessus de la promenade) ; `Decor` et `GrappleAnchors` reposés
      (Y 41 à 61). `HillVegetation` agrandie × 1,5 autour du pied de chaque objet puis reposée ; 16 objets retirés car
      ils touchaient un bâtiment, un chemin ou un pont (reste 103 arbres, 2 sapins, 447 buissons, 292 fleurs,
      109 rochers ; 2 313 pièces). Le décor posé sur les sommets (`SouthHill.Decor`) n'est pas agrandi.
      **Attention** : un Play lancé avant `save_place` a repris l'état enregistré (Team Create) : enregistrer avant de
      tester une grosse modification du terrain. Mêmes trajets à pied que pour la version 164 : tous OK, console propre.
    - **Contrôle des gabarits et corrections (version de place 167, 21/12/2026 ; état avant = 165)** — testé via le MCP, à
      valider. Nouveau tableau « Gabarits des objets » dans le skill `map-building` (tailles mesurées dans la map), puis
      relevé sur le hub, les boutiques, les portails et les arènes (hauteur libre tous les 1.5 stud, portes à montants,
      escaliers, comptoirs, bancs). Corrigé à la demande du porteur du projet :
      - **Comptoirs** des Missions, des Événements et du Bestiaire relevés (dessus à 1.5 / 1.0 / 1.6 du sol → ~3.1, comme
        les boutiques) ; plateau et objets posés dessus remontés avec eux.
      - **Porte du Bestiaire** : 5.6 × 7.0 → **6 × 7.5** (montants écartés et allongés, linteau 21.7 à 22.5, bouts des
        murs de façade raccourcis de 0.25 et cachés dans les montants) ; haut du portique (chapiteaux, plafond,
        entablement, frise, frontons, patte dorée) **+0.75**, fûts allongés : 6.8 → 7.55 sous l'entablement au seuil.
      - **Marches d'entrée** du Magasin de grappins, de l'Atelier et de la Cosmétique : 8.6 → 9.02 → 9.44 → 9.85
        (contremarches de 0.42 au lieu de 0.6 + 0.7).
      Relevé des superpositions des 50 pièces modifiées : aucune face visible en conflit. Testé à pied (avatar max, HipHeight
      2.77) : entrée et sortie du Bestiaire, comptoirs des Missions, des Événements et du Bestiaire, marches des trois
      boutiques dans les deux sens ; console sans erreur.
      **Restent** (non corrigés) : portes des 9 maisons du village à 5 × 7.45 (façades à refaire, gardé pour une refonte
      du village) ; porte des Missions et arche du labyrinthe à 5.9 / 5.8 de large ; torches du corps de garde de l'arène
      à 6.4 au bord du chemin ; giron de 1.4 des escaliers des voies ; largeur des portes sans montants nommés, fenêtres
      et intérieur des îles des mondes non contrôlés.
    - **Le porteur du projet autorise à réduire la taille de l'île si besoin (20/12/2026)** : à proposer quand un quartier
      reste vide ; les départs des ponts vers les mondes devront alors suivre le nouveau bord.
    - **Entrées des modes du champ de bataille (21/12/2026, demandées par le porteur avec les modes Campagne et Infini ;
      construites via le MCP, à valider)** : `Hub.BattleEntrances` (73 pièces, 2 lumières, aucun `Fire` ni émetteur).
      - Emplacement : dans le vallon de `Path_North_Battle` (X ±8, sol 8.2 entre deux collines de Smooth Terrain), à
        Z −100, à mi-chemin entre la place et le pont du champ de bataille. **Deux alcôves creusées dans le terrain**
        (`FillBlock` Air, X ±8.05 à ±25, Y 8.2 à 44, Z −110 à −90 ; l'herbe en Parts dessous reste le sol). Pour les
        reboucher : remplir ces deux boîtes en `Grass`.
      - `Entrance_Campaign` (ouest, centre (−14.55, −100), façade vers +X) et `Entrance_Infinite` (est, centre
        (14.55, −100), façade vers −X) : estrade 13 × 0.45 × 11 (dessus 8.65, marche de 0.25 devant et derrière),
        piliers 1.8 × 11 sur socles, linteau 12.2 × 1.4 (dessous 21.45 : **passage 7.6 × 12.8**), enseigne 11 × 3 lisible
        des deux côtés (police Arcade, « CAMPAGNE » / « MODE INFINI ») + sous-titre sur le linteau, torche Neon sur chaque
        pilier (une sur deux éclaire). Décor : Campagne = bannières rouges, boucliers, épées croisées sur l'enseigne ;
        Infini = anneau de 12 cubes Neon (tag `DecorSpin`, `SpinSpeed` 0.25) au-dessus de l'enseigne, cristaux.
      - **Zone d'accès** : dalle Neon translucide `AccessPad` 6.4 × 6 sous le portique (dessus 8.8, sans collision),
        PrimaryPart du modèle, tag **`BattleModeEntrance`** + attribut `Mode` = `Campaign` / `Infinite` (lue par
        `BattleService`, invite « Rejoindre »).
      - **Version de place 188** (état avant : 187). Relevé des superpositions (entrées + allée + herbe) : 0 cas. Hauteur
        libre sous les linteaux : 12.8. Terrain restant dans les alcôves : 0 voxel. Testé en Play via le MCP : invites
        « Rejoindre : Campagne / Mode infini » (portée 14), traversée à pied d'un portique à l'autre (estrades et marches),
        « Quitter » ramène au portique d'origine. Pas de copie `.rbxm` (ajout seul, rien de déplacé ni supprimé).
        Premier essai à l'arrivée du pont (Z −138) abandonné : le vallon n'y fait que X ±16 de large, les portiques
        étaient enfouis dans les collines.
      - **Retirées le 22/12/2026 (version de place 210), à la demande du porteur** : modes accessibles par le bouton
        « ⚔ Combat » de l'interface. `Hub.BattleEntrances` supprimé (copie :
        `assets/map-backups/BattleEntrances_removed.rbxm`, tags dans `_BackupTags`), tag `BattleModeEntrance` disparu du
        code. Alcôves laissées telles quelles : l'herbe en dessous fait le bord de l'allée, aucun trou visible.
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
      l'île sont découpés autour du vide), plafond à 41. Le premier accès était un escalier en zigzag sous le hall.
      **Échelle à la place de l'escalier (version de place 135, demande du porteur du projet : l'escalier prenait la moitié
      de la salle)** : trappe de 6 × 5.8 dans le sol du hall (x 560.1–566.1, z −27.4 à −21.6, ouverte au sud), petit puits (`ShaftWall*`) jusqu'au plafond de la salle ; le reste de l'ancien puits
      est rebouché (blocs `Dirt` dans `Mound`) et le plafond refermé. `SecretLadder` : `TrussPart` 2 × 36 × 2 (grimpé
      nativement sur PC, mobile et manette), de 17 à 53, **collée au mur nord** de la trappe (version 136 ; en haut on se tient
      sur l'échelle, à fleur du sol, et on se retourne vers le hall), mur de pierre derrière elle dans la salle (`LadderWall` :
      elle ne se grimpe plus par l'autre face), lianes et feuilles sans collision, lanternes dans le puits et au pied. Descente : on saute dans la
      trappe (pas de dégâts de chute). Testé à pied avec l'avatar max : chute dans la trappe, tour de la salle, découverte
      (+500 pièces), montée en 3.5 s.
      **Entrée cachée derrière un tableau (version 137, demande du porteur du projet)** : `TrunkHall.SecretPainting` =
      faux mur en bois du tronc dans l'angle nord-ouest du hall (`FalseWall` : x 554.3–569.6, z −27.4 à −20.6, jusqu'à 66,
      veines d'écorce, mousse) qui enferme la trappe et l'échelle ; ouverture de 8 × 9 fermée par un **tableau en pixel art
      traversable** (`Painting` : 16 × 18 pixels de 0.5, création originale « l'Arbre-mère sous la lune », cadre en bois,
      tout en `CanCollide` / `CanQuery` faux, légère lueur). Les runes `HintRune` et le coin de racines de la version 136
      sont retirés. **Hall mystique** (`TrunkHall.MysticDecor`) : cercle runique lumineux au centre (575, −3.5), **cœur de
      l'arbre** flottant à 68 (`TreeHeart` : boule Neon dans une coque ForceField, deux anneaux, tag `DecorSpin`, lumière 45)
      et rayon de lumière translucide jusqu'au cercle, veines de sève Neon qui montent les murs (`SapVeins`), 26 spores
      lumineuses, lianes à feuilles lumineuses, grappes de champignons bioluminescents. Tout le décor est sans collision.
      Testé à pied avec l'avatar max : hall, cercle, traversée du tableau, chute, découverte, remontée, sortie par le tableau.
      Toute la salle est libre : parement (dalles, murs en rangées, plafond à poutres), autel
      (cristal, lumière 55), rune `SecretSpawnPoint` 12 × 12, 4 piliers moussus, 7 grappes de cristaux, 2 rochers, mare,
      racines, champignons. Volume secret 58 × 13 × 37 (z −15 à 22, tout sauf le pied de l'échelle). Deux racines de
      l'arbre remontées de 2.5 (elles entraient dans le haut de l'ancien puits). Attributs de `SecretRoom` : `Size`, `FloorY`.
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
      butte) ne compte plus comme le bord dans la mesure du rayon, et jusqu'à 2 studs sans sol d'affilée sont tolérés
      (un rayon pile sur la jointure de deux bandes du `Top` passait au travers : rayons mesurés avant 12 / 19 / 64 / 64,
      maintenant Clairière 115, Ruines 92, Bois sombre 99, Arbre-mère 147). **Les Falotin occupent donc toute la
      Clairière** (avant : un disque de 12 autour du centre). Testé : profil neuf, entrée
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
  une `HumanoidDescription` avec ces échelles (`Humanoid:ApplyDescription`, côté serveur) **et les parties du corps par
  défaut** (`Head`, `Torso`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg` = 0 : avec celles de l'avatar de test, on obtient
  5.6 de haut et un HipHeight de 0.96 malgré les échelles) ; vérifier HipHeight 2.77 avant de tester. Pour enchaîner des
  trajets, faire réapparaître le personnage (`Player:LoadCharacter()`, puis réappliquer la description) plutôt que de le
  téléporter : `SecurityService` le renvoie à sa position précédente.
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
  - **Base individuelle 4 (21/12/2026, version de place 191 ; avant : 189)** : générée par `tools/studio/build_base.luau`
    (`build(4)`) dans `Workspace.Map.Bases.Base4`, parcelle X −60…0, Z −540…−225 : 335 pièces, 9 lumières, 7 modèles
    `Tier2`…`Tier8`. Retirés de `BattleArena` : `Lane2`, `Lane3`, `Lane4`, `Walls.Separator_2`, `Walls.Separator_3` ;
    `Balcony.Grass`, `Balcony.Rock` et `EnemyCliff` coupés en `_W` (… X −60) et `_E` (X 0 …). Aucune copie `.rbxm` :
    l'état d'avant est la version de place 189. `BattleIsland` (sous le sol, dessus Y 0.2) gardé.
    Contrôles : `audit(4)` 0 face superposée ; `clearance(4)` (sols recouverts ignorés) : hauteur libre < 7.5 seulement
    sous l'établi, le toit de l'atelier (coin du mécanicien), les braseros, le linteau de cristal (Tier6) et la couronne
    (Tier8), hors des passages. Test à pied (avatar max, HipHeight 2.77) : promenade → escalier → estrade → mécanicien →
    cœur → marches avant → socles 1 et 7 → route → fond de la grotte, puis retour par l'escalier : tout OK. Rendu
    visuel non vérifié (capture d'écran impossible) : **à valider par le porteur**.
  - **Bases 1 à 8 (21/12/2026, version de place 195 ; avant : 193)** : les 7 autres bases générées à l'identique
    (`build(N)`, 335 pièces chacune, 0 face superposée), plus `Bases.Underside` (`buildUnderside()`, roches en gradins sous
    les bandes X −240…−160, X 162…240 et Z −540…−517 qui dépassent de `BattleIsland`). Retirés de la place (copie
    `assets/map-backups/BattleArena_v193_old_lanes.rbxm`) : `BattleArena.Lane1/5/6`, `Walls`, `Balcony`, `EnemyCliff_W/E`,
    `Surroundings.HillW_1…3` et `HillE_1…3`. Total `Workspace.Map.Bases` : 2 690 pièces. Hauteur libre : comme la base 4.
    Test à pied (avatar max) : pont → promenade → base 1 entière → promenade jusqu'à la base 8 → escalier, socles,
    grotte de la base 8 : tout passe (en ligne droite, le cœur au centre de l'estrade barre le chemin : le contourner).
  - **Collines autour des bases (22/12/2026, version de place 199 ; avant : 195)** : premier essai en paliers de Parts
    (`Bases.Hills`, version 197) refusé par le porteur (« les mêmes collines que le hub ») et retiré. Remplacé par du
    Smooth Terrain (`tools/studio/build_base_hills.luau`, `build()`) : X ±240 à ±320 (Z −580 à −214) et derrière les
    falaises des grottes (Z −540 à −580, X ±320) ; plat contre le muret des parcelles, collines jusqu'à ~+27 au bord du
    vide, fond en cône renversé (−40 à −12) ; 53 063 voxels ; surface relevée : 303 Grass, 32 Ground, 25 Rock sur 360
    points. Végétation `Bases.HillVegetation` clonée de `Hub.HillVegetation` (graine 4242) : 34 arbres, 3 sapins,
    95 buissons, 75 fleurs, 24 rochers (584 pièces), rien à moins de 8 studs des parcelles. Recette : skill `terrain-hills`.
  - **Parcours hub → Forêt (22/12/2026)** : `Worlds/EnchantedForest/Bridge` remplacé par `Parkour` (copie
    `assets/map-backups/EnchantedForest_HubBridge.rbxm`, 149 pièces, relue avec Lune). Même axe : `HubEnd` (275, 12.18, 237.5)
    → `IslandEnd` (570.4, 12.2, 289.6), 300 studs. `Gate` et `Belvedere` gardés. 20 appuis `StepNN_<type>` (rochers 7 × 7 à
    14 × 14, souches, troncs de 4 de large, 4 champignons rebondissants 9 × 9), 5 volumes `Checkpoint0…4` (départ, d 74,
    belvédère d 143, d 201, arrivée), 3 drapeaux, un panneau. 194 pièces, 8 lumières. Sauts de 3 à 6 studs à plat (portée
    en marchant ≥ 8.2), hauteur max +18. `audit` : tous les sauts faisables en marchant ; 3 faces confondues, anciennes, sur
    le portique (`Gate`). Sens unique : on ne remonte pas de l'île vers le hub, prendre le portail de retour.
    Version de place 220. Testé en Play via le MCP (avatar max, en marchant, 1 joueur), à valider : parcours entier en ~31 s
    sans chute ; chutes → retour aux checkpoints 0, 1 et 3 ; arrivée sans parcours = rien ; portail refusé puis ouvert ;
    prime de 150 versée une seule fois. Non testé : sprint, mobile, plusieurs joueurs, sauvegarde réelle.
  - **Îlot est retiré (22/12/2026, version de place 222 ; avant : 221)**, à la demande du porteur : `Map.BossArena` supprimé
    en entier (`BossIsland`, `Mesa`, `Causeway`, `Belvedere` ; 418 pièces, copie relue avec Lune :
    `assets/map-backups/BossArena_islet_v221.rbxm`). Remplacé par `Hub.IsletBridges.Bridge_Dimension` (84 pièces, 2 lumières),
    qui relie `Bridge_Boss` au pont de la Dimension : `Ramp` (X 420 → 509, dessus 8.6 → 12.3, 2,4°), `Landing` (palier
    rond R 13 en (518, 0), dessus 12.38, au croisement des deux axes), `DimensionSpan` (50 studs, style et axe du pont
    existant, dessus 12.32) et consoles sous les piliers du portique `Gate`, qui reposaient sur la `Mesa`. Panneau de
    l'avenue est : « Pont de la Dimension ». `Bridge_Boss` garde son nom ; `HUB_AREA` inchangée. Superpositions : 0 cas.
    Testé à pied en Play (avatar max, 1 joueur), à valider : X 395 → (640, −70) et retour. Il reste `Hub.BossQuarter`.
  - **Forêt : collines et décor des 4 îles (22/12/2026, version de place 224 ; avant : 223)** : générés par
    `tools/studio/build_forest_decor.luau` (`buildHills()`, `buildDecor()`, graines fixes, `replace = true` pour refaire).
    **Collines** en Smooth Terrain (116 498 voxels, 54 studs de large) à l'extérieur du contour de chaque île : l'aire des
    monstres ne change pas ; rien devant les 4 ponts, le parcours, l'EntryPad et le portail de retour ; 12 studs de vide au
    moins entre deux îles. Végétation `Worlds/EnchantedForest/HillVegetation` (80 arbres, 16 sapins, 200 buissons,
    130 fleurs, 50 rochers ; 1 253 pièces), clonée du hub et recolorée (verts, mousse, bleu nuit / violet au Bois sombre,
    turquoise / violet à l'Arbre-mère).
    **Décor** `Island/Isle_<Id>/Decor` (morceau 3) : chemins de dalles entre les ponts ; Clairière 633 pièces (mare aux
    lucioles, champignons, bosquets, fleurs, 7 émetteurs) ; Ruines 505 (place runique, colonnes, 2 arches de 13 × 13, murs) ;
    Bois sombre 475 (52 arbres et sapins au plus, souche creuse, lanternes, brume, 6 émetteurs) ; Arbre-mère 483 (bosquets
    autour de la butte). 23 lumières. Feuillages, buissons et fleurs sans collision ni requête (le grappin passe).
    Monde entier : 5 802 pièces. Contrôles : terrain au-dessus de l'herbe des îles sur 13 points de bord sur ~3 200, 0 sur
    les ponts, 0 dalle gênée sur 208. Relevé complet des superpositions entre pièces non fait. Testé à pied en Play (avatar
    max, 1 joueur), à valider : EntryPad → Clairière → Ruines → Arbre-mère → Bois sombre → Clairière → sommet d'une colline
    (y 35), ~59 images/s dans Studio. Piège : dans Studio, retirer l'outil mappé temporairement avant `save_place`.
  - **Textes « bientôt » remplacés (22/12/2026, version de place 233 ; avant : 232)** : les missions et les événements
    existent maintenant. `Hall_Missions` : plaque du porche (`SoonPlaque`, nom gardé) « OUVERT », Capitaine Ronce
    « Missions du jour » ; `Hall_Events` : panneau « Événement de la semaine à découvrir ici ! », Mélodie « Événement de la
    semaine » ; bulles des deux PNJ (`Greeting`) mises à jour. « Combats de boss : bientôt ! » reste (système absent).
    Vu en Edit seulement, à valider.
  - **Forêt : herbe animée sur les 4 îles (22/12/2026, version de place 243 ; avant : 241)**, demande du porteur :
    `tools/studio/build_forest_grass.luau` (`build()`). Couche de Smooth Terrain cachée dans la dalle `Top` (surface 0,08 stud
    sous l'herbe des pièces à la Clairière et au Bois sombre, 0,2 aux Ruines et à l'Arbre-mère) : seuls les brins dépassent, le
    sol marchable ne change pas. ~11 150 cellules de 4 × 4, aucune pièce ajoutée. Sans brins : chemins, place runique, mare,
    souche creuse, butte et salle de l'Arbre-mère, EntryPad, portail de retour, 7 studs au bord des îles.
    **À relancer après `buildHills()`**, qui réécrit le terrain. Les brins mettent quelques secondes à s'afficher après un
    déplacement de caméra. Vu en Play (1 joueur), à valider : marche à la Clairière sans variation de hauteur, 54 monstres
    apparus (maximum des 4 îles), ~57 images/s dans Studio, aucune erreur liée. Non testé : mobile, capture au grappin.
    **Herbe raccourcie (22/12/2026)**, demande du porteur : elle cachait les petits monstres. `Terrain.GrassLength` (0,7 dans la
    place) est global : il passe à 0,1 dans la Forêt seulement, en local, par `SkyConfig.WORLDS.EnchantedForest.grassLength` et
    `SkyController`. La place n'est pas modifiée ; hub et bases gardent 0,7.
  - **Désert, étape 1 : sol et falaises (22/12/2026, version de place 268 ; avant : 232)**, plan dans `docs/desert-plan.md` :
    généré par `tools/studio/build_desert.luau` (`shortenBridge()`, `buildGround()`, graine fixe). L'île unique de 750 × 750 est
    remplacée (copie relue avec Lune : `assets/map-backups/AncientDesert_v232_single_island.rbxm`, île + pont, 532 pièces).
    **Rapproché du hub** (demande du porteur) : pont du hub 700 → 220 studs (belvédère à d 110), `IslandEnd` (200.2, 12.18, 531.7) ;
    `EntryPad` et `ReturnPortalSpot` ont suivi, `LandmarkBlock` supprimé, `Center` = Temple.
    **Île principale à 3 niveaux** : `Isle_Oasis` (centre monde (257, 687), Y 12.2, R 130), `Isle_Windmills` ((490, 788), Y 24.2,
    R 95, avec la terrasse), `Isle_Temple` ((285, 1028), Y 36.2, R 125) ; **`Isle_Canyon`** à part ((−56, 822), Y 4.2, R 100) ;
    îlots sans monstres `Islet_Derrick` (Y 12.2) et `Islet_Lookout` (Y 36.2). Attribut `Radius` = R − 6 (`WorldAreas` ajoute la
    marge). 3 escaliers de 20 marches (0,6 × 1,5), 4 ponts de corde de 9 de large (`Bridges`). Grille de cases de 15 : sable en
    `Top`, colonnes de grès `Cliffs` (rebords, gradins `Mesa` jusqu'à 25 de haut), `Underside`. Monde : 2 140 pièces.
    Contrôles : 0 face visible confondue (ponts de corde non relevés) ; ~87 studs entre le Canyon et le pont du Volcan
    (mesuré de centre à centre). Testé à pied en Play (avatar max, 1 joueur), à valider : pont du hub, les 4 lieux, les
    2 îlots, escaliers et ponts dans les deux sens. Non testé : mobile, sprint. Pas encore de monstres ni de décor ; tomber
    renvoie au hub tant que `ZoneConfig.world` n'existe pas pour le Désert.
  - **Désert, étape 2 : décor de l'Oasis du grappin (22/12/2026, version de place 270 ; avant : 268)** :
    `tools/studio/build_desert_decor.luau` (`buildOasis()`, graine fixe) -> `Isle_Oasis/Decor`, 1 476 pièces, 8 lumières,
    4 émetteurs. **À relancer après `buildGround()`**, qui remplace toute l'île. Coordonnées locales (x à droite, z depuis le pont).
    `GrappleCrane` (socle (−28, 278), coude à 78 de haut, câble Neon, `GiantClaw` qui tourne : tag `DecorSpin`), `Pond`
    (−78, 128) sans collision (on y marche) et 9 palmiers, `ArenaMosaic` (0, 165), 2 pylônes à câble lumineux en z 47, `ReturnArch`
    autour de `ReturnPortalSpot`, `ExplorerCamp`, `PumpTower` (100, 222), 2 tuyaux `CliffPipe` face au pont, cristaux, ruines,
    7 dunes en couches de 0,5, chemins, 5 panneaux, lanternes, cactus. `EntryPad` et `ReturnPortalSpot` recolorés en grès.
    Règles apprises : pas de matériau `Metal` (il reflète le ciel, l'or vire au vert) ; décor plat sans collision, sinon il
    bloque les monstres. Contrôles : 0 face confondue (blocs parallèles ; cylindres non relevés) ; place libre dans l'aire des
    monstres 73 % (rayon 2,5), 63 % (rayon 4), 36 % (rayon 9). Testé à pied en Play (avatar max, 1 joueur), à valider : arrivée,
    camp, eau, mosaïque, 2 dunes, grue, 2 escaliers, îlot, arche ; ~56 images/s dans Studio. Non testé : mobile, effets réduits.
    Monde : 3 616 pièces (il en reste ~3 400 pour les Éoliennes, le Canyon, le Temple et le parcours).
  - **Désert, étape 3a : décor du Champ des éoliennes (22/12/2026, version de place 273 ; avant : 270)** :
    `buildWindmills()` dans `tools/studio/build_desert_decor.luau` -> `Isle_Windmills/Decor`, 787 pièces, 6 lumières,
    3 émetteurs. 3 `Windmill` : grande (−230, 390), moyeu à 78 de haut, pales de 36 ; petites (−258, 294) et (−96, 390).
    Modèle `Rotor` : tag `DecorSpin`, tourne autour de l'axe Y de son pivot, couché vers l'avant ; pales au moins 22 au-dessus
    du sol, sans collision. Attribut `SpinDistance` (nouveau, lu par `HubDecorController`) : animé de plus loin que le reste
    (620 et 480), sauf en effets réduits. Câbles Neon : éoliennes -> `Capacitor` (−214, 300) et coude de la grue de l'Oasis.
    `KeeperHouse` (−262, 345) ouverte, `GiantSkeleton` (−152, 392), dunes, cristaux, cactus, chemins, 3 panneaux, 4 lanternes.
    Contrôles : 0 face confondue (blocs parallèles) ; place libre 71 % (rayon 2,5), 61 % (rayon 4), 34 % (rayon 9), mesurée
    avant le déplacement de deux dunes. Testé en Play (avatar max, 1 joueur), à valider : escaliers 1 et 3 dans les deux sens,
    maison, 3 dunes, dessous du squelette ; rotation vérifiée, ~50 images/s dans Studio. Après ce test : dune et crâne déplacés,
    os foncés, distance des petites éoliennes portée à 480 (celle de l'ouest était immobile vue de l'entrée) : non rejoué.
    Non testé : mobile, effets réduits. Monde : 4 403 pièces (il en reste ~2 600 pour le Canyon, le Temple et le parcours).
  - **Désert, étape 3b : décor du Canyon des machines (22/12/2026, version de place 276 ; avant : 273)** :
    `buildCanyon()` dans `tools/studio/build_desert_decor.luau` -> `Isle_Canyon/Decor`, 633 pièces, 8 lumières, 7 émetteurs.
    `GorgeWalls` : muraille nord (z ~210) et sud (z ~153, passage couvert en x 303) qui font une gorge de x 260 à 345, arche
    d'entrée, 4 aiguilles. Salle de forage : `DrillRig` (396, 188), tour de 46 ; deux petites en (300, 108) et (322, 256).
    Vérin `Drill` = tag `DecorPiston` (existant), `PitGlow` s'éclaire à chaque coup. `GearHouse` (322, 196) : 2 engrenages
    `DecorSpin`. 2 cuves, 4 tuyaux (dont 2 au-dessus de la gorge), 2 toiles d'ombrage, voie et wagonnet, 3 bouches de vapeur.
    Contrôles : 0 face confondue (blocs parallèles) ; place libre 61 % (rayon 2,5), 49 % (rayon 4), 12 % (rayon 9 : un monstre
    de la taille du Wyrm y apparaîtra difficilement). Testé en Play (avatar max, 1 joueur), à valider : 24 trajets sans blocage,
    dont l'arrivée par le pont de l'Oasis et la sortie par celui du Derrick ; courses des foreuses et vitesses des engrenages
    exactes. Non testé : mobile, effets réduits, images/s (vue 3D de Studio noire pendant la mesure).
    Monde : 5 036 pièces (il en reste ~1 960 pour le Temple, le tombeau et le parcours).
  - **Désert, étape 3c : Temple des Obélisques et tombeau secret (22/12/2026, version de place 280 ; avant : 276)** :
    `buildTemple()` dans `tools/studio/build_desert_decor.luau` -> `Isle_Temple/Decor`, 969 pièces, 9 lumières, 2 émetteurs.
    Repère local de l'île (x, z ; hauteurs depuis le sol du lieu, 36.2). 2 obélisques de 66 en (17 / 73, 396) dans l'axe de
    l'escalier, 4 de 28, câbles lumineux entre eux et vers le sommet. Esplanade dégagée avec un soleil au sol (90, 450).
    `Temple` : pyramide creuse (90, 576), terrasse à 6, porche à 6 colonnes, pyramidion flottant (`DecorSpin`,
    `SpinDistance` 620), 2 gardiens de pierre avec une lance-grappin, sanctuaire et relique.
    **Tombeau** : derrière la fresque de DROITE du sanctuaire (`FalseWall`, sans collision, fente lumineuse au ras du sol),
    8 marches vers un sol à 1. Indice : pyramide marquée à droite sur le plan mural de la maison du gardien (éoliennes).
    Volume `SecretZone_FirstHunterTomb` (`WorldId` AncientDesert, `SecretId` FirstHunterTomb) posé **sans le tag
    `SecretZone`** à l'époque ; tag posé et récompense (1 250 pièces) branchée le 23/12/2026.
    Contrôles : 0 face confondue (blocs parallèles) ; place libre 61 % (rayon 2,5), 54 % (rayon 4), 29 % (rayon 9) ; aucun
    monstre ne peut apparaître dans le tombeau. Testé en Play (avatar max, 1 joueur), à valider : escalier, esplanade,
    temple, tombeau aller-retour, tour de la terrasse, aller-retour au Belvédère, côtés est et ouest. Bande derrière la
    terrasse (z > 612) trop étroite pour passer. Reliques et pyramidion : vitesses
    exactes. Rendu vu **hors Studio** (pièces exportées puis rendues avec Blender, fenêtre de Studio réduite) : formes et
    couleurs jugées, gardiens (coiffe, barbe) et soleil corrigés ; lumière, ombres et matières de Roblox pas encore vues.
    Non testé : mobile, effets réduits. Monde : 6 009 pièces (~990 libres pour le parcours).
  - **Désert, étape 4 : parcours hub → Désert (22/12/2026, version de place 282 ; avant : 280)** :
    `Worlds/AncientDesert/Bridge` remplacé par `Parkour` (copie `assets/map-backups/AncientDesert_HubBridge.rbxm`, 125 pièces,
    relue avec Lune). Même axe : `HubEnd` (125, 12.18, 325) → `IslandEnd` (200.2, 12.18, 531.7), 220 studs. `Gate` et
    `Belvedere` gardés. 14 dalles fissurées `CrumbleTile` (tag `ParkourCrumble`, `Delay` 0,9 s, `Respawn` 2,5 s), dont 4 à la
    suite à traverser en courant ; appuis sûrs bordés d'or avec deux petits obélisques (d 53 et d 165) ; 5 volumes
    `Checkpoint0…4`. 177 pièces, 4 lumières ; monde : 6 061. `audit` : tous les sauts (4,5 à 8 studs) faisables en
    marchant ; 3 faces confondues, anciennes, sur `Gate`.
    Testé en Play via le MCP (avatar max, en marchant, 1 joueur), à valider : parcours entier en deux passages, sans chute ;
    dalle qui tombe si on s'arrête puis revient ; chute → checkpoint 1 ; prime de 375 versée une fois ; portail refusé
    avant, ouvert après, aller et retour ; message si la zone n'est pas débloquée. Formes vues dans Blender seulement
    (Studio réduit). Non testé : sprint, mobile, effets réduits, plusieurs joueurs, sauvegarde réelle, chute aux checkpoints 2 et 3.
  - **Désert, étape 5 : ciel, lumière, brume, animations (22/12/2026, version de place 287 ; avant : 282)**, effets
    accentués à la demande du porteur :
    `SkyConfig.WORLDS.AncientDesert` = lumière dorée, brume (`haze`), étalonnage (`grade`), sable au vent (`sandWind`) ; tout est
    local au client et rendu au hub en repartant. Au-delà de `haze` ~1,5, le voile cache l'image du ciel.
    Dans la map (aucune pièce déplacée) : 14 `Palm/Crown` et 2 `ShadeSail` (tag `DecorSway`), 8 `GlowCableLine` (tag
    `EnergyLine`, enfants avec `Order`), cristaux `MaxBrightness` 4, `SandDrift` et poussière des dalles plus denses.
    **Corrigé** : le tombeau était vert (lumière cyan sur grès orange). Les 18 lumières cyan éclairent maintenant en blanc bleuté
    (`d8ecff`), les pièces restent cyan. Règle : jamais de lumière cyan pure sur du grès ou de l'or.
    `ServerStorage.OldScriptCopies` : deux vieilles copies de `SkyConfig` / `SkyController` trouvées en double dans la place (elles
    remplaçaient celles du dépôt), mises de côté, à supprimer avec l'accord du porteur.
    Testé en Play via le MCP (1 joueur), à valider : captures de l'Oasis, du Temple, du tombeau, du Canyon ; rafales ; vent coupé
    sous un toit et en effets réduits ; ~54 images/s dans Studio. Non testé : vrai mobile, plusieurs joueurs.
    Images du ciel générées (`assets/skies/AncientDesert/`) et publiées sur le compte du porteur (`image_ids.json`).
  - **Forêt enchantée refaite de zéro (22/12/2026, version de place 292)**, demande du porteur, d'après son image :
    `tools/studio/build_forest.luau` (`buildGround()`, `clearTerrain()`, `separate()`, `audit()`), `build_forest_decor.luau`, puis
    `build_forest_grass.luau`. Remplace les entrées « collines et décor des 4 îles » et « herbe animée » ci-dessus (l'ancienne
    `Island` et `HillVegetation` sont supprimées ; copie relue avec Lune : `assets/map-backups/EnchantedForest_v2_loop_islands.rbxm`).
    `Parkour`, `EntryPad` et `ReturnPortalSpot` sont gardés. Repère local (attribut `Island.Frame`) : z = distance depuis le bout du
    parcours, x = à droite en arrivant.
    **Lieux** : `Isle_Clearing` (0, 145) R 117 Y 12.2 ; `Isle_Ruins` (−195, 300) R 95 Y 24.2 ; `Isle_MotherTree` (15, 508) R 140
    Y 36.2 ; `Isle_DarkWood` (300, 300) R 100 Y 4.2, à part ; `Islet_Shrine` (−290, 492) R 34 Y 30.2, sans monstres. 3 escaliers de
    20 marches, 4 ponts-racines (64 à 83 studs). Arbre géant : salle, `SecretPainting` traversable, trappe, `SecretRoom` (sol Y 11,
    zone secrète et `SecretSpawnPoint`), échelle. `Backdrop` hors de `Island` : 4 îlots lointains, 7 disques de brume, 16 émetteurs.
    Monde : 7 301 pièces (budget indicatif 7 000), 58 lumières ; herbe ~8 500 cellules, enfoncée de 1,4 stud.
    **Contrôles** : 81 blocs de falaise et de tronc resserrés, plus aucune face confondue entre eux ; hauteur libre ≥ 7,5 sur les
    370 dalles, marches et tabliers, sauf 3 dalles en partie sous une lanterne ou une colonne posée au bord. Place libre pour un
    monstre de rayon 9 : 53 / 31 / 37 / 46 %.
    **Testé à pied en Play** (avatar max, 1 joueur), à valider : dalle d'arrivée → escaliers → Arbre-mère → tableau → trappe → secret
    (+500) → échelle → les 4 ponts, sans saut ; chute dans le vide -> `EntryPad` ; 53 monstres sur 54 après 25 s ; ciel du hub rendu
    au retour. ~38 images/s dans Studio (hub : 45 au même moment, fenêtre en arrière-plan). Non testé : parcours joué en entier, invite du
    portail de retour, capture au grappin, mobile, plusieurs joueurs.
    **Pièges** : une pièce `CanQuery = false` est invisible pour `GetPartBoundsInBox` (l'herbe poussait dans la mare) ;
    `Terrain.GrassLength` n'est pas modifiable par un script du jeu ; un `Neon` clair devient blanc avec le `Bloom`.
  - **Hub refait de zéro : « Port-Écaille » (22/12/2026, version de place 298)**, demande du porteur (« refais le hub de 0 surprend
    moi »), testé via le MCP (1 joueur), **à valider**. Une ville sur le dos d'une tortue géante qui nage dans une mer de nuages.
    Remplace tous les quartiers décrits plus haut (place, collines, îlots, arène des boss, `Surroundings`, `IsletBridges`).
    Copie de l'ancien, relue avec Lune : `assets/map-backups/Hub_v1_quarters.rbxm` (Hub, Portals, Shops, Surroundings + terrain
    `HubTerrain_corner_-90_-20_-52` ; tags dans `_BackupTags`).
    **Outils** : `tools/studio/build_hub.luau` (tortue, écailles, pontons, grappin, nuages, `audit()`), puis
    `build_hub_town.luau` (spawn, boutiques, portails, vie). Tout se reconstruit section par section. Ils demandent
    `ServerStorage.HubKit` (grappins exposés, panneaux, émetteurs repris de l'ancien hub) : **ne pas le supprimer**. Lancement :
    les mapper le temps du chantier dans `default.project.json` (`ServerStorage.HubTool` / `HubTown`), puis retirer.
    **Plan** : écailles hexagonales (pas de 48) autour de (0, 60). Place Y 21,8 (7 écailles, `FirstHook` au centre) ; anneau 2
    Y 17 (spawn au sud (0, 162), avenues est / ouest à gradins, 7 boutiques ouvertes et le mur des classements) ; anneau 3 Y 12,2
    (portails, 4 hameaux, 2 étangs à cascade). Portails : à l'est Dimension, Forêt, Désert ; à l'ouest Ciel, Glace, Volcan,
    du côté de leur monde. Belvédère sur le crâne (Y 38) par l'escalier de la nuque ; bases par la queue.
    **Pontons** (`Hub.CONNECT` = raccords) : ceux des pattes arrière sont des courbes (`via`) qui suivent la patte et arrivent
    dans l'axe du pont du monde (demande du porteur) ; `Pier_Dimension` va d'un trait jusqu'à (570, 12.3, −30).
    **Yeux** (tag `TitanEye`, `Effects/TitanEye`) : suivent chaque joueur, clignent, se plissent de près.
    5 747 pièces (ancien : ~10 100), 43 lumières.
    **Contrôles** : 3 paires de faces confondues, sans gravité (poteau dans la carapace, une planche de la queue) ; à pied, avatar
    max : spawn, place, 7 comptoirs, 6 portails, nuque et crâne, queue jusqu'à la promenade, pontons Forêt, Désert (début),
    Dimension et Ciel jusqu'au pont du monde ; chute dans le vide -> spawn ; invites présentes ; aucune erreur de script.
    Non testé : mobile, effets réduits, plusieurs joueurs, pontons Glace et Volcan, voyage par un portail, animation des yeux
    vérifiée sur captures seulement.
    **Retirés** : arène des boss (`BossSpawnPoint`), points `GrappleAnchor`, collines du hub (`Hub.HillVegetation`, source de
    `build_base_hills.luau` : la reprendre dans la copie).
    **Piège** : les `Veil` de `CloudSea` (1 000 studs) s'attrapaient à la souris dans Studio, la mer de nuages avait été
    déplacée de 134 studs : ces pièces sont verrouillées.
  - **Champs de bataille refaits (22/12/2026, version de place 300 ; dernière version avec les anciennes bases : 298, sauvegarde du hub)**, demande du porteur (« je te fais confiance ») :
    `tools/studio/build_base.luau` réécrit (`build(1..8)`, `buildRidges()`, `buildHydra()`) ; ancien générateur : commit 2eb367b.
    **Géométrie du combat inchangée** (route, 64 socles, ligne de défense, estrade, promenade, tags) : simulateur et code valables.
    **Côté ennemi** : hydre de pierre à 8 têtes, une par voie (`Base<N>/HydraHead`, yeux à la couleur de la base, 3 formes de
    cornes) ; les ennemis sortent de la gueule (Z −513). Cous et corps dans `Bases.Hydra` (sans collision, au-dessus du vide, jusqu'à
    Z ~−725). Sol en 4 bandes, de l'herbe à la terre corrompue ; `Bases.Ridges` : 9 crêtes entre les voies, basses près des
    socles, hautes vers les têtes. **Côté joueur** : fort à la couleur de la base (porte à toit, 2 bastions, atelier avec forge, grand
    arbre), socles hexagonaux sertis d'or, cristal tenu par des griffes de grappin, garde-corps au sud de la promenade
    (ouvert sur |X| < 9 devant le chemin du hub). Décors `Tier2`…`Tier8` refaits, libellés dans `BaseConfig.LEVEL_DECOR`.
    Pièces : ~690 par base (dont ~130 de décors de niveau, non répliqués tant que la base ne les a pas), crêtes 952, hydre 307 ;
    `Bases` : 7 375 pièces avec la végétation, 72 lumières (avant : ~3 270 instances au total) ; budget indicatif dépassé.
    **Décor validé par le porteur le 22/12/2026.** Testé en Play via le MCP (1 joueur) : à pied avec l'avatar max (pont → base 5 → atelier → champ → gueule → retour,
    promenade vers l'est) ; prise de la base 5, mécanicien, niveaux 1 à 8, 8 monstres posés, vague 1 et boss
    gagnés ; ~59 images/s dans Studio. Relevé des faces : cas restants cachés (sous une pièce ou contre la voisine).
    Non testé : plusieurs joueurs, mobile, vraie défaite (seul le masquage de l'estrade a été regardé), mode Infini.
    **Astuce** : pour lancer un générateur sans toucher à `default.project.json`, le copier un moment dans
    `assets/monsters/models/` (synchronisé dans `ServerStorage.MonsterModels`), `require(module:Clone())`, puis le supprimer.
  - **Volcan maudit : île construite (23/12/2026, version de place 331 ; avant : 328)**, demande du porteur (« je te fais
    confiance ») d'après son image. `tools/studio/build_volcano.luau` (`build()`, `audit()`, graine fixe) remplace `Island`,
    `LandmarkBlock` et ajoute `Backdrop`. Ancienne île provisoire (236 éléments) : pas de copie `.rbxm`, elle est dans la version 328.
    Le pont du hub (700 studs), `EntryPad` et `ReturnPortalSpot` sont gardés (ces deux derniers seulement recolorés).
    **Plan** (repère local, attribut `Island.Frame`) : cratère flottant, anneau de basalte de rayon ~420 autour de (15, 335), rempli
    d'une mer de lave (Y −41, sans collision : on s'y enfonce, puis le sauvetage de `LobbyService` à Y −42 ramène). `Isle_Shore` « Rivage
    des braises » (0, 125) R 88 Y 12.2 ; `Isle_Arches` « Plateau des arches » (−150, 325) R 80 Y 24.2 ; `Isle_Crater` « Trône du
    volcan » (130, 500) R 105 Y 48.2 ; `Isle_Forge` « Fosse d'obsidienne » (280, 235) R 78 Y 4.2, à part ; `Islet_Lookout`
    (−250, 560) Y 48.2, flottant. 2 escaliers (20 et 40 marches), 2 ponts naturels (`Bridges`). Noms provisoires.
    **Décor** : 2 pics jumeaux et leur `GreatLavaFall`, aiguille à fissures de lave, 4 coulées `LavaFall`, arches, arbres corail,
    orgues, éclats d'obsidienne, `EmberClaw` (serre géante, clin d'œil au Croc de braise), radeaux de croûte (`DecorSpin`).
    6 427 pièces avec le pont, 60 lumières, 24 émetteurs (budget 7 000 : ~570 libres, + ~290 quand le parcours remplacera le pont).
    **Ciel** : `SkyConfig.WORLDS.CursedVolcano` (lumière, brume, étalonnage) ; 6 images de `assets/skies/CursedVolcano` publiées sur le
    compte du porteur (`image_ids.json`), vues en Play, à valider. `haze` 1,8 : à 1,2, l'Atmosphere bleuit les rochers lointains.
    **Contrôles** : aucune face confondue gênante (cas restants : dessous et pièces cachées, 4 petits détails) ; hauteur libre ≥ 7,5
    sur le sol hors décor. **Testé à pied en Play** (avatar max, 1 joueur), à valider : fin du pont du hub, les 4 plateaux, le Belvédère,
    escaliers et ponts, aller et retour (Fosse et Belvédère compris) ; chute dans la lave -> spawn du hub (tant que `ZoneConfig.world` n'existe pas). ~46 images/s dans
    Studio. Non testé : mobile, effets réduits, plusieurs joueurs, pont du hub en entier, place libre pour les monstres.
    **Reste** : monstres d'après les planches du porteur.
    **Règle** : une grande surface en `Neon` doit être bien plus sombre que voulu, le `Bloom` l'éclaircit.
  - **Parcours hub → Volcan ★★★★★ (23/12/2026, version de place 336 ; avant : 331)** : `Worlds/CursedVolcano/Bridge` remplacé par `Parkour` (copie
    `assets/map-backups/CursedVolcano_HubBridge.rbxm`, 269 pièces, relue avec Lune). Même axe, 700 studs : rapprocher l'île la
    mettrait dans le Désert. `Gate` et `Belvedere` gardés. 39 appuis : colonnes de basalte 6 × 6, 7 geysers
    (tag `ParkourGeyser`, 0,8 s sur 3,2), 6 rideaux de lave (tag `ParkourLava`, 1,3 s sur 3), 3 passerelles à deux mares de lave,
    8 volumes `Checkpoint0…7` (6 drapeaux). 323 pièces, 7 lumières. Cycles sur l'horloge du serveur (`Modules/ParkourTiming`).
    Toucher la lave rejette en arrière, sans dégât. `audit` : tous les sauts faisables en marchant ; trajectoires dégagées.
    D'abord en aperçu (`ZoneConfig.PREVIEW_PARKOURS`), compté depuis la zone `Volcano` (voir plus bas) : prime 900 pièces.
    Joué en Play par un robot (avatar max, en marchant) : appuis 1 à 35 sans raté en 86 s, geysers, rideaux et mares compris ;
    chute -> dernier checkpoint. **Le robot a raté chaque fois le saut 35 -> 36** (rien ne gêne la trajectoire, cause non trouvée) :
    appuis 36 à 39 et arrivée non testés par le robot. **Parcours testé et validé par le porteur le 23/12/2026.**
    **Corrigé** : on pouvait rester debout au fond de la mer de lave (-47) sans être ramené ; `VOID_RESCUE_Y` passe de -45 à -42.
    **Ciel** : affiché seulement quand ses 6 images sont chargées (plus de dégradé bleu). `Effects/AshFall` : pluie de cendres.
  - **Zone Volcan et grotte secrète (23/12/2026, version de place 339)** — à valider par le porteur. Zone `Volcano` : 12 000 pièces +
    vague 25, pièces × 6, collection 9 000 ; Fosse d'obsidienne à la vague 28, Trône à la vague 35 ; **aucun monstre pour l'instant**.
    **Forge oubliée** (`Island/SecretForge`, 175 instances, `Volcano.buildSecret()`, secret `ForgottenForge`, 3 000 pièces) : salle
    de 44 × 32, sol 47, plafond 61, creusée dans le pic derrière la grande coulée. Accès : 7 colonnes de basalte depuis le bord ouest
    du Trône, trois braises pour guider, couloir derrière le rideau de lave. Repère `SecretMonsterSpawn` posé. Hauteur libre mini 8,5.
    Le chemin est continu : avec des vides, une chute finissait dans un creux sombre du pic.
    **Ciel** : `Island/Lava` porte `CenterWorld` / `Radius` (tout le cratère) ; avant, l'arrivée et la grotte gardaient le ciel bleu.
    Vérifié en Play (MCP, 1 joueur, avatar max) : trajet à pied jusqu'à la salle, +3 000 ; portail refusé sans la vague puis sans les
    pièces, accordé (-12 000) ; checkpoints 0 à 7 dans l'ordre (réapparition sur chacun) = +900. Non testé : voyage par le portail.
    **Son** : `GeyserRumble` publié sur le compte du porteur (asset 115668344967750), joué à moins de 70 studs.
  - **Montagnes glacées, Îles célestes, Dimension (23/12/2026, version de place 361 ; avant : 351)** — à valider par le porteur.
    **Étang gelé du camp (`FrozenPond`) corrigé le 26/12/2026** (signalé par le porteur, à valider) : trois plaques empilées à 0,03 stud
    d'écart scintillaient ; remplacées par 5 bandes côte à côte, même dessin, aucun recouvrement (générateur à jour).
    `Worlds/<Id>/Island` + `Parkour` : 5 325 / 5 285 / 3 712 pièces, 36 / 28 / 47 lumières ; parcours 259 / 238 / 279 pièces, 540 / 540 / 570 studs,
    5 checkpoints chacun. Outils : `build_upper_worlds.luau`, `build_parkour.luau`. Anciens ponts : `assets/map-backups/UpperWorlds_HubBridges.rbxm`
    (tags dans `_BackupTags`, relue avec Lune). Secrets : `FrozenHeart`, `HiddenObservatory`, `DreamVault`.
    **Contrôles** : 13 / 9 / 4 faces confondues, cachées ou en bord de falaise. Chemins calculés (rayon 2, hauteur 6,4) de l'entrée vers
    13 dalles de sol et le secret de chaque monde : tous trouvés. **Corrigé** : porte de `DreamVault` (6,5 -> 8,7 de haut), dalles
    intermittentes (décalage inversé), glace qui ne glissait que de 2 studs (3,7 mesurés en marchant), lumière de la Dimension relevée.
    **Robot en Play** : Glace 36 s sans chute, Ciel 66 s et 5 chutes, Dimension 45 s sans chute. Non testé : îles à pied, mobile.
    **Assets des monstres** (compte du porteur) : CloudLamb 123009195644217, EmberSalamander 115167641121056, MagmaToad 122928099642616, ObsidianImp 108905477920729, BasaltCrab 118784626268914, BrimstoneHound 72848614063459, MagmaHound 84887120120992, MeteorHydra 117474720849729, FrostfireLich 92503857748301, CinderPuff 91869576917733, CraterGolem 129312088022028, TempestPegasus 113898172615080, SunbeamDove 106432681998620, MarbleLion 131158169139275, ConstellationSeraph 123401316124686, GalaxyDragon 88745385251039. **Montagnes glacées** (23/12/2026) : SnowballPenguin 103115912596774, FrostFox 117331526756188, GlacierMammoth 113422655786453, FrostCorsair 91445203115692, AuroraPhoenix 86343600719973. **Dimension, Secret** (23/12/2026) : ParadoxWyrm 135261943047835.
  - **Étang des Jardins d'or (24/12/2026)** — à valider par le porteur : le bassin en étoile (`GardenPool`) devient `GardenPond`,
    étang aux contours arrondis (45 pièces sans collision, ~31 × 37 : berge, eau claire et profonde, galets, nénuphars), même endroit.
    Outil : `buildPond` dans `build_upper_worlds.luau`. Attributs `CenterWorld` / `Radius` ajoutés à 4 îlots (Sanctuaire, Derrick,
    belvédères du Désert et de Glace) pour le ciel et la musique.
  - **Grappins exposés au magasin (24/12/2026, version de place 454 ; avant : 440)** — testés en Play (1 joueur, MCP), à valider par le porteur :
    les 7 modèles de `Shops.Hall_GrappleStore` (`Grapple_<Id>` et `Giant` sur le toit) sont remplacés par les nouveaux, construits depuis
    `GrappleModelData` (58 pièces, sans collision). Même place, noms, tags et attributs ; aucun contact avec le décor ; `Grapple_Vine` tourné de 180°
    (fleur vers l'allée). Vérifié : fiches de stats, rotation du géant, vitrines du magasin et de l'atelier.
    Anciens modèles : `ServerStorage.HubKit`. **Relancer `build_hub_town` remettrait les anciens** : mettre `HubKit` à jour avant.
  - **Silhouettes SLIM (25/12/2026 ; état d'avant = version de place 460)** — à valider par le porteur : les six `Worlds/<Id>/Island` en
    `LevelOfDetail = SLIM`, décors animés déplacés dans `Worlds/<Id>/Live` (12 / 48 / 24 / 2 / 7 / 51 enfants, attribut `SlimFrom`), sans changer
    leur position. 3 reliques des Îles célestes dans `Backdrop/Live`. Outil : `tools/studio/apply_slim.luau` ; avant de régénérer un lieu, `removeLive(monde, lieu)`,
    puis `apply()`. Mesures : `CLAUDE.md`, « Silhouettes au loin ».
  - **Spawn du hub refait deux fois (25 et 26/12/2026 ; première refonte = version de place 494)**, demandes du porteur (« 2x mieux », puis « refais
    de 0 en gardant la même idée ») — testé en Play (1 joueur, MCP), **à valider par le porteur**. `Hub.Spawn` : 571 pièces, 4 lumières. Même
    emplacement (0, 162), même axe vers la place. `Rosette` : carapace de 7 écailles en relief, dessin en pixels du monde sur chacune, canal d'eau autour ;
    2 `TurtleFountain` (la ville en miniature sur le dos) qui remplissent le canal ; 2 `HarborClaw` (griffe courbe, cristal `DecorSpin`, planches en
    flèche du quai à son pied) ; `HarborGate` (z 177,3 : « HOOK HUNTERS » côté rosace, « PORT-ÉCAILLE » côté quais, fanions des mondes) ; 2 `FlowerTubs` (bancs retirés le 26/12/2026, demande du porteur),
    `Paving` en écailles, `Petals` (émetteur), PNJ Nino. `HubSpawn` invisible, 6 × 6, pour que la caméra reste devant la porte.
    Outil : `Town.buildSpawn()` de `build_hub_town.luau` (spawn d'origine : commit ef02026, pas de copie `.rbxm`).
    **Contrôles** : aucune face horizontale confondue gênante ; à pied, avatar max : place, porte, escaliers sud et de côté, abords des deux boutiques,
    déversoirs. Non testé : mobile, plusieurs joueurs. **Pièges** : ➜ ne s'affiche pas ; un dessin clair au soleil éblouit (Bloom).
  - **Île du hub refaite (26/12/2026, version de place 500 ; avant : 498)**, demande du porteur (« refais l'île du spawn / le hub en mieux ») — testé en
    Play (1 joueur, MCP), **à valider par le porteur**. Même tortue, mêmes emplacements, tags, niveaux et raccords ; boutiques et portails gardés et
    habillés par-dessus. Hub + boutiques + portails : 9 684 pièces (6 302 avant).
    `Turtle.Rim` : couronne continue de 44 écailles à deux rangs (avant : planches éparses). `Scutes` : 19 petites écailles par grande (place, avenues,
    quais), joints verts autour du cœur, or patiné ailleurs, escaliers à main courante, `Edges` (lierre, bacs fleuris). `FirstHook` : griffes lissées, or
    bruni, éclats de carapace. `Life` : 4 maisons à colombages, 4 `TurtleHouse`, potagers, `Lighthouse` (113, 186 ; faisceau `DecorSpin`), `Balloon`
    (-113, 186), étangs (rochers, roseaux, garde-corps), arbres refaits, sous-bois ; bancs de la place remplacés par des lanternes sur bac.
    `Facade` dans 6 boutiques (`Town.dressShops`) et `Arch` dans les 6 portails (`Town.dressPortals`) : refaits sans toucher au reste, donc sans `HubKit`.
    **Contrôles** : à pied, avatar max : abords de 4 boutiques et des classements, 6 portails, 4 hameaux, étangs, phare, ballon, pontons du Désert, du Volcan, de la Glace et des bases (
    queue), belvédère. Studio, place du hub : 47 images/s, 405 appels de dessin (non mesuré avant). Non testé : mobile, plusieurs joueurs, abords de Missions, Cosmétiques et Invocation, pontons du Ciel, de la Forêt et de la
    Dimension. **Piège** : le calcul de chemin de Roblox échoue vers la queue, alors qu'elle se marche.
  - **Tortue et pontons détaillés (26/12/2026, version de place 502 ; avant : 500)**, demande du porteur (« je soigne la tête et les pontons, sans
    toucher à la ville ») — testé en Play (1 joueur, MCP), **à valider par le porteur**. Raccords, hauteurs et largeur des pontons inchangés.
    `Turtle` : 2 737 pièces (~1 720 avant). Tête (`Head.Detail`) : bec corne à crochet et arête, naseaux visibles, écailles hexagonales sur les joues et le cou,
    paupières, balanes, frange de mousse, coraux, barbe d'algues (`DecorSway`) ; crâne : pont d'observation à rose des vents et garde-corps, pas japonais.
    Pattes (`Flipper…Scales`) : écailles à cœur clair, taches, balanes ; queue : écailles de flanc et épines.
    `Piers` : 2 278 pièces, 18 lumières. Un `PierGate` par monde (nom et couleur, table `PIERS`), lattes de trois bois, poteaux coiffés, deux cordes,
    `PierLantern` à potence, traverses et contrefiches au-dessus du vide, une barque `Skiff` (`DecorSpin`) aux pontons du Désert et du Volcan.
    Outil : `Hub.buildTurtle()` et `Hub.buildDecks()` seulement (ils refont aussi bancs, longue-vue et fanion du crâne).
    **Contrôles** : aucune nouvelle face confondue ; rien sous 8 studs au-dessus des tabliers ; à pied, avatar max : les 6 pontons des mondes, la queue, la nuque et
    le belvédère. Studio : 52 images/s face à la tête. Non testé : mobile, plusieurs joueurs. Le portique de la Dimension frôle les feuilles d'un arbre
    de la ville. **Piège** : `Humanoid:MoveTo` abandonne après 8 s, relancer l'ordre sur un long trajet.
  - **Bâtiments du hub détaillés (26/12/2026, version de place 504 ; avant : 502)**, demande du porteur (« améliore les bâtiments avec les
    suggestions ») — testé en Play (1 joueur, MCP), **à valider par le porteur**.
    - **Boutiques** : `Town.detailShops()` pose un sous-modèle `Details` dans chacune des 8 (1 080 pièces en tout), refaisable sans reconstruire la
      boutique (**ne pas relancer `buildShops`** : `HubKit` contient les anciens grappins). Commun : toit bordé d'écailles et cornes d'or, enseigne
      encadrée (avancée devant le plafond, qui coupait les lettres), chapiteaux, colombages et fenêtres sur les côtés, tapis, comptoir à panneaux. Propre
      à chacune : cordes et crochets, engrenage et outils, miroir et mannequin, flèches et fanions, plume géante et pupitre, ballons et cadeaux,
      arches, griffes et runes de l'œuf, statues et tapis rouge des classements.
    - **Hameaux** (`Town.buildLife()`, même tirage) : porche, lanterne, lucarne, tuiles, lierre et fumée pour les maisons ; pattes, colombages et cheminée
      pour les maisons-tortues ; étals garnis. L'arbre du portique de la Dimension est reculé de 6 studs.
    - **Pontons** : une barque à chacun des six (`PIERS.boat` = place le long du ponton) ; au-dessus d'une patte, elle flotte plus haut.
    - **Tortue** : elle ronronne et ferme à demi les yeux quand un joueur monte sur sa tête (`TitanEye`, son `TitanPurr`, 25 s entre deux, légère
      secousse désactivable), sur son écran seulement. Aucun nouveau tag.
    - Vérifié avec l'avatar max (HipHeight 2,77) : comptoir et deux côtés des 8 boutiques ; ronronnement en montant à pied, une seule fois ; 49 images/s et
      440 appels de dessin depuis la tête, dans Studio. Superpositions restantes dans les ajouts : faces cachées seulement (toits, dos du panneau
      d'outils). Non testé : mobile, plusieurs joueurs, abords des maisons à pied, son jamais écouté.
  - **Portique « LES BASES » agrandi, podium et bruits des boutiques (26/12/2026, version de place 507 ; avant : 504)**, demande du porteur —
    testé en Play (1 joueur, MCP), **à valider par le porteur**.
    - `BaseGate` (`Town.buildLife`) : piliers à x ±14,5 (±10 avant), ~25 de haut au lieu de 14, enseigne 21 × 4,6, écu aux épées croisées, étendards des deux
      côtés, vasques à griffes, deux lanternes. Passage de 22 de large, 10,6 de haut sous les lanternes. Aucun contact avec le décor voisin.
    - Podium : trois repères `PodiumSpot` (attribut `Rank`) ; `LobbyService` y écrit `PodiumUserId` (captures totales, 0 = place vide) et
      `Effects/PodiumStars` y pose l'avatar, sur chaque écran (pas en mode Performance). La coupe est montée au-dessus de l'enseigne.
    - Vérifié : portique vu des deux côtés et traversé avec l'avatar max ; bruit entendu (niveau mesuré) aux 7 boutiques ; joueur posé au rang 1 après
      des captures du menu Test, animé, pieds sur la marche ; rangs 2 et 3 avec des comptes simulés. **Non vérifié** (Studio n'affichait plus la 3D) :
      rendu du podium et de la coupe, texte « PORT-ÉCAILLE » au dos, fluidité sur téléphone. Bruits jamais écoutés, deux volumes retouchés après mesure.
    - Bruits de métier au comptoir proche : `Effects/ShopAmbience`, sons et rythme dans `SoundConfig.SHOP_CALLS` (Pro Sound Effects).
  - **Stand de la Boutique à la place du Pavillon des événements (26/12/2026 ; avant : version de place 581)**, demande du porteur —
    testé en Play (1 joueur, MCP, PC), **à valider par le porteur**.
    - `Shops.Hall_Shop`, même emplacement que `Hall_Events` (277 pièces, 2 lumières) : pavillon violet, étoile géante qui tourne sur le toit, mur étoilé,
      comptoir de Stella. `ExclusivePodium` : Astral-Nexus de face (7,6 de haut, 14,9 de large), nom et prix sur le pupitre. Trois skins
      sur socles (`Kraken`, `Dragonet`, `CosmicYoyo`, 4,3 de haut).
    - Les modèles ne sont pas dans la place : repères `ModelShowcase` (`PreviewFolder`, `PreviewModel`, `PreviewHeight`, `PriceSign`), remplis par
      `HubDecorController` depuis les aperçus publiés. Le prix suit l'offre de lancement (`PaidMonster.priceAt`). Changer de vedette = changer
      `PreviewModel` et le nom du pupitre ; le prix reste celui du monstre payant.
    - Deux `ShopCounter` (`Shop`, `Shop:Monster`) : les deux ouvrent la Boutique. L'événement de la semaine est passé dans la fenêtre Quêtes.
    - Outil : `Town.buildShop("Hall_Shop")` refait une seule boutique. Ancien stand : `assets/map-backups/Hall_Events_generator.luau`.
    - Vérifié avec l'avatar max (HipHeight 2,77) : podium, comptoir, socles, sortie ; les deux invites ; aucune superposition visible. Non testé :
      mobile, plusieurs joueurs, fin de l'offre sur le pupitre, bruits à l'oreille.
  - **Podium du monstre du calendrier (27/12/2026, version de place 611 ; avant : 610)**, demande du porteur — testé en Play (1 joueur, MCP, PC),
    **à valider par le porteur**.
    - `Shops.Hall_Shop.DailyPodium` (21 pièces, aucune lumière), sur le parvis, à gauche en arrivant : repère de la boutique (14, 0, −5,6), tourné de 30°
      vers l'escalier. Socle rond de 8,6 en cadran (douze heures), Chrono-Kraken de 6,4 de haut (`ModelShowcase`), pupitre « FREE · DAY 7 LOGIN REWARD ».
    - `ShopCounter` `Missions` / `Login` : l'invite ouvre la fenêtre Quêtes sur l'onglet Login.
    - Outil : `Town.buildDailyPodium()` le refait seul (`buildShop("Hall_Shop")` aussi).
    - Vérifié : aucun contact avec le décor, approche à pied, invite, animation, 51 images/s dans Studio. Non testé : avatar max, mobile, plusieurs joueurs.
  - **Aile « Endless » du monument des Classements (27/12/2026)**, demande du porteur — posée en Edit, **jamais vue à l'écran ni testée à pied, à valider**.
    - `Shops.Monument_Leaderboards.EndlessWing` (6 pièces, aucune lumière) : mur violet de 10,2 × 14, juste après le pilier est, tourné de 40° vers le podium ;
      `Panel_endless` (−27,5, 26,92, −32,66), tag `LeaderboardPanel`, `Stat` = `endless`.
    - Enseigne du monument : « WORLD TOP HUNTERS » (classements mondiaux).
    - Outil : `Town.buildEndlessWing()` la refait seule. Aucun contact avec le décor, sauf le pied enfoncé dans le sol (voulu).
  - **Stand des monstres exclusifs (28/12/2026)** : `ExclusivePodium` montre désormais le monstre en offre (posé par le client). Dans la map, seul le salut de
    `NPC_Stella` change (« Come and see our exclusive monsters! »). Pas encore vu dans la vraie map.
- **Emojis des panneaux remplacés** (26/12/2026) : `BaseGate.GateSign`, `Monument_Leaderboards` (enseigne et 3 titres) et les titres
  `ServerStorage.HubKit.Board_*` portent des noms d'icônes (`:trophy:`…) et le tag `IconText`. Les 22 panneaux de `ServerStorage.HubChantier` gardent
  leurs emojis (réserve, pas affichés).
- Explorer : `Workspace.Map` → `Hub`, `BattleArena`, `Bases`, `Portals`, `Shops`, `Worlds`.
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
