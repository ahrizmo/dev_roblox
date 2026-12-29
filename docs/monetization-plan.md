# Plan de monétisation : les 5 ventes de la sortie

Proposé le 22/12/2026, **à valider par le porteur du projet**. Rien n'est codé, sauf les Étoiles et les styles de corde.
Tous les prix sont des **propositions** à ajuster après la sortie, avec les vraies ventes.

## Règles
- Cosmétique ou confort seulement : aucune pièce, EXP, puissance, chance ou zone vendue en Robux.
  **Seule exception, décidée par le porteur le 26/12/2026** : le monstre payant Astral-Nexus (1 500 Étoiles, 150 % du meilleur monstre), puis une rotation de 7 monstres de ce type (28/12/2026).
  **Deuxième exception, le 27/12/2026** : Game Passes permanents x2 pièces et x2 EXP (`PassConfig`), créés à 299 et 199 R$.
- Les nouveautés se vendent en **achat direct**, sans hasard. Deux bannières se paient en Étoiles : l'Invocation étoilée et,
  depuis le 26/12/2026, l'œuf de familier (aussi gagné avec les captures).
- **Pas de bonus de pièces dans le VIP.** (Depuis le 26/12/2026, les pièces ne paient plus aucun œuf ; à revoir.) Roblox compte aussi les
  objets aléatoires payés *indirectement* en Robux : un bonus de pièces payant risquerait de les faire entrer dans ce cas.

## Vue d'ensemble
| # | Vente | Type Roblox | Prix proposé | État |
|---|---|---|---|---|
| 1 | Packs d'Étoiles | Developer Products | 49 / 249 / 499 / 999 R$ | codé, produits créés le 26/12/2026 |
| 2 | Skins de grappin (8) | achat en Étoiles | 120 à 950 ⭐ | codé, à valider |
| 3 | Effets de capture (5) | achat en Étoiles | 200 à 1 000 ⭐ | à faire |
| 4 | Pass VIP | Game Pass | 399 R$ | à faire |
| 5 | Serveurs privés | réglage de l'expérience | 100 R$ / mois | réglage seul |

## 1. Packs d'Étoiles
| Pack | Étoiles | Robux | Étoiles par Robux |
|---|---|---|---|
| Poignée | 100 | 49 | 2,04 |
| Bourse | 550 | 249 | 2,21 |
| Coffre | 1 200 | 499 | 2,40 |
| Trésor (nouveau) | 2 600 | 999 | 2,60 |

Nébuleuse, la corde la plus chère, coûte 800 ⭐ depuis le 26/12/2026 : le 3e pack suffit. Un vrai achat en Robux reste à tester dans le jeu publié.

## 2. Skins de grappin (codés le 26/12/2026, à valider)
Le porteur a demandé de vrais objets : les 5 recolorations prévues sont remplacées par **8 objets 3D animés**. Un skin s'applique à
**n'importe quel grappin équipé** : il remplace son modèle, jamais ses stats, et se combine avec le style de corde. Achat direct, sans hasard.

| Skin (nom provisoire) | Rareté | Animation | Prix |
|---|---|---|---|
| Débouche-monstre | Peu commun | yeux qui louchent, ventouse qui colle | 120 ⭐ |
| Parapluie de mi-saison | Rare | s'ouvre au lancer, tourne en tirant | 200 ⭐ |
| Canne du vieux pêcheur | Rare | lancer de canne, moulinet, plie en charge | 220 ⭐ |
| Aimant géant | Rare | éclairs entre les pôles | 220 ⭐ |
| Main à ressort | Épique | jaillit de sa boîte, attrape | 340 ⭐ |
| Poulpe de poche | Épique | six tentacules qui s'enroulent | 360 ⭐ |
| Gueule de dragonnet | Légendaire | bat des ailes, mord | 600 ⭐ |
| Yo-yo cosmique | Mythique | galaxie qui tourne, anneau en orbite | 950 ⭐ |

