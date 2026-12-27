# Plan de la Campagne : 15 vagues par zone

> **23/12/2026 : le porteur a choisi 20 vagues par zone (120 vagues), codé.** Ouvertures à la 5e et à la 10e vague de chaque zone, boss de zone à
> la 20e seulement, boss dans la vague. Les numéros ci-dessous (15 par zone) sont à décaler ; les six familles sont faites (26/12/2026).

**Proposé le 23/12/2026, à valider par le porteur. Rien n'est codé.** « Mode histoire » = le mode Campagne actuel.
Le mode Infini ne change pas.

## 1. Principe

6 zones × 15 vagues = **90 vagues**, numérotées de 1 à 90. Chaque zone a sa famille d'ennemis et son boss.
Valider la dernière vague d'une zone remplit la condition de vague de la zone suivante (le prix en pièces reste).

| Zone | Vagues | Famille d'ennemis | Boss de la zone | Ouvre | État |
|---|---|---|---|---|---|
| 1. Forêt enchantée | 1 à 15 | Slimes | Titan, Roi des slimes (10 à 14), puis Chef de guerre gobelin (15) | Désert | **déjà en jeu** |
| 2. Désert mystérieux | 16 à 30 | Gobelins | Chef de guerre gobelin (25 à 30) | Glace | **déjà en jeu** |
| 3. Montagnes glacées | 31 à 45 | Les Gelés | Colosse du blizzard | Volcan | à créer |
| 4. Volcan maudit | 46 à 60 | Les Cendreux | Seigneur des scories | Ciel | à créer |
| 5. Îles célestes | 61 à 75 | La Garde des nuées | Archonte de l'orage | Dimension | à créer |
| 6. Dimension mystérieuse | 76 à 90 | Les Échos | Le Premier Écho | fin de l'histoire | à créer |

Les vagues 1 à 30 gardent leurs ennemis et leurs boss. Le Chef de guerre reste à la vague 15, comme sur sa planche :
il termine la Forêt et annonce les gobelins du Désert. Après la vague 90, les vagues continuent sans fin avec les
ennemis et les boss habituels (Rôdeurs, Roc-Titan…), pour le record.

## 2. Déroulé type des zones 3 à 6

Chaque vague garde son boss obligatoire. « Grand » = le même ennemi en plus gros, comme pour les slimes.

| Vague de la zone | Ennemis | Boss | But |
|---|---|---|---|
| 1 – 2 | type 1 (de base) | Grand type 1 | découvrir la zone |
| 3 – 4 | + type 2 (rapide) | Grand type 2 | tester la cadence |
| 5 – 6 | + type 3 (résistant) | Grand type 3 | **ouvre la 3e île** (vague 5) |
| 7 – 8 | + type 4 (piégeur) | Grand type 4 | capacité nouvelle de la zone |
| 9 | + type 5 (soutien) | Grand type 5 | famille complète |
| 10 | famille complète | **boss de la zone**, 1re rencontre | **ouvre la 4e île** |
| 11 | assaut rapide (surtout type 2) | Grand type 2 | vague à thème |
| 12 | mur (surtout type 3) | Grand type 3 | vague à thème |
| 13 | piège (surtout type 4) | Grand type 4 | vague à thème |
| 14 | soutien (surtout type 5) | Grand type 5 | vague à thème |
| 15 | famille complète | **boss de la zone**, version finale | **ouvre la zone suivante** |

## 3. Les quatre familles à créer

Noms provisoires, originaux. Comme aujourd'hui, un ennemi n'attaque **jamais** les monstres posés. Une seule capacité
nouvelle par zone ; les autres existent déjà dans `EnemyAbilities`.

### Les Gelés (31 à 45)
**Faits le 24/12/2026, vagues 41 à 60** (20 vagues par zone) : voir CLAUDE.md, « Gelés ».

| Type | Capacité |
|---|---|
| 1. Grelottin (petit bloc de neige) | aucune |
| 2. Patineur | Ruée (`Rush`) |
| 3. Porte-glacier | Rempart (`Guard`) |
| 4. Coque-givre | **nouvelle, « Carapace » (`Shell`)** : très résistant au-dessus de 50 % de PV, puis la glace casse et il accélère |
| 5. Souffle-bise | Transe (`Haste`) |
| Boss : Colosse du blizzard | Armure par moments (`Armor`) ; version finale : appelle aussi des Grelottins |

