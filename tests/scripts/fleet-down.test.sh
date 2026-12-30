#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-down.sh, with a fake podbay-dev on PATH and a throwaway HOME.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-down.sh"
if ! command -v jq >/dev/null 2>&1; then
  t "fleet-down tests (need jq)"; skip "jq is not installed; install jq to run these cases"
  finish
fi

# world: checkout CO of shop/src-04 with fleet settings, specs, a transcript and the running session n-1
world() {
  W=$(cd "$(mktemp -d)" && pwd -P)/"a b"; mkdir -p "$W/bin"; _CLEANUP_DIRS+=("${W%/a b}")
  CO="$W/shop/src-04/web app"; DEST="$W/shop/src/specs/fleet/r1/T1"; RUN="$W/shop/src/runs/r1"
  mkdir -p "$CO/.claude" "$CO/specs/r1-T1/pic s" "$W/shop/src/web app"; git -C "$CO" init -q
  printf '.claude/settings.local.json\n/specs/\n' > "$CO/.gitignore"
  echo notes > "$CO/specs/r1-T1/notes.md"; echo png > "$CO/specs/r1-T1/pic s/one.png"
  bash "$ROOT/plugins/pd-bot/scripts/fleet-settings.sh" --checkout "$CO" --role worker --model m --mode auto >/dev/null
  P="$W/.claude/projects/$(printf %s "$CO" | sed 's/[^a-zA-Z0-9]/-/g')"; mkdir -p "$P"
  echo '{"type":"assistant","timestamp":"2026-01-02T00:00:00Z","message":{"id":"a","model":"m","usage":{"input_tokens":1}}}' > "$P/s1.jsonl"
  : > "$W/calls"; session n-1 "$CO"
  cat > "$W/bin/podbay-dev" <<'FAKE'
#!/bin/bash
W=$(cd "$(dirname "$0")/.." && pwd)
line=$1; for a in "${@:2}"; do line="$line|$a"; done; echo "$line" >> "$W/calls"
# What the earlier steps left behind at the time of the call.
[ "$1" != ws-rm ] || { [ ! -e "$W/shop/src-04/web app/.claude/settings.local.json" ] && echo restored; ls "$W/shop/src/runs/r1"; } > "$W/at-rm" 2>/dev/null
if [ "$1" = "$(cat "$W/fail" 2>/dev/null)" ]; then echo "podbay: $1 says no" >&2; exit 1; fi
[ "$1" != "$(cat "$W/soft" 2>/dev/null)" ] || trap 'exit 1' EXIT # prints its answer and still fails
case "$1" in
  checkouts) for d in "$W"/shop/*/"web app"; do ws=${d%/*}
    jq -nc --arg p "$d" --arg w "${ws##*/}" '{project: "shop", repo: "web app", ws: $w, root: "projects", path: $p}'; done | jq -s . ;;
  ls) cat "$W/ls.json" ;;
  stop) [ ! -e "$W/late" ] || { d=$(cat "$W/late"); mkdir -p "$d" && echo late > "$d/late.md"; } # written until it stopped
    jq --arg n "$2" 'map(select(.name != $n))' "$W/ls.json" > "$W/ls.new"; mv "$W/ls.new" "$W/ls.json"; [ ! -e "$W/gone" ] ;;
  ws-rm) rm -rf "$W/shop/$3"; [ ! -e "$W/rm-late" ] || { echo "podbay: failed late" >&2; exit 1; } ;;
esac
FAKE
  chmod +x "$W/bin/podbay-dev"
}
session() { jq -n --arg n "$1" --arg d "$2" '[{name:$n,dir:$d}]' > "$W/ls.json"; } # the only running session
down() { # down <extra args>: sets ERR, RC, CALLS (state-changing calls)
  ERR=$(HOME="$W" PD_BOT_FLEET_WAIT=0 PATH="$W/bin:$PATH" bash "$SCRIPT" --name n-1 --checkout "$CO" "$@" 2>&1); RC=$?
  CALLS=$(grep -vE '^(ls|checkouts)' "$W/calls" | tr '\n' ' ')
}
all() { down --run-dir "$RUN" --since 2026-01-01T00:00:00Z --save-specs "$DEST" --remove --project shop --ws src-04 "$@"; }
check() { if eval "$1"; then pass; else fail "rc=$RC calls=$CALLS err=$ERR"; fi; }

t "every step, in order: stop, restore, usage, specs, and ws-rm last"
world; cp -R "$CO/specs" "$W/specs-copy"; all
check '[ $RC = 0 ] && [ "$CALLS" = "stop|n-1 ws-rm|shop|src-04 " ] && [ "$(tr "\n" " " < "$W/at-rm")" = "restored usage " ] \
  && grep -q "^s1" "$RUN/usage" && diff -r "$W/specs-copy" "$DEST" >/dev/null && [ ! -e "$W/shop/src-04" ]'

