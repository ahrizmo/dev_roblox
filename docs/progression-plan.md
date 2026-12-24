# Plan de progression : 10 h de jeu

Conception validée par le porteur du projet le 22/12/2026. Les temps et les gains sont des **objectifs** (hypothèse :
~60 captures par heure), à vérifier en jeu.

| Phase | Zone | Temps | Ouverture (pièces + vague de Campagne validée) | Base | Pièces par capture | Vague visée (ancienne numérotation) |
|---|---|---|---|---|---|---|
| Early | 1. Forêt enchantée | 0 h – 1 h | gratuite | 3–4 | × 1 | 15 |
| Early | 2. Désert mystérieux | 1 h – 2 h 30 | 1 500 + vague 20 | 4 | × 2,5 | 20 |
| Mid | 3. Montagnes glacées | 2 h 30 – 4 h 15 | 30 000 + vague 40 | 4 | × 5 | 25 |
| Mid | 4. Volcan | 4 h 15 – 6 h 15 | 60 000 + vague 60 | 5 | × 10 | 35 |
| Late | 5. Îles célestes | 6 h 15 – 8 h 15 | 120 000 + vague 80 | 5–6 | × 20 | 45 |
| End | 6. Dimension mystérieuse | 8 h 15 – 10 h | 270 000 + vague 100 | 8 | × 40 | 60 |

## Économie recalibrée (23/12/2026, à valider par le porteur)
Simulateur d'une partie complète, avec les vraies configs : `lune run tools/sim/economy_sim [heures] [casual | average | expert]`.
Arrivée dans chaque monde, en heures de jeu simulées :

| Joueur simulé | Désert | Glace | Volcan | Ciel | Dimension |
|---|---|---|---|---|---|
| moyen, avant | 0,6 | 1,0 | 1,3 | 2,3 | 3,4 |
| **moyen, maintenant** | 0,6 | 1,2 | 2,1 | 3,9 | 6,2 |
| occasionnel, maintenant | 0,8 | 1,7 | 3,7 | 6,8 | 11,3 |
| expert, maintenant | 0,5 | 1,0 | 1,4 | 2,3 | 3,4 |

Le joueur simulé ne se promène pas et n'hésite jamais : un vrai joueur sera plus lent. Hypothèses : `PLAYERS` dans
`tools/sim/EconomyModel.luau`, à recaler avec de vraies parties.

Règles à garder :
- un monde paie environ deux fois plus que le précédent ; son grappin coûte le prix de son ouverture (Forêt : 500) ;
- parcours, secret et collection = montant de la Forêt (150 / 500 / 1 500) × multiplicateur du monde ;
- missions et paliers d'événement × multiplicateur du monde le plus avancé débloqué (`ZoneConfig.getRewardScale`) ;
- les captures restent la première source de pièces ; les œufs ne sont jamais un raccourci (fragments) vers un grappin.

Îles de la Forêt : Bois sombre à la vague 5, Arbre-mère à la vague 10 (record de Campagne ; depuis le 22/12/2026, avant :
captures totales). Zones 3 à 6 : vagues proposées (objectif de la zone précédente), codées le 23/12/2026,
à valider. Vagues des îles : Glace 23 / 28, Volcan 28 / 35, Ciel 38 / 42, Dimension 48 / 52.

**Monstres manquants pour atteindre 10 par zone** : Montagnes glacées 5 (il manque : 1 Commun, 2 Peu communs, 1 Rare, 1 Épique), Volcan 0 (complet le 23/12/2026), Îles célestes 4
(1 Commun, 1 Peu commun, 2 Rares), Dimension 3 (1 Commun, 1 Peu commun, 1 Rare). Descriptions proposées : [monster-descriptions.md](monster-descriptions.md).

20 vagues par zone (choix du porteur, 23/12/2026) : zones suivantes aux vagues 20, 40, 60, 80, 100.
La partie est guidée du début à la fin par 73 objectifs en 7 chapitres (`GuideConfig`) : tutoriel, un chapitre par monde, épilogue.

**10 monstres par zone (60)** : 2 Communs, 2 Peu communs, 2 Rares, 1 Épique, 1 Légendaire, 1 Mythique, 1 Secret.
Noms et modèles originaux, style voxel.

**Mutations** (tirées par le serveur à l'apparition, chances affichées, jamais vendues en Robux) : Doré 4 %, Géant 3 %,
Givré 2,5 %, Ardent 2,5 %, Spectral 1 %, Prismatique 0,3 %. Une mutation capturée est gardée pour l'espèce ; le joueur
choisit laquelle activer.

## Étapes
1. Équilibrage : pièces par zone, prix, verrous d'îles, réapparition, reprise au palier : **codé et testé en Play, à valider**.
   PV des boss au début : réglés dans le chantier « niveaux de monstres » (simulateur `tools/sim`).
2. Niveaux de monstres (automatiques et gratuits avec l'EXP des captures depuis le 23/12/2026) : codé (`BattleConfig.DEFENDER_LEVEL`).
3. Mutations (codées et testées en Play le 22/12/2026, à valider). 4. Dégâts des monstres posés selon la zone : codé le 23/12/2026 (× 3 par zone, collections pour rattraper). 5. Monstres : Forêt (10), Désert, puis une zone à la fois.
