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

### Essai de rééquilibrage du 27/12/2026, retiré le 28/12/2026 (demande du porteur)
**Plus en place** : les valeurs d'avant sont revenues ; seul le verrou par zone est resté.
L'essai comprenait : un seul Secret vivant à la fois par monde, taux d'apparition inchangés (0,05 / 0,2 / 0,5 / 1 % selon l'île ; ÷ 5 essayé puis
retiré) ; bonus de série plafonné à +25 % et parfaites à +35 % (+50 % chacun avant) ; EXP de capture resserrée entre raretés
(20 / 36 / 60 / 95 / 140 / 220 / 500, avant 10 à 1 500). Pièces de base inchangées (baisse de 30 % essayée puis retirée).
**Verrou par zone** : les 20 vagues d'un monde demandent de l'avoir débloqué ; sinon les 10 dernières accessibles se rejouent.
Simulé, 2 à 4 graines, 15 h au plus ; heures d'arrivée, puis fin de la vague 120 :

| Joueur simulé | Désert | Glace | Volcan | Ciel | Dimension | Vague 120 | Vague 120, sans l'essai |
|---|---|---|---|---|---|---|---|
| moyen | 0,5–0,6 | 1,1–1,3 | 2,6–2,7 | 3,8–5,3 | 7,0–7,7 | 9,7–14,1 | 6,0–8,3 |
| expert | 0,5 | 1,0 | 1,5–1,6 | 2,6–2,7 | 6,5–6,7 | 8,4–8,6 | non mesuré |
| chasseur de rares | 0,5 | 0,8 | 1,2–1,3 | 1,8 | 3,7–3,8 | 4,8–5,0 | 3,1–3,4 |
| chasseur, 2 Game Passes, Astral-Nexus | 0,5 | 0,8 | 1,1 | 1,4 | 1,9–2,0 | 2,3 | 1,9–2,0 |

Chasseur = vise le monstre le plus rare parmi 8, presque sans pause (profil d'essai, pas dans `PLAYERS`). La limite d'un Secret vivant
n'est pas simulée : le modèle ne connaît que des chances de rencontre.
Autres essais, pas codés :
- un seul Secret *capturable* par monde et par joueur : chasseur 5,9 à 6,0 h, moyen presque inchangé ;
- plus d'EXP partout : moyen 6,9 à 13 h, chasseur 3,7 à 4,7 h (la chance de trouver un Secret pèse plus que l'EXP) ;
- Secret garanti après 45 min sans en capturer (mesuré avec les Secret ÷ 5) : moyen 6,6 à 8,3 h, chasseur 5,9 h.
Les deux tableaux plus haut décrivent les valeurs en place.

Règles à garder :
- un monde paie environ deux fois plus que le précédent ; son grappin coûte le prix de son ouverture (Forêt : 500) ;
- parcours, secret et collection = montant de la Forêt (150 / 500 / 1 500) × multiplicateur du monde ;
- missions : Étoiles seulement depuis le 27/12/2026, donc aucune pièce ;
- les captures restent la première source de pièces ; les œufs ne sont jamais un raccourci vers un grappin.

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
