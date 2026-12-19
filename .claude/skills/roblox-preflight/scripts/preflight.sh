#!/usr/bin/env bash
# Vérifications avant commit (section 5 de CLAUDE.md), à lancer depuis la racine du dépôt :
#   bash .claude/skills/roblox-preflight/scripts/preflight.sh [--fix] [--fetch-types]
#
#   --fix          applique StyLua au lieu de seulement vérifier le formatage
#   --fetch-types  télécharge les types de l'API Roblox pour luau-lsp (une seule fois, hors du dépôt)
#
# Code de sortie : 0 si tout passe, 1 sinon. Chaque étape est lancée même si une précédente échoue.

set -u

FIX=0
FETCH=0
for arg in "$@"; do
	case "$arg" in
		--fix) FIX=1 ;;
		--fetch-types) FETCH=1 ;;
		*) echo "Option inconnue : $arg" >&2; exit 2 ;;
	esac
done

if [ ! -f default.project.json ]; then
	echo "À lancer depuis la racine du dépôt (default.project.json introuvable)." >&2
	exit 2
fi

# Outils installés par Rokit (rokit install) : on les ajoute au PATH s'ils n'y sont pas.
if [ -d "$HOME/.rokit/bin" ]; then
	PATH="$HOME/.rokit/bin:$PATH"
fi

# Types de l'API Roblox, publiés dans le dépôt officiel de luau-lsp. Gardés hors du dépôt (cache utilisateur).
TYPES_URL="https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.None.d.luau"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/luau-lsp"
TYPES_FILE="$CACHE_DIR/globalTypes.None.d.luau"

declare -a NAMES=()
declare -a RESULTS=()
FAILED=0
LOG_DIR="$(mktemp -d)"

run_step() {
	local name="$1"
	shift
	local log="$LOG_DIR/${#NAMES[@]}.log"
	echo "==> $name"
	if "$@" >"$log" 2>&1; then
		NAMES+=("$name")
		RESULTS+=("OK")
	else
		NAMES+=("$name")
		RESULTS+=("ÉCHEC")
		FAILED=1
		# Les 40 dernières lignes suffisent en général à voir les fichiers en cause.
		tail -n 40 "$log"
	fi
}

skip_step() {
	NAMES+=("$1")
	RESULTS+=("IGNORÉ ($2)")
}

if [ "$FIX" -eq 1 ]; then
	run_step "StyLua (formatage appliqué)" stylua src tests
else
	run_step "StyLua (vérification)" stylua --check src tests
fi

run_step "Selene (lint)" selene src
run_step "Tests Lune" lune run tests/run
run_step "Sourcemap Rojo" rojo sourcemap default.project.json -o sourcemap.json

if [ ! -f "$TYPES_FILE" ] && [ "$FETCH" -eq 1 ]; then
	mkdir -p "$CACHE_DIR"
	echo "==> Téléchargement des types Roblox vers $TYPES_FILE"
	if ! curl -sSfL -o "$TYPES_FILE" "$TYPES_URL"; then
		rm -f "$TYPES_FILE"
		echo "Téléchargement impossible." >&2
	fi
fi

if [ -f "$TYPES_FILE" ]; then
	run_step "luau-lsp (types)" luau-lsp analyze --platform=roblox --definitions="$TYPES_FILE" \
		--sourcemap=sourcemap.json src
else
	skip_step "luau-lsp (types)" "relancer avec --fetch-types"
fi

rm -rf "$LOG_DIR"

echo
echo "Résumé :"
for i in "${!NAMES[@]}"; do
	printf "  %-28s %s\n" "${NAMES[$i]}" "${RESULTS[$i]}"
done

exit "$FAILED"
