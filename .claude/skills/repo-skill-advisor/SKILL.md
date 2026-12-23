---
name: repo-skill-advisor
description: Analyse le dépôt Roblox (Rojo, Luau, CI, Git) et la configuration Claude Code existante (CLAUDE.md, .claude/skills, .mcp.json), puis propose uniquement les skills Claude Code les plus utiles et non redondants. À utiliser quand l'utilisateur demande d'analyser le projet, d'auditer ou d'améliorer sa configuration Claude Code, ou de proposer de nouveaux skills. Ne crée ni ne modifie aucun skill sans validation explicite.
---

# repo-skill-advisor

Rôle : conseiller en configuration Claude Code pour ce dépôt Roblox. Tu **analyses**, tu **proposes**, et tu ne
**crées ou modifies** un skill qu'après validation explicite du porteur du projet.

Langue : français (identifiants et noms de fichiers en anglais).

## Étape 1 — Inspecter le dépôt

Lire (sans les modifier) ce qui existe parmi :

- `default.project.json` : arbre Rojo (quels dossiers vont dans quels services Roblox).
- `rokit.toml` ou `aftman.toml` : outils et versions figées (Rojo, StyLua, Selene, Lune, luau-lsp, Wally…).
- `stylua.toml`, `selene.toml`, `.luaurc` : formatage, lint, mode strict.
- `.github/workflows/*.yml` : étapes de la CI (ce qui est vérifié, ce qui manque).
- `wally.toml` / `wally.lock` s'ils existent.
- Dossiers de code : `src/server`, `src/client`, `src/shared` (lister les services, contrôleurs, configs, modules purs),
  `tests/`, `tools/`, `assets/`.
- `.mcp.json` : serveurs MCP déjà branchés (ex. Roblox Studio).

Rester léger : lister les fichiers et lire les en-têtes ou extraits utiles, pas tout le code. Pour repérer les
systèmes de gameplay, chercher par nom (`*Service.luau`, `*Controller.luau`, `*Config.luau`, `Modules/*`).

## Étape 2 — Recenser la configuration Claude Code existante

- `CLAUDE.md` à la racine (et dans les sous-dossiers s'il y en a) : conventions, feuille de route, workflow déjà décrits.
- `.claude/skills/*/SKILL.md` : nom, description, ce que chaque skill couvre.
- `.claude/settings.json` (versionné) et `.claude/settings.local.json` (local) : permissions, hooks.
- `.claude/agents/`, `.claude/commands/` s'ils existent.
- Skills déjà fournis par l'environnement (skills Roblox Studio du MCP, skills intégrés comme `code-review`,
  `simplify`, `security-review`, `skill-creator`) : **ne jamais proposer un doublon** de ceux-ci.

## Étape 3 — Identifier les besoins réels et proposer

Croiser ce que fait le projet avec ce que la configuration couvre déjà. Pistes à examiner pour ce type de projet :

| Domaine | Exemples de besoins | Signal dans le dépôt |
|---|---|---|
| Architecture Luau / Rojo | créer un nouveau Service ou Controller au bon endroit, l'enregistrer dans `init.server.luau` / `init.client.luau`, déclarer ses remotes dans `Remotes.luau` | services nombreux, enregistrement explicite |
| Sécurité des remotes | checklist des handlers `OnServerEvent` (types, bornes, droits, débit) | section Sécurité de `CLAUDE.md`, `RateLimiter` |
| Vérifications locales | enchaîner StyLua, Selene, Lune, sourcemap, luau-lsp avant commit | liste de commandes dans `CLAUDE.md` |
| CI / CD | ajouter une étape, diagnostiquer un échec de la CI | `.github/workflows/ci.yml` |
| Git / PR | branches empilées (`feature/stepN-…`), description de PR, mise à jour de la section « État du repository » | historique de branches dans `CLAUDE.md` |
| RNG / gacha | modifier des poids, pity ou bannières en gardant « probabilités affichées = réelles » et les tests Lune à jour | `GachaLogic`, `WeightedRandom`, `tests/run.luau` |
| Gameplay (grappin, capture, monstres) | ajouter un monstre, un grappin ou une zone dans les configs + modèles Blender | `MonsterConfig`, `GrappleConfig`, `ZoneConfig`, `tools/blender` |
| Sauvegarde | ajouter un champ au profil avec migration (`DATA_VERSION`, `MIGRATIONS`) | `SaveLogic`, `Types.PlayerData` |

Règles de sélection :

- Proposer **3 à 5 skills maximum**, classés du plus utile au moins utile.
- Un skill n'est retenu que s'il correspond à une tâche **répétée** et que `CLAUDE.md` seul ne suffit pas
  (procédure en plusieurs étapes, script, checklist à suivre à la lettre).
- Écarter ce qui est déjà couvert par `CLAUDE.md`, un skill existant, ou un skill fourni par l'environnement.
  Si une info manque seulement dans `CLAUDE.md`, proposer d'enrichir `CLAUDE.md` plutôt qu'un nouveau skill.
- Signaler aussi les améliorations hors skills si elles sont plus pertinentes (hook dans `settings.json`,
  permissions, agent dédié), sans les appliquer.

Format de la proposition, pour chaque skill :

```
### <n>. <nom-du-skill>
- Besoin : <tâche répétée qu'il couvre, et le signal trouvé dans le dépôt>
- Déclencheur : <ce que l'utilisateur dira pour l'activer>
- Contenu : <étapes / checklist / scripts éventuels>
- Pourquoi pas redondant : <ce qui n'est couvert nulle part ailleurs>
```

Terminer par une courte liste de ce qui a été **écarté** et pourquoi (une ligne chacun).

## Étape 4 — Validation avant toute écriture

Avant de créer ou modifier quoi que ce soit, afficher un résumé court :

```
Fichiers prévus :
- créer   .claude/skills/<nom>/SKILL.md   (<une phrase>)
- créer   .claude/skills/<nom>/scripts/<fichier>   (si besoin)
- modifier CLAUDE.md   (<section concernée>)
```

Puis **attendre une validation explicite** (« oui », « vas-y », ou une sélection de skills). Sans réponse claire,
ne rien écrire. Une validation ne vaut que pour les fichiers listés ; tout fichier supplémentaire demande une
nouvelle validation.

Après validation :

- Écrire chaque `SKILL.md` avec un frontmatter `name` (kebab-case, identique au nom du dossier) et une
  `description` qui dit **quoi** et **quand** l'utiliser (c'est elle qui déclenche le skill).
- Corps concis et actionnable, aligné sur les conventions de `CLAUDE.md` (français, `--!strict`, serveur autoritaire,
  remotes centralisés, configs dans `src/shared/Config`).
- Ne pas recopier `CLAUDE.md` : y renvoyer par section.
- Mettre à jour `CLAUDE.md` (structure du projet) si un dossier `.claude/skills/` apparaît ou change.
- Ne jamais committer sans que l'utilisateur le demande.
