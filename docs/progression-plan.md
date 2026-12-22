# Plan de progression : 10 h de jeu

Conception validée par le porteur du projet le 22/12/2026. Les temps et les gains sont des **objectifs** (hypothèse :
~60 captures par heure), à vérifier en jeu.

| Phase | Zone | Temps | Ouverture (pièces + vague de Campagne validée) | Base | Pièces par capture | Vague visée |
|---|---|---|---|---|---|---|
| Early | 1. Forêt enchantée | 0 h – 1 h | gratuite | 3–4 | × 1 | 15 |
| Early | 2. Désert mystérieux | 1 h – 2 h 30 | 1 500 + vague 15 | 5 | × 2,5 | 20 |
| Mid | 3. Montagnes glacées | 2 h 30 – 4 h 15 | 5 000 + vague 20 | 6 | × 3,5 | 25 |
| Mid | 4. Volcan | 4 h 15 – 6 h 15 | 12 000 + vague 25 | 7 | × 6 | 35 |
| Late | 5. Îles célestes | 6 h 15 – 8 h 15 | 25 000 + vague 35 | 8 | × 11 | 45 |
| End | 6. Dimension mystérieuse | 8 h 15 – 10 h | 40 000 + vague 45 | 8 | × 12 | 60 |

Îles de la Forêt : Bois sombre à la vague 5, Arbre-mère à la vague 20 (record de Campagne ; depuis le 22/12/2026, avant :
captures totales). Zones 3 à 6 : vagues proposées (objectif de la zone précédente), à régler quand elles seront codées.

Désert à la vague 15 (choix du porteur, 22/12/2026) ; vague 20 pour la zone 3 : proposée en conséquence, à valider.
Le début de partie est guidé par 13 objectifs (`GuideConfig`).

**10 monstres par zone (60)** : 2 Communs, 2 Peu communs, 2 Rares, 1 Épique, 1 Légendaire, 1 Mythique, 1 Secret.
Noms et modèles originaux, style voxel.

**Mutations** (tirées par le serveur à l'apparition, chances affichées, jamais vendues en Robux) : Doré 4 %, Géant 3 %,
Givré 2,5 %, Ardent 2,5 %, Spectral 1 %, Prismatique 0,3 %. Une mutation capturée est gardée pour l'espèce ; le joueur
choisit laquelle activer.

## Étapes
1. Équilibrage : pièces par zone, prix, verrous d'îles, réapparition, reprise au palier : **codé et testé en Play, à valider**.
   PV des boss au début : réglés dans le chantier « niveaux de monstres » (simulateur `tools/sim`).
2. Niveaux de monstres (EXP de capture + pièces depuis le 22/12/2026) : en cours (`BattleConfig.DEFENDER_LEVEL`).
3. Mutations (codées et testées en Play le 22/12/2026, à valider). 4. Dégâts des monstres posés selon la zone. 5. Monstres : Forêt (10), Désert, puis une zone à la fois.
