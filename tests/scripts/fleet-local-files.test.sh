#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-local-files.sh: each case uses throwaway folders.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-local-files.sh"

if ! command -v jq >/dev/null 2>&1; then
  t "fleet-local-files tests (need jq)"; skip "jq is not installed; install jq to run these cases"
  finish
fi

# pair <json>: a source checkout whose pd-bot.json holds <json>, plus an empty destination.
pair() {
  SRC=$(mktemp -d); DST=$(mktemp -d); _CLEANUP_DIRS+=("$SRC" "$DST")
  mkdir -p "$SRC/.claude/agents"
  printf '%s' "$1" > "$SRC/.claude/pd-bot.json"
  printf 'local notes\n' > "$SRC/CLAUDE.local.md"
  printf 'ui requests\n' > "$SRC/.claude/ui-requests.md"
  printf 'designer\n' > "$SRC/.claude/agents/ui-designer.md"
}
run() { OUT=$(bash "$SCRIPT" "$@" 2>&1); RC=$?; }

t "copies each file to its exact path and creates parent folders"
pair '{"localFiles":["CLAUDE.local.md",".claude/ui-requests.md",".claude/agents/ui-designer.md"]}'
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 0 ] && cmp -s "$SRC/CLAUDE.local.md" "$DST/CLAUDE.local.md" \
   && cmp -s "$SRC/.claude/agents/ui-designer.md" "$DST/.claude/agents/ui-designer.md" \
   && [ -f "$DST/.claude/ui-requests.md" ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "a second run overwrites a stale copy at the same path"
printf 'stale\n' > "$DST/CLAUDE.local.md"
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 0 ] && cmp -s "$SRC/CLAUDE.local.md" "$DST/CLAUDE.local.md"; then pass
else fail "rc=$RC out=$OUT"; fi

t "a target that is a directory is an error and nothing is nested inside it"
pair '{"localFiles":["CLAUDE.local.md"]}'
mkdir -p "$DST/CLAUDE.local.md"
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && [ ! -e "$DST/CLAUDE.local.md/CLAUDE.local.md" ] && printf '%s' "$OUT" | grep -q 'is a directory'; then pass
else fail "rc=$RC out=$OUT nested=$(ls "$DST/CLAUDE.local.md")"; fi

t "a target that is a symlink to a file is an error and the file it points to is untouched"
pair '{"localFiles":["CLAUDE.local.md"]}'
printf 'outside\n' > "$DST/outside.txt"; ln -s "$DST/outside.txt" "$DST/CLAUDE.local.md"
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && [ "$(cat "$DST/outside.txt")" = outside ] && printf '%s' "$OUT" | grep -q symlink; then pass
else fail "rc=$RC out=$OUT"; fi

t "a target that is a symlink to a directory is an error too"
pair '{"localFiles":["CLAUDE.local.md"]}'
mkdir -p "$DST/real"; ln -s "$DST/real" "$DST/CLAUDE.local.md"
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && [ -z "$(ls "$DST/real")" ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "one bad file does not stop the others; the exit code is 1"
pair '{"localFiles":["CLAUDE.local.md",".claude/ui-requests.md"]}'
mkdir -p "$DST/CLAUDE.local.md"
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && cmp -s "$SRC/.claude/ui-requests.md" "$DST/.claude/ui-requests.md"; then pass
else fail "rc=$RC out=$OUT"; fi

t "a missing source is an error"
pair '{"localFiles":["nope.md"]}'
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && printf '%s' "$OUT" | grep -q 'not a regular file'; then pass
else fail "rc=$RC out=$OUT"; fi

t "an absolute path or a .. path is refused"
pair '{"localFiles":["/etc/hosts","../x.md","a/../../x.md"]}'
run --from "$SRC" --to "$DST"
if [ "$RC" -eq 1 ] && [ "$(printf '%s\n' "$OUT" | grep -c 'repo-relative')" -eq 3 ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "no key, an empty list or no pd-bot.json is a no-op with exit 0"
pair '{"orchestrator":"off"}'; run --from "$SRC" --to "$DST"; r1=$RC
pair '{"localFiles":[]}'; run --from "$SRC" --to "$DST"; r2=$RC
pair '{}'; rm "$SRC/.claude/pd-bot.json"; run --from "$SRC" --to "$DST"; r3=$RC
if [ "$r1$r2$r3" = "000" ] && [ -z "$(ls -A "$DST")" ]; then pass
else fail "rcs=$r1$r2$r3"; fi

t "localFiles that is not an array is an error"
pair '{"localFiles":"CLAUDE.local.md"}'
run --from "$SRC" --to "$DST"
assert_rc 1

t "--check passes when every file is present and fails on a missing file or a directory"
pair '{"localFiles":["CLAUDE.local.md",".claude/ui-requests.md"]}'
run --from "$SRC" --to "$DST"
run --from "$SRC" --check "$DST"; ok=$RC
rm "$DST/.claude/ui-requests.md"; run --from "$SRC" --check "$DST"; miss=$RC; missout=$OUT
rm "$DST/CLAUDE.local.md"; mkdir "$DST/CLAUDE.local.md"; run --from "$SRC" --check "$DST"; dir=$RC
if [ "$ok" -eq 0 ] && [ "$miss" -eq 1 ] && [ "$dir" -eq 1 ] && printf '%s' "$missout" | grep -q 'ui-requests.md: missing'; then pass
else fail "ok=$ok miss=$miss dir=$dir out=$missout"; fi

t "usage errors exit 2"
run --bogus x
assert_rc 2

finish
