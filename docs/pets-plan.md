# Familiers : pisteur et lien d'affection

Conception proposée le 22/12/2026, choisie par le porteur et **codée le 26/12/2026** (flair, lien, six modèles, ouverture sans les
montures) ; **à valider en jeu par le porteur**. Les valeurs sont des points de départ, à régler en jeu.

## Principe
Chaque familier a trois éléments :
1. **son bonus** actuel sur les captures (inchangé, `PetConfig.bonus`) ;
2. **son flair** : il signale un type de monstre proche et montre la direction ;
3. **son lien** : niveaux 1 à 10, gagnés en chassant avec lui.

Le flair ne change **aucune chance d'apparition** : il aide à trouver un monstre déjà présent. La difficulté de capture et le
champ de bataille ne changent pas non plus.

## Les 6 familiers

| Familier | Rareté | Bonus (inchangé) | Flair | Portée niv. 1 → 10 |
|---|---|---|---|---|
| 🌱 Brindillou | Peu commun | +3 % pièces | **Curieux** : espèces jamais capturées ; sinon, les Épiques | 100 → 145 |
| 💧 Gouttelin | Rare | +5 % EXP | **Sensible** : toutes les mutations | 110 → 155 |
| 🌙 Ambrelune | Épique | +8 % pièces | **Traqueur** : Légendaires | 120 → 165 |
| 💎 Cristalou | Légendaire | +11 % EXP | **Chercheur** : mutations Spectral et Prismatique, lieux secrets non trouvés | 130 → 175 |
| 🔮 Nocturnin | Mythique | +15 % pièces | **Oracle** : Mythiques et Secrets | 140 → 185 |
| 🌞 Solarion | Divin | +20 % EXP | **Souverain** : Légendaires, Mythiques, Secrets, Spectral et Prismatique | 150 → 195 |

- Portée en studs, +5 par niveau de lien.
- Solarion est le plus large, mais il ne sent ni les nouvelles espèces, ni les mutations courantes, ni les lieux secrets :
  Brindillou, Gouttelin et Cristalou restent utiles.
- Un seul familier actif, comme aujourd'hui.

**Fréquence attendue** (monstres concernés présents en même temps = nombre max de l'île × chance d'apparition) :

| Cible | Clairière (16) | Arbre-mère (12) |
|---|---|---|
| Mutation, toutes | 2,1 | 1,6 |
| Épique | 1,0 | 2,8 |
| Légendaire | 0,4 | 2,0 |
| Spectral ou Prismatique | 0,2 | 0,2 |
| Mythique | 0,07 | 0,8 |
| Secret | 0,008 | 0,12 |

À surveiller : à l'Arbre-mère, Ambrelune et Solarion auront presque toujours une cible. C'est cohérent avec une île avancée,
mais le signal doit rester discret.

## Ce que voit le joueur
1. **Détection** : le familier sursaute, petit cri, bulle avec l'icône de la cible (couleur de la rareté ou de la mutation).
2. **Guidage** : il se place devant le joueur, du côté de la cible, et regarde vers elle.
   Trois intensités selon la distance restante : calme, agité, très agité.
3. **Arrivée** : à moins de 35 studs, il fait un tour sur lui-même et reprend sa place. Au joueur de viser.

- Aucune flèche ni distance chiffrée : on suit le familier, pas l'interface.
- Une seule cible à la fois : la plus rare, puis la plus proche. Il la garde jusqu'à sa disparition ou sa sortie de portée
  (portée + 20 studs, pour éviter les hésitations).
- Un cri au plus toutes les 8 s, et un seul par cible.
- Silence dans le hub, sur un parcours, pendant une capture et pendant une partie de Campagne ou d'Infini.
- Cibles ignorées : monstre déjà accroché, monstre d'une île ou d'une zone verrouillée pour ce joueur.
- Option « Signaux du familier » dans le menu Options. Effets réduits : bulle et orientation seulement.

## Lien d'affection

**Gains**, pour le familier actif : +1 par capture réussie, +2 de plus si c'était la cible qu'il signalait.
Un doublon à l'Invocation donne +10 au familier concerné.

| Niveau | Points au total | Récompense (en plus de +5 studs de portée) |
|---|---|---|
| 2 | 5 | Il réagit aux captures (petit saut, cœurs) |
| 3 | 15 | – |
| 4 | 30 | Pirouette après une capture parfaite |
| 5 | 55 | – |
| 6 | 90 | Aura légère à sa couleur |
| 7 | 135 | – |
| 8 | 195 | Traînée quand il se déplace |
| 9 | 270 | – |
| 10 | 360 | Apparence « éveillée » (teinte et éclat uniques) |

- À ~60 captures par heure : niveau 4 en 30 min au plus, niveau 10 en 6 h au plus avec le même familier.
- Uniquement par doublons, le niveau 10 de Brindillou (45 % des tirages) coûterait ~21 600 pièces : jouer reste le plus simple.
- Le lien ne baisse jamais. Aucune faim, aucune pénalité d'absence, aucun achat en Robux.

## Réalisation technique

**Le serveur choisit la cible.** La map utilise le streaming : un client ne connaît pas toujours les monstres lointains.

| Fichier | Changement |
|---|---|
| `Config/PetConfig` | `sense` (type de flair, portée) par familier ; seuils et récompenses du lien |
| `Modules/PetLogic` (pur) | `matches(pet, cible, collection)`, `pickTarget`, `bondLevel(points)`, `senseRange` |
| `Services/PetSenseService` (nouveau) | 1 fois/s par joueur : choisit la cible et prévient ce joueur seulement |
| `Services/MonsterService` | liste en lecture seule des monstres présents |
| `Services/PetService` | points de lien (captures, doublons), attribut `PetBondLevel` |
| `Remotes` | `PetSense` (serveur → client) : position, icône, couleur, ou « plus rien » |
| `Controllers/PetController` | guidage, bulle, réactions, récompenses visuelles |
| `UI/PetsPanel` | flair, portée, barre de lien et prochaine récompense |
| `SettingsConfig`, `SoundConfig` | option « Signaux du familier » ; un cri de détection |

- Sauvegarde : champ `petBonds` (familier → points), valeur par défaut vide, sans migration.
- Sécurité : **aucun nouveau remote client → serveur**. Points et cible sont calculés par le serveur.
- Coût : quelques dizaines de monstres parcourus par joueur et par seconde, négligeable.
- Tests Lune : chaque flair, priorité des cibles, seuils de lien, portée, familier inconnu ou non possédé.

## Étapes
1. **Flair** : règles, service, guidage avec les cubes provisoires, menu Test « Donner tous les familiers ».
2. **Lien** : points, sauvegarde, barre dans la fenêtre, récompenses visuelles.
3. **Modèles 3D** des 6 familiers (style voxel, planches du porteur), puis cris.
4. **Ouverture** : retirer Compagnons et Invocation de `FeatureConfig.WIP_MENUS`. Ces menus contiennent aussi les montures :
   il faut leurs modèles, ou les masquer.

## À trancher par le porteur
- Le flair de chaque familier et les noms, encore provisoires.
- Premier familier : **tranché le 26/12/2026**, œuf gagné avec les captures ou payé en Étoiles (plus de tirage du jour ni de pièces).
- Le premier familier : par l'Invocation comme aujourd'hui, ou **Brindillou offert dans le tutoriel** (recommandé : son flair
  « espèces jamais capturées » guide bien un débutant).