t "only stop and restore without the other options"
world; down
check '[ $RC = 0 ] && [ "$CALLS" = "stop|n-1 " ] && [ ! -e "$CO/.claude/settings.local.json" ] && [ ! -e "$RUN" ] && [ ! -e "$DEST" ]'

t "a session that is not running, or ends by itself during stop, is fine; a second call too"
world; echo '[]' > "$W/ls.json"; down; r1=$RC$CALLS; down; r1=$r1$RC$CALLS
world; : > "$W/gone"; down
check '[ "$r1" = 00 ] && [ $RC = 0 ] && [ "$CALLS" = "stop|n-1 " ] && [ ! -e "$CO/.claude/settings.local.json" ]'

t "a name that runs in another checkout is not stopped"
world; session n-1 "$W/shop/src/web app"; down; check '[ $RC = 2 ] && [ -z "$CALLS" ] && [ -e "$CO/.claude/settings.local.json" ]'

t "another session in the workspace: nothing is restored or removed"
world; session n-2 "$CO"; all; check '[ $RC = 1 ] && [ -z "$CALLS" ] && [ -e "$CO/.claude/settings.local.json" ] && [[ $ERR == *n-2* ]]'

t "a failing step stops the rest: no ws-rm, nothing deleted, the step is named"
bad=""
expect() { # expect <step> <calls>
  [ $RC = 1 ] && [ "$CALLS" = "$2" ] && [ -f "$CO/specs/r1-T1/notes.md" ] && [[ $ERR == *"step $1 failed"* ]] || bad="$bad [$1: rc=$RC $CALLS $ERR]"
}
world; echo stop > "$W/fail"; all; expect stop 'stop|n-1 '; [ -e "$CO/.claude/settings.local.json" ] || bad="$bad [restored]"
world; echo ls > "$W/fail"; all; expect 'list sessions' ''
world; echo broken > "$CO/.claude/settings.local.json"; all; expect restore 'stop|n-1 '; [ ! -e "$RUN" ] || bad="$bad [usage ran]"
world; rm "$P/s1.jsonl"; all; expect usage 'stop|n-1 '; [ ! -e "$DEST" ] || bad="$bad [specs ran]"
world; mkdir -p "$DEST/r1-T1"; echo other > "$DEST/r1-T1/notes.md"; all; expect save-specs 'stop|n-1 '
[ "$(cat "$DEST/r1-T1/notes.md")" = other ] && [ ! -e "$DEST/r1-T1/pic s" ] || bad="$bad [overwritten or half copied]"
world; ln -s /etc/hosts "$CO/specs/l"; all; expect save-specs 'stop|n-1 '
world; DEST="$W/shop/src-04/keep"; all; expect save-specs 'stop|n-1 '
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "specs saved before with the same content, or no specs/, is fine"
world; mkdir -p "$DEST"; cp -R "$CO/specs/." "$DEST/"; down --save-specs "$DEST"; r1=$RC; rm -r "$CO/specs"; down --save-specs "$DEST"
check '[ "$r1" = 0 ] && [ $RC = 0 ] && [ -f "$DEST/r1-T1/notes.md" ]'

t "ws-rm refuses: exit 3, Pod Bay's reason, the workspace stays, no --force"
world; echo ws-rm > "$W/fail"; all
check '[ $RC = 3 ] && [ -d "$CO" ] && [ "$CALLS" = "stop|n-1 ws-rm|shop|src-04 " ] && [[ $ERR == *"podbay: ws-rm says no"* ]] && [ -s "$RUN/usage" ]'

t "--remove with files in specs/ and no word about them: exit 2 before the stop, with the count and both flags"
rm_only() { down --remove --project shop --ws src-04 "$@"; }
world; rm_only; r1=$RC$CALLS; e1=$ERR; rm_only --dry-run; r1=$r1$RC$CALLS; rm_only --discard-specs --save-specs "$DEST"
check '[ "$r1" = 22 ] && [ $RC = 2 ] && [ -z "$CALLS" ] && [ -e "$CO/.claude/settings.local.json" ] \
  && [[ $e1 == *"2 file"*"$CO/specs"* && $e1 == *--save-specs* && $e1 == *--discard-specs* ]]'

t "the spelling of --checkout does not matter: ., DIR/. and a symlink are refused like DIR, nothing stopped"
bad=""
refused() { [ $RC = 2 ] && [ -z "$CALLS" ] && [[ $ERR == *"file(s) in "*"$1"* ]] || bad="$bad [$2: rc=$RC $CALLS $ERR]"; }
for f in "" "--save-specs /nonexistent/none"; do
  # shellcheck disable=SC2086
  for c in . "DIR/." link; do
    world; REAL="$CO"; ln -s "$REAL" "$W/link"; what="web app/specs"
    if [ -n "$f" ]; then what=api/specs; mkdir -p "$W/shop/src-04/api/specs"; echo n > "$W/shop/src-04/api/specs/n.md"; fi
    case "$c" in DIR/.) CO="$REAL/." ;; link) CO="$W/link" ;; *) CO=. ;; esac
    cd "$REAL" || exit 1; rm_only $f; cd "$ROOT" || exit 1; refused "$what" "$c $f"
  done
