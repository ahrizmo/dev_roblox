# Hook Hunters : plan de fin de jeu

Proposition du 27/12/2026, à valider. Rien n'est encore codé.

## En bref

Hook Hunters est un jeu Roblox de collection : on capture des monstres au grappin, puis on les pose sur sa base pour
repousser des vagues d'ennemis. La Campagne se termine à la vague 120. Ensuite, le joueur n'a plus de grand objectif.

Nous proposons deux ajouts avant la publication, qui se renforcent :

1. **L'Ascension** : donner jusqu'à 5 étoiles à ses monstres, en recapturant leur espèce et en dépensant ses pièces.
2. **Les paliers et le classement de l'Infini** : des récompenses uniques et un classement remis à zéro chaque semaine.

La boucle devient : chasser, faire monter ses monstres, battre son record, gagner une récompense, recommencer.

## Le problème

| Ce qui manque | Aujourd'hui |
|---|---|
| Un but de puissance | Les monstres s'arrêtent au niveau 10, sans rien après |
| Une dépense | Une fois la base, les mondes et les grappins payés, les pièces ne servent presque plus |
| Une raison de revenir dans les anciens mondes | Une espèce déjà capturée n'apporte plus que des pièces et de l'EXP |
| Un but dans le mode Infini | Un record personnel, sans récompense ni comparaison avec les autres |

## 1. L'Ascension

**Ouverture** : après la victoire à la vague 120. L'équilibrage de la Campagne ne change donc pas pour y arriver.

**Principe** : chaque espèce peut gagner de 1 à 5 étoiles, une par une, chez le mécanicien de sa base. Il faut remplir
trois conditions : le niveau du monstre, le nombre total de captures de l'espèce et le prix en pièces.

| Étoile | Niveau du monstre | Prix pour un Secret | Dégâts | Visuel |
|---|---|---|---|---|
| 1 | 6 | 250 000 | +20 % | étoile au-dessus du nom |
| 2 | 7 | 500 000 | +40 % | socle lumineux |
| 3 | 8 | 1 000 000 | +60 % | légère aura |
| 4 | 9 | 2 000 000 | +80 % | aura complète |
| 5 | 10 | 4 000 000 | +100 % | aura animée et titre du monstre |

**Captures totales demandées et part du prix, selon la rareté**

