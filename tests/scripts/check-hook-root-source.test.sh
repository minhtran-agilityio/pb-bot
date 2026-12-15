#!/bin/bash
# Tests for scripts/check-hook-root-source.sh: a repo root derived from the script's own location is
# refused in every shell file the plugin ships (hooks, scripts, skill scripts), not only in hooks.
source "$(dirname "$0")/../lib.sh"

# tree <file-under-plugins/pd-bot> <line>: a copy of the lint in a temp tree holding one shell file.
tree() {
  local d; d=$(mktemp -d); _CLEANUP_DIRS+=("$d")
  mkdir -p "$d/scripts" "$d/plugins/pd-bot/$(dirname "$1")"
  cp "$ROOT/scripts/check-hook-root-source.sh" "$d/scripts/"
  printf '%s\n' "$2" > "$d/plugins/pd-bot/$1"
  echo "$d"
}
BAD='TOP=$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)'

for f in hooks/a.sh scripts/a.sh skills/pd-x/scripts/a.sh; do
  t "a root from the own location in $f fails"
  d=$(tree "$f" "$BAD"); out=$(bash "$d/scripts/check-hook-root-source.sh" 2>&1); rc=$?
  if [ "$rc" = 1 ] && printf '%s' "$out" | grep -q "$f"; then pass; else fail "rc=$rc out=$out"; fi
done

t "the runtime form (CLAUDE_PROJECT_DIR, plain rev-parse) passes"
d=$(tree scripts/a.sh 'REPO_DIR="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"')
bash "$d/scripts/check-hook-root-source.sh" >/dev/null 2>&1; rc=$?
if [ "$rc" = 0 ]; then pass; else fail "rc=$rc"; fi

t "the banned form inside a comment passes"
d=$(tree scripts/a.sh "# never: $BAD"); bash "$d/scripts/check-hook-root-source.sh" >/dev/null 2>&1; rc=$?
if [ "$rc" = 0 ]; then pass; else fail "rc=$rc"; fi

t "the repo itself passes"
bash "$ROOT/scripts/check-hook-root-source.sh" >/dev/null 2>&1; rc=$?
if [ "$rc" = 0 ]; then pass; else fail "rc=$rc"; fi

finish