## 3. Effets de capture
Joués à la capture réussie, à la place de l'éclat normal, et **visibles par les autres joueurs**. Effets brefs, en cubes
(style voxel), avec moins de cubes en effets réduits.

| Effet (nom provisoire) | Rareté | Apparence | Prix |
|---|---|---|---|
| Confettis | Peu commun | gerbe multicolore | 200 ⭐ |
| Bulles | Peu commun | bulles qui montent | 200 ⭐ |
| Pétales | Rare | spirale de pétales | 400 ⭐ |
| Foudre | Épique | éclair et onde au sol | 600 ⭐ |
| Supernova | Légendaire | implosion, puis anneau d'étoiles | 1 000 ⭐ |

## 4. Pass VIP
- Titre « VIP » et nom doré au-dessus du joueur.
- Aura discrète, désactivable dans les Options.
- Style de corde, skin et effet de capture **VIP**, disponibles tant que le pass est possédé.
- Confort : 3 équipes de monstres enregistrées pour sa base (les joueurs gratuits en ont 1).

À ne pas faire : enregistrer ces avantages dans le profil. Depuis le 02/12/2026, les passes peuvent avoir un **essai
gratuit** ; il faut donc revérifier la possession (`UserOwnsGamePassAsync`) à chaque usage.

## 5. Serveurs privés
- Activables seulement quand le jeu est **public**, et incompatibles avec un accès payant au jeu.
- **Changer le prix annule tous les abonnements en cours** : bien le choisir dès le départ.
- Aucun bonus de gains. Seul effet à surveiller : moins de concurrence pour les monstres rares.

## Technique
- `CosmeticConfig` (pur, testé) : effets, avec prix, rareté et couleurs.
- `CosmeticService` : `RequestCosmeticBuy(kind, id)` et `RequestCosmeticEquip(kind, id)`. Mêmes contrôles que les styles :
  types, liste blanche, solde, possession, débit, attente de `PurchaseService.isPending`.
- `VipService` : possession du pass, attribut `IsVip` écrit par le serveur. Achat en jeu : `PromptGamePassPurchaseFinished`
  reçu côté serveur, puis possession revérifiée. Avantage VIP équipé sans pass = retiré au chargement.
- Profil (sans migration) : `grappleSkins`, `equippedSkin`, `captureEffects`, `equippedCaptureEffect`.
- Client : `Effects/CaptureFx`, onglets Skins / Effets / VIP dans la Boutique, avec aperçu 3D des skins.
- **Prix en Robux toujours lus auprès de Roblox** (`GetProductInfoAsync`), jamais écrits en dur : les prix régionaux
  peuvent baisser le prix jusqu'à 70 %.

## Étapes (chacune validée avant la suivante)
1. **Étoiles** : 4e pack, création des produits, achat de test.
2. **Skins de grappin** : fait (`SkinConfig`, `SkinService`), à valider.
3. **Effets de capture**, sur la même base.
4. **Pass VIP**, sans les équipes de monstres, puis les équipes à part.
5. **Serveurs privés** : à la publication (étape 11 de la feuille de route).

## Ce que le porteur doit faire (Creator Dashboard)
- Créer les 4 Developer Products et donner leurs ids.
- Créer le Game Pass VIP et donner son id.
- Activer les serveurs privés à la publication.

## Règles Roblox vérifiées le 22/12/2026
- [Passes](https://create.roblox.com/docs/production/monetization/passes)
- [Developer Products](https://create.roblox.com/docs/production/monetization/developer-products)
- [Serveurs privés](https://create.roblox.com/docs/production/monetization/private-servers)
- [Objets aléatoires payants](https://create.roblox.com/docs/production/monetization/randomized-virtual-items-policy)
- [Prix régionaux](https://create.roblox.com/docs/production/monetization/regional-pricing)

Non précisé par ces pages, à vérifier avant publication : la part reversée au créateur, et si un achat fait dans Studio
est débité.
