# Plan de progression : 10 h de jeu

Conception validée par le porteur du projet le 22/12/2026. Les temps et les gains sont des **objectifs** (hypothèse :
~60 captures par heure), à vérifier en jeu.

| Phase | Zone | Temps | Ouverture (pièces + captures) | Base | Pièces par capture | Vague visée |
|---|---|---|---|---|---|---|
| Early | 1. Forêt enchantée | 0 h – 1 h | gratuite | 3 | × 1 | 5 |
| Early | 2. Désert mystérieux | 1 h – 2 h 30 | 1 500 + 40 | 5 | × 2,5 | 15 |
| Mid | 3. Montagnes glacées | 2 h 30 – 4 h 15 | 5 000 + 110 | 6 | × 3,5 | 25 |
| Mid | 4. Volcan | 4 h 15 – 6 h 15 | 12 000 + 200 | 7 | × 6 | 35 |
| Late | 5. Îles célestes | 6 h 15 – 8 h 15 | 25 000 + 300 | 8 | × 11 | 45 |
| End | 6. Dimension mystérieuse | 8 h 15 – 10 h | 40 000 + 420 | 8 | × 12 | 60 |

Îles de la Forêt : Bois sombre à 60 captures, Arbre-mère à 200 captures.

**10 monstres par zone (60)** : 2 Communs, 2 Peu communs, 2 Rares, 1 Épique, 1 Légendaire, 1 Mythique, 1 Secret.
Noms et modèles originaux, style voxel.

**Mutations** (tirées par le serveur à l'apparition, chances affichées, jamais vendues en Robux) : Doré 4 %, Géant 3 %,
Givré 2,5 %, Ardent 2,5 %, Spectral 1 %, Prismatique 0,3 %. Une mutation capturée est gardée pour l'espèce ; le joueur
choisit laquelle activer.

## Étapes
1. Équilibrage : pièces par zone, prix, verrous d'îles, réapparition, reprise au palier : **codé et testé en Play, à valider**.
   PV des boss au début : réglés dans le chantier « niveaux de monstres » (simulateur `tools/sim`).
2. Niveaux de monstres (captures de l'espèce + pièces) : en cours (`BattleConfig.DEFENDER_LEVEL`).
3. Mutations (codées et testées en Play le 22/12/2026, à valider). 4. Dégâts des monstres posés selon la zone. 5. Monstres : Forêt (10), Désert, puis une zone à la fois.