### Les Cendreux (46 à 60)
**Faits le 26/12/2026, vagues 61 à 80** (20 vagues par zone) : voir CLAUDE.md, « Cendreux, Garde des nuées, Échos ».
| Type | Capacité |
|---|---|
| 1. Tisonnet | aucune |
| 2. Flammèche | Sauve-qui-peut (`Frenzy`) |
| 3. Scorion | Bouclier (`Block`) |
| 4. Braise-morte | **nouvelle, « Renaissance » (`Revive`)** : se relève une seule fois avec 35 % de ses PV |
| 5. Marmiteur | Bombe (`Explode`) |
| Boss : Seigneur des scories | Appel de sbires (`Summon`) ; version finale : se relève une fois |

### La Garde des nuées (61 à 75)
**Faits le 26/12/2026, vagues 81 à 100** (20 vagues par zone) : voir CLAUDE.md, « Cendreux, Garde des nuées, Échos ».
| Type | Capacité |
|---|---|
| 1. Plumeau (petit garde de nuage) | aucune |
| 2. Éclaireur du vent | **nouvelle, « Bond » (`Leap`)** : au premier coup reçu, saute 18 studs en avant |
| 3. Bouclier d'or | Bouclier (`Block`) |
| 4. Brumeux | Intouchable par moments (`Phase`) |
| 5. Carillonneur | Onde de vie (`Heal`) |
| Boss : Archonte de l'orage | Ruée (`Rush`) ; version finale : appelle aussi des gardes |

### Les Échos (76 à 90)
**Faits le 26/12/2026, vagues 101 à 120** (20 vagues par zone) : voir CLAUDE.md, « Cendreux, Garde des nuées, Échos ».
| Type | Capacité |
|---|---|
| 1. Reflet | aucune |
| 2. Fragment | Division (`Split`) |
| 3. Monolithe | Rempart (`Guard`) |
| 4. Contretemps | **nouvelle, « Retour en arrière » (`Rewind`)** : une fois, sous 30 % de PV, recule de 30 studs et récupère 40 % de PV |
| 5. Métronome | Transe (`Haste`) |
| Boss : Le Premier Écho | Intouchable par moments (`Phase`) ; version finale : un retour en arrière |

À produire : **20 ennemis + 4 boss**, soit 24 modèles en blocs (`EnemyModelKit`, aucun mesh à publier).
Les « Grands » réutilisent les modèles des ennemis.

Descriptions détaillées : [monster-descriptions.md](monster-descriptions.md).

## 4. Difficulté

La courbe des ennemis **ne change pas**. Aujourd'hui les monstres posés ont la même force quelle que soit leur zone :
c'est ce qui bloque l'histoire. La solution est l'étape 4 du plan de progression, un **bonus de dégâts selon la zone
d'origine du monstre** :

| Zone d'origine | Forêt | Désert | Glace | Volcan | Ciel | Dimension |
|---|---|---|---|---|---|---|
| Dégâts | × 1 | × 1,8 | × 2,1 | × 2,3 | × 2,6 | × 3,4 |

Mesuré au simulateur (3 graines par vague, sans mutation, chaque espèce posée une seule fois) :

| Vagues | Équipe visée à la fin de la zone | Sans bonus | Avec bonus | Durée sans défaite |
|---|---|---|---|---|
| 1 – 15 | 4 monstres niv. 3 (Commun à Épique) | vague 16 | vague 16 | 20 min |
| 16 – 30 | 5 monstres niv. 5 (2 Légendaires) | vague 26 | vague 30 | 22 min |
| 31 – 45 | 6 monstres niv. 6 (1 Mythique) | vague 37 | vague 46 | 21 min |
| 46 – 60 | 7 monstres niv. 7 (2 Mythiques) | vague 47 | vague 67 | 19 min |
| 61 – 75 | 8 monstres niv. 8 (4 Mythiques) | vague 66 | vague 78 | 17 min |
| 76 – 90 | 8 monstres niv. 9 (1 Secret, 4 Mythiques) | bloquée dès la 76 | vague 90 | 17 min |