| Rareté | Étoile 1 | 2 | 3 | 4 | 5 | Prix (× celui d'un Secret) |
|---|---|---|---|---|---|---|
| Commun | 20 | 40 | 70 | 110 | 160 | 0,10 |
| Peu commun | 15 | 30 | 55 | 85 | 120 | 0,15 |
| Rare | 12 | 25 | 45 | 70 | 100 | 0,25 |
| Épique | 10 | 20 | 35 | 55 | 75 | 0,35 |
| Légendaire | 8 | 15 | 25 | 40 | 55 | 0,50 |
| Mythique | 5 | 9 | 15 | 22 | 30 | 0,70 |
| Secret | 2 | 3 | 5 | 7 | 10 | 1,00 |

- Les captures ne sont **pas consommées**, et celles déjà faites comptent : le jeu les enregistre déjà.
- Aucun hasard, aucun échec possible, aucun achat en Robux.
- Les monstres de tous les mondes restent utiles : une collection complète les met déjà au niveau du monde suivant.
- Les deux monstres exclusifs n'ont pas d'étoiles. Leur puissance dépend du meilleur monstre du joueur, elle suit donc
  toute seule.

**Durée visée** : l'équipe qui gagne la vague 120 coûte environ 45 millions de pièces à monter à 5 étoiles. À environ
1 million de pièces par heure d'exploration, cela fait de l'ordre de 45 heures, avec une première étoile en moins d'une heure
de pièces. Ces durées sont des estimations, à vérifier avec le simulateur d'économie.

## 2. Les paliers et le classement de l'Infini

### Ce que dit la simulation

Dans l'Infini, un niveau vaut une vague de Campagne, sans plafond. Niveau atteint en moyenne, sur 4 parties simulées :

| Équipe | Sans étoiles | Dégâts +50 % | 5 étoiles (+100 %) |
|---|---|---|---|
| Celle qui gagne la vague 120 | 115 | 119 | 118 |
| 6 Secret et 2 Mythique, niveau 10 | 128 | 133 | 136 |
| La meilleure possible aujourd'hui | 144 | 145 | 153 |

Les parties durent toujours de 5 à 11 minutes, car le niveau de départ suit la puissance de l'équipe. L'Ascension fait donc
progresser le record (+3 à +9 niveaux) sans rendre personne invincible. L'écart de 118 à 119 vient du faible nombre de
parties simulées.

### Paliers, une seule fois chacun

| Niveau | Récompense proposée | Pour qui |
|---|---|---|
| 25 | Titre « Survivor » | joueur en milieu de Campagne |
| 50 | Bannière de base | milieu de Campagne |
| 75 | Titre « Warden » | fin de Campagne |
| 100 | Décor de base animé | fin de Campagne |
| 120 | Titre « Chaos Walker » | premiers monstres au niveau 10 |
| 130 | Corde exclusive | équipe de Secret |
| 140 | Aura de base | équipe avec des étoiles |
| 150 | Titre et statue au nom du joueur sur sa base | les meilleurs, 5 étoiles |

Un palier est validé quand le joueur **bat un boss** à ce niveau ou plus haut. Sans cette règle, une équipe forte, qui
commence directement au niveau 128, recevrait les paliers sans combattre.

Les récompenses sont visuelles : ni Étoiles (la monnaie achetable en Robux), ni puissance.

### Classement de la semaine

- Meilleur niveau de la semaine, remis à zéro le lundi à 00:00 UTC, comme les quêtes hebdomadaires.
- Deux vues : mondial (100 premiers) et amis. Affichage au hub et dans la fenêtre Combat.
- Toutes les équipes comptent, y compris avec Astral-Nexus, le monstre à 1 500 Étoiles. Il s'obtient aussi sans payer : les
  succès donnent 725 Étoiles en tout, les quêtes et le calendrier de connexion environ 200 par semaine complète. Un joueur
  assidu l'a donc en 4 à 8 semaines.
- Récompense : un titre porté la semaine suivante pour les 100 premiers. Rien d'exclusif ni de définitif, pour ne pas punir
  ceux qui manquent une semaine.

## Étapes

| # | Étape | Terminé quand |
|---|---|---|
| 1 | Règles de l'Ascension et simulation (économie et Infini) | durées et niveaux conformes, tests automatiques verts |
| 2 | Ascension en jeu : serveur, sauvegarde, fenêtre du mécanicien | une étoile s'achète, se sauvegarde et augmente les dégâts |
| 3 | Visuels des étoiles, version légère pour mobile | lisibles sur téléphone, sans perte de fluidité |
| 4 | Paliers de l'Infini et leurs récompenses | chaque palier est versé une seule fois |
| 5 | Classement de la semaine | testé avec plusieurs joueurs et un changement de semaine |
| 6 | Quêtes et succès liés | le joueur est guidé vers l'Ascension après la vague 120 |

Chaque étape est testée et validée avant la suivante. Tout est décidé par le serveur : le joueur demande une étoile, le serveur
vérifie les trois conditions.

## Après la publication

- **Bestiaire des mutations** : 60 espèces × 6 mutations, soit 360 cases à remplir, avec une récompense par monde.
- **Raid de Titan** : un boss géant que tout le serveur capture ensemble au grappin. Première grosse mise à jour.
- **Mondes corrompus** : les six mondes en version difficile, avec les maps existantes.

Écartés pour l'instant : la renaissance qui remet tout à zéro (frustrante dans un jeu de collection) et les échanges entre
joueurs (arnaques, duplication, règles Roblox sur les objets payants).

## Décisions à prendre

1. **Le bonus de +20 % par étoile convient-il ?** Recommandation : oui, il se ressent sans casser l'Infini.
2. **Les noms** : Ascension, titres et récompenses sont provisoires.