done
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "Pod Bay lists the workspace through a symlink: its session is stopped, another one there blocks, ws-rm works"
world; mv "$W/shop" "$W/real"; ln -s "$W/real" "$W/shop"; REAL="$W/real/src-04/web app"; LISTED="$CO"; CO="$REAL"
session n-2 "$LISTED"; rm_only --discard-specs; r1=$RC$CALLS
session n-1 "$LISTED"; rm_only --discard-specs
check '[ "$r1" = 1 ] && [ $RC = 0 ] && [ "$CALLS" = "stop|n-1 ws-rm|shop|src-04 " ] && [ ! -e "$REAL" ]'

t "--discard-specs removes them; no specs/ or one with no file needs no flag"
world; rm_only --discard-specs; r1=$RC; [ ! -e "$CO" ] || r1=kept
world; rm -r "$CO/specs"; rm_only; r1=$r1$RC; world; rm -r "$CO/specs/r1-T1"; mkdir "$CO/specs/empty"; rm_only
check '[ "$r1" = 00 ] && [ $RC = 0 ] && [ ! -e "$CO" ]'

t "files in the specs/ of another checkout of the workspace: exit 2, it is named; --discard-specs accepts it"
world; for r in api .github; do mkdir -p "$W/shop/src-04/$r/specs/x"; echo n > "$W/shop/src-04/$r/specs/x/n.md"; done
all; r1=$RC$CALLS; e1=$ERR; down --save-specs "$DEST"; r1=$r1$RC; rm_only --discard-specs
check '[ "$r1" = 20 ] && [ $RC = 0 ] && [ ! -e "$W/shop/src-04" ] && [[ $e1 == *"without --remove"* && $e1 != *"--save-specs DIR"* ]] \
  && [[ $e1 == *src-04/api/specs* && $e1 == *src-04/.github/specs* ]]'

t "a file that appears in a specs/ after the checks and is not saved: exit 1, no ws-rm"
bad=""
kept() { [ $RC = 1 ] && [ "$CALLS" = "stop|n-1 " ] && [[ $ERR == *"$1"* ]] || bad="$bad [$1: rc=$RC $CALLS $ERR]"; }
world; rm -r "$CO/specs"; echo "$CO/specs" > "$W/late"; rm_only; kept "$CO/specs"
world; echo "$W/shop/src-04/api/specs" > "$W/late"; all; kept src-04/api/specs
world; printf '#!/bin/bash\nPATH=/usr/bin:/bin; cp "$@"; echo late > "%s/specs/r1-T1/late.md"\n' "$CO" > "$W/bin/cp"; chmod +x "$W/bin/cp"; all; kept late.md
world; echo "$CO/specs" > "$W/late"; all; [ $RC = 0 ] && [ -f "$DEST/late.md" ] || bad="$bad [written before the stop: rc=$RC $ERR]"
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "a Pod Bay list that fails after printing, or a session with no dir: nothing is stopped or removed"
bad=""; none() { [ $RC != 0 ] && [ -z "$CALLS" ] && [ -d "$CO" ] || bad="$bad [$1: rc=$RC $CALLS $ERR]"; }
world; echo '[]' > "$W/ls.json"; echo ls > "$W/soft"; all; none ls
world; echo checkouts > "$W/soft"; all; none checkouts
world; echo '[{"name":"n-1","dir":null}]' > "$W/ls.json"; down; none "named, null"
world; echo '[{"name":"n-1"}]' > "$W/ls.json"; down; none "named, missing"
world; jq '. + [{name: "n-9", dir: null}]' "$W/ls.json" > "$W/l"; mv "$W/l" "$W/ls.json"; all; none "other, --remove"
down; [ $RC = 0 ] || bad="$bad [other, no --remove: rc=$RC $ERR]"
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "ws-rm fails after the checkout is gone: exit 3 does not say it is kept"
world; : > "$W/rm-late"; all
check '[ $RC = 3 ] && [ ! -e "$CO" ] && [[ $ERR != *"is kept"* && $ERR == *"is gone"* ]]'

t "ws src, a checkout of another workspace, half an option pair: exit 2, nothing done"
world; bad=""
try() { down "$@"; [ $RC = 2 ] && [ -z "$CALLS" ] || bad="$bad [$*: rc=$RC $CALLS]"; }
try --remove --project shop --ws src; try --remove --project shop --ws src-05; try --remove --project other --ws src-04
try --remove; try --run-dir "$RUN"; try --since 2026-01-01T00:00:00Z; try --checkout "$W/none"; try --force; try --name
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "--dry-run prints the steps and changes nothing"
world; find "$W/shop" | sort > "$W/before"; all --dry-run
check '[ $RC = 0 ] && [ -z "$CALLS" ] && [ "$(find "$W/shop" | sort)" = "$(cat "$W/before")" ] && [[ $ERR == *stop*restore*usage*save-specs*ws-rm* ]]'

finish