Soit **environ 2 h de combat** sur les 10 h visées ; les vagues tournent pendant que le joueur capture.

**Limites** : au-delà de la vague 30, la mesure utilise les ennemis habituels, pas les futures familles. Le Volcan
paraît trop facile (67 pour 60). Tout sera recalibré famille par famille. Le bonus renforce aussi le mode Infini.

## 5. Règles à ajuster

- **Ouverture des zones** : vagues 15 / 30 / 45 / 60 / 75 (aujourd'hui 15 / 20 / 25 / 35 / 45). Prix inchangés.
- **Îles** : 3e île à la 5e vague de la zone, 4e île à la 10e. Forêt 5 / 10, Désert 20 / 25, Glace 35 / 40,
  Volcan 50 / 55, Ciel 65 / 70, Dimension 80 / 85. L'Arbre-mère passerait donc de la vague 20 à la 10.
- **Défaite** : reprise au dernier palier de **5** vagues (1, 6, 11 de chaque zone), au lieu de 10. Avec 10, les paliers
  tomberaient au milieu des zones.
- **Prime unique** : à la fin de chaque zone (toutes les 15 vagues), 750 pièces × numéro de zone,
  au lieu de 500 toutes les 10 vagues. Récompense des boss inchangée.
- **Affichage** : « Montagnes glacées · vague 3 / 15 » dans le bandeau ; carte d'introduction à la vague 1 de la zone,
  écran « Zone terminée » à la 15 ; la fenêtre Combat montre les 6 zones et leur avancement.
- **Histoire** : deux phrases au début de chaque zone et deux à la fin. Pas de cinématique dans cette version.

## 6. Étapes (validation du porteur entre chacune)

1. **Structure** : table des zones de Campagne (pure), seuils, reprise, primes, affichage, tests. Vagues 1 à 30 jouables
   dans le nouveau format ; dès la 31, ennemis habituels.
2. **Bonus de dégâts par zone**, simulateur et objectifs de la CI étendus à la vague 90.
3. **Les Gelés** : capacité `Shell`, 5 ennemis, boss, vagues à thème, calibrage, test en Play.
4. **Les Cendreux**. 5. **La Garde des nuées**. 6. **Les Échos** et la fin de l'histoire. Même méthode.

Les étapes 1 et 2 vont ensemble : sans le bonus, les nouveaux seuils ralentiraient trop l'ouverture des zones.

**Fichiers principaux** : `CampaignConfig` (`ERAS`), `BossConfig`, `BattleConfig`, `EnemyAbilities`, `BattleSim`,
`EnemyRuntime`, `BattleDifficulty`, `BattleRewards`, `CampaignMode`, `ZoneConfig`, `BattleHud`, `BattleModesPanel`,
`tests/run.luau`.

**Points d'attention**
- `campaign.milestonesPaid` compte des paliers de 10 vagues : migration de sauvegarde (`DATA_VERSION` 2) à prévoir.
- `bestWave` garde son sens. Les zones déjà débloquées le restent, mais des îles pourraient se refermer pour un profil de
  test dont le record est sous le nouveau seuil.
- Toute capacité nouvelle s'écrit une seule fois dans `EnemyAbilities`, partagé par le serveur et le simulateur.
- Il manque des monstres à capturer en Glace, au Ciel et dans la Dimension : l'équipe visée suppose un Épique, un
  Légendaire et un Mythique par zone. La Glace n'a pas encore d'Épique (l'équipe mesurée n'en utilise pas).
- L'objectif « vague 10 » du tutoriel annonce le Chef de guerre gobelin, alors que le boss de la vague 10 est le Roi des
  slimes : à corriger à l'étape 1.

## 7. À décider par le porteur

1. Seuils des zones : 15 / 30 / 45 / 60 / 75 (recommandé, une zone = un chapitre) ou garder les seuils actuels, plus
   rapides mais décalés de l'histoire.
2. Arbre-mère à la vague 10 (recommandé, même règle partout) ou toujours à la vague 20.
3. Familles et noms des zones 3 à 6 : ceux du plan, ou d'après des planches fournies par le porteur.
