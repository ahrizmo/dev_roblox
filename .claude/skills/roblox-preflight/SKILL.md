---
name: roblox-preflight
description: Lance toutes les vérifications avant commit du projet Roblox (StyLua, Selene, tests Lune, sourcemap Rojo, luau-lsp avec les types de l'API Roblox) et résume les erreurs. À utiliser avant chaque commit, avant d'ouvrir une PR, ou quand l'utilisateur dit « vérifie », « lance les checks », « preflight », « est-ce que la CI va passer ».
---

# roblox-preflight

Exécute les vérifications de la section 5 de `CLAUDE.md` d'un seul coup, avec un résumé lisible.
La CI (`.github/workflows/ci.yml`) lance StyLua, Selene, `rojo build` et Lune ; ce script ajoute **luau-lsp**
(vérification des types), que la CI ne fait pas encore.

## Lancer

Depuis la racine du dépôt, avec l'outil Bash :

```bash
bash .claude/skills/roblox-preflight/scripts/preflight.sh
```

Options :
- `--fix` : applique StyLua (formatage) au lieu de seulement vérifier. À utiliser quand seul le formatage échoue.
- `--fetch-types` : télécharge une fois `globalTypes.None.d.luau` (dépôt officiel `JohnnyMorganz/luau-lsp`) dans
  `~/.cache/luau-lsp/`, hors du dépôt. **Demander l'accord de l'utilisateur avant le premier téléchargement.**
  Sans ce fichier, l'étape luau-lsp est marquée « IGNORÉ ».

Les outils viennent de Rokit (`~/.rokit/bin`, ajouté au PATH par le script). Outil manquant : `rokit install`.

## Lire le résultat

- Code de sortie 0 = tout passe ; 1 = au moins une étape a échoué (les 40 dernières lignes de chaque échec
  sont affichées).
- **StyLua** échoue : relancer avec `--fix`, puis relire le diff.
- **Selene** : corriger le code, ne pas désactiver la règle sans l'accord de l'utilisateur.
- **Lune** : un test de probabilité ou de sauvegarde a cassé. Voir le skill `rng-odds-change` si les poids ou le
  pity ont changé. Ne jamais modifier un test pour le faire passer sans expliquer pourquoi.
- **luau-lsp** : erreurs de type en mode strict. Les corriger dans le code (types précis, `::` seulement en dernier
  recours, commenté).

## Rapport à l'utilisateur

Recopier le tableau « Résumé » du script, puis pour chaque échec : fichier, ligne, cause, correction faite ou
proposée. Ne pas annoncer « prêt à committer » tant qu'une étape est en échec ou ignorée sans le dire.
Ces vérifications ne remplacent pas un test dans Studio (voir `studio-smoke-test`).
