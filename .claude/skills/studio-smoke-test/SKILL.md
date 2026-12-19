---
name: studio-smoke-test
description: Test rapide de Hook Hunters dans Roblox Studio via le MCP Roblox Studio — lancer Play, vérifier le démarrage des services et contrôleurs, les erreurs de l'Output, le chargement du profil, les monstres et les zones, puis arrêter et rendre un rapport qui sépare ce qui a été vérifié automatiquement de ce qui reste à tester à la main. À utiliser quand l'utilisateur dit « teste dans Studio », « smoke test », « vérifie que le jeu démarre », ou après une modification avant de la lui faire valider.
---

# studio-smoke-test

But : attraper tôt les erreurs évidentes (script qui plante, remote manquant, profil non chargé) avant que le
porteur du projet teste lui-même. **Ce test ne remplace pas sa validation** : une étape de la feuille de route
ne passe « Validée » que quand il l'a testée et l'a dit (`CLAUDE.md`, section 1).

## Préparation

1. Charger les outils du MCP `Roblox_Studio` avec ToolSearch en un seul appel (au minimum : `list_roblox_studios`,
   `get_studio_state`, `start_stop_play`, `get_console_output`, `execute_luau`, `search_game_tree`,
   `script_read`, `inspect_instance`, `screen_capture`). Suivre aussi `list_roblox_skills` si la tâche touche un domaine couvert par un skill Roblox.
2. `list_roblox_studios` : choisir l'instance de la place du jeu (nom « test 1 » ou le fichier de place). Si
   plusieurs instances ou un doute : demander à l'utilisateur laquelle.
3. `get_studio_state` : la place doit être en mode **Edit** (pas déjà en Play).
4. **Rojo** doit être lancé (`rojo serve`) et connecté dans Studio, sinon Studio teste l'ancien code. Vérifier avec
   `search_game_tree` / `script_read` que `ServerScriptService.Server` contient bien le code actuel (par ex. un
   service récemment ajouté). Si ce n'est pas le cas : demander à l'utilisateur de connecter Rojo, ne rien modifier.
5. Ne jamais modifier la place (scripts, instances) ni la sauvegarder pendant ce test, sauf demande explicite.
   Attention : avec l'accès aux API, Studio utilise le vrai DataStore (`CLAUDE.md`, étape 10).

## Déroulé

1. `start_stop_play` pour lancer **Play** ; attendre quelques secondes (chargement du profil, apparition des monstres).
2. `get_console_output` et vérifier :
   - `[Server] N service(s) démarré(s)` avec N = nombre de `register(` dans `src/server/init.server.luau` ;
   - `[Client] N contrôleur(s) démarré(s)` avec N = nombre de `register(` dans `src/client/init.client.luau` ;
   - aucune ligne d'erreur (rouge, `Error`, `attempt to index nil`, `assert` d'un service) ni avertissement nouveau ;
   - les chances d'apparition des monstres affichées au démarrage.
3. Avec `execute_luau` (lecture seule, côté serveur) contrôler :
   - le joueur a les attributs `DataLoaded = true`, `Coins` (nombre), `EquippedGrapple` (id connu) et `InLobby` ;
   - le dossier `ReplicatedStorage.Remotes` contient tous les noms de `src/shared/Remotes.luau` ;
   - des modèles tagués `Monster` existent dans chaque zone débloquée (`CollectionService:GetTagged("Monster")`,
     attribut `ZoneId`) ;
   - si le test porte sur une fonctionnalité précise : son état attendu (attribut, instance, valeur de config).
4. Si une capture d'écran aide (interface, décor) : `screen_capture`.
5. `start_stop_play` pour **arrêter**, puis `get_studio_state` pour vérifier le retour en mode Edit.

## Rapport

```
Smoke test Studio — <date>, branche <branche>
Vérifié automatiquement :
- [OK/ÉCHEC] démarrage serveur (N services) / client (N contrôleurs)
- [OK/ÉCHEC] Output sans erreur (citer chaque erreur : script, ligne, message)
- [OK/ÉCHEC] profil chargé, attributs, remotes, monstres par zone
- <contrôles propres à la fonctionnalité>
À tester à la main par le porteur du projet :
- <gestes réels : viser, tirer, mini-jeu, QTE, tactile / manette, 2 joueurs avec Start, etc.>
```

En cas d'erreur : donner la cause trouvée dans le code, proposer la correction, et ne pas la présenter comme
corrigée avant un nouveau smoke test. Ne jamais écrire « testé et validé » dans `CLAUDE.md` à partir de ce test seul.
