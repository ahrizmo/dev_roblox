# CLAUDE.md — dev_roblox

Document de référence pour toutes les sessions de développement de ce jeu Roblox.
**À tenir à jour** dès que l'architecture, les outils ou les conventions changent.

Langue de travail : **français** (code et identifiants en anglais, commentaires en français).

---

## 1. Présentation du jeu

> **À définir avec le porteur du projet.** Aucune mécanique n'est encore décidée.
> Ne développer aucune fonctionnalité de gameplay sans validation explicite.

Points à fixer (puis à consigner ici) :
- Genre, univers, objectif du joueur, boucle de jeu principale.
- Solo / multijoueur, taille des serveurs.
- Progression (niveaux, monnaie, inventaire…) et ce qui doit être sauvegardé.
- Interface principale, plateformes visées (PC, mobile, console).
- Monétisation éventuelle (Game Passes, Developer Products).

### Fonctionnalités validées
_(vide pour l'instant — lister ici chaque fonctionnalité une fois validée, avec son état)_

---

## 2. État actuel du repository

- Remote : `https://github.com/ahrizmo/dev_roblox` (branche par défaut `main`).
- Historique avant mise en place : uniquement un `README.md` (4 commits, branche `test` fusionnée via la PR #1).
- Mise en place de l'environnement : branche `chore/project-setup` (structure Rojo, outils, ce fichier).
- Aucun code de gameplay. Les scripts `init.*.luau` ne font qu'afficher un message de démarrage.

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
| VS Code | — | Éditeur (extensions recommandées dans `.vscode/extensions.json`) |
| Git + GitHub CLI | — | Versionnement |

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
└── src/
    ├── server/             # -> ServerScriptService.Server
    │   └── init.server.luau
    ├── client/             # -> StarterPlayer.StarterPlayerScripts.Client
    │   └── init.client.luau
    └── shared/             # -> ReplicatedStorage.Shared
        └── Constants.luau
```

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

### Organisation cible (à créer au fur et à mesure)
```
src/server/Services/     # Un ModuleScript par système serveur (DataService, CombatService…)
src/client/Controllers/  # Un ModuleScript par système client (UIController, InputController…)
src/client/UI/           # Construction / logique de l'interface
src/shared/Modules/      # Utilitaires purs partagés
src/shared/Remotes.luau  # Déclaration centralisée des RemoteEvents / RemoteFunctions
src/shared/Types.luau    # Types Luau partagés
```
Chaque point d'entrée (`init.server.luau`, `init.client.luau`) charge ses modules puis appelle leur `init()` puis leur `start()`. Un seul `Script` serveur et un seul `LocalScript` client : tout le reste est en ModuleScripts.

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
stylua src
selene src
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json src
```
- `luau-lsp analyze` en ligne de commande ne télécharge pas les types Roblox : il vérifie la syntaxe et le mode strict, mais pas l'API Roblox. L'extension VS Code, elle, charge ces types automatiquement : se fier à l'onglet « Problèmes ».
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
- Ne pas versionner : fichiers de place générés, `sourcemap.json`, dossiers Wally, secrets.

---

## 14. Débogage et tests

- **Output** de Studio : les messages sont préfixés par leur contexte (`[Server]`, `[Client]`, `[NomDuService]`).
- **Start** avec 2+ joueurs pour tester tout ce qui est réseau / réplication.
- Tester côté serveur les cas abusifs : arguments invalides, appels répétés, joueur qui quitte en pleine action.
- Developer Console (F9) pour les erreurs côté client en jeu publié.
- Tests automatisés : pas encore mis en place. Option à étudier si la logique pure grossit (ex. TestEZ / Jest-Lua avec run-in-roblox).
- Toujours signaler une erreur avec sa cause ; ne jamais déclarer une fonctionnalité testée sans l'avoir réellement exécutée.

---

## 15. Méthodologie de collaboration

- Analyser le code existant avant de le modifier ; modifications minimales et ciblées.
- Le porteur du projet définit les besoins ; l'assistant propose et réalise la partie technique.
- En cas d'ambiguïté ou de choix technique important : poser la question, présenter les options avec leurs avantages et inconvénients.
- Valider chaque fonctionnalité avant de passer à la suivante.
- Mettre à jour ce fichier quand l'architecture ou les conventions évoluent.
