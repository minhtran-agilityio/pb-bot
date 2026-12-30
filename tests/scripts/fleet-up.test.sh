#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-up.sh, with a fake podbay-dev on PATH.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-up.sh"
if ! command -v jq >/dev/null 2>&1; then
  t "fleet-up tests (need jq)"; skip "jq is not installed; install jq to run these cases"
  finish
fi

repo() { # repo <dir>: a git checkout that ignores the local files
  mkdir -p "$1/.claude"; git -C "$1" init -q
  printf '.claude/settings.local.json\n/specs/\nCLAUDE.local.md\n' > "$1/.gitignore"
}
# world: a source checkout FROM, a workspace src-04 and the fake podbay-dev; all paths hold a space
world() {
  W=$(cd "$(mktemp -d)" && pwd -P)/"a b"; mkdir -p "$W/bin"; _CLEANUP_DIRS+=("${W%/a b}")
  FROM="$W/shop/src/web app"; OLD="$W/shop/src-04/web app"; NEW="$W/shop/src-07/web app"
  repo "$FROM"; repo "$OLD"; echo '[]' > "$W/ls.json"; : > "$W/calls"
  mkdir -p "$FROM/specs/r1-T1/pic s"; echo brief > "$FROM/specs/r1-T1/brief.md"; echo png > "$FROM/specs/r1-T1/pic s/one.png"
  cat > "$W/bin/podbay-dev" <<'FAKE'
#!/bin/bash
W=$(cd "$(dirname "$0")/.." && pwd)
line=$1; for a in "${@:2}"; do line="$line|$a"; done; echo "$line" >> "$W/calls"
if [ "$1" = "$(cat "$W/fail" 2>/dev/null)" ]; then echo "podbay: no $1 today" >&2; exit 1; fi
[ "$1" != "$(cat "$W/soft" 2>/dev/null)" ] || trap 'exit 1' EXIT # prints its answer and still fails
case "$1" in
  ws-new) d="$W/shop/src-07/web app"; mkdir -p "$d/.claude"; git -C "$d" init -q; cp "$W/shop/src/web app/.gitignore" "$d/"
    echo '{"ws": "src-07"}' ;;
  checkouts) for d in "$W"/shop/*/"web app"; do ws=${d%/*}
    jq -nc --arg p "$d" --arg w "${ws##*/}" '{project: "shop", repo: "web app", ws: $w, root: "projects", path: $p}'; done | jq -s . ;;
  ls) cat "$W/ls.json" ;;
  start) jq -nc --arg d "$W/shop/$5/web app" '[{name: "n-1", title: "Title 1", uuid: "u-1", created: 5, dir: $d}]' > "$W/ls.json"
    cp "$W/shop/$5/web app/.claude/settings.local.json" "$W/at-start.json"; echo '{"started": true}' ;;
esac
FAKE
  chmod +x "$W/bin/podbay-dev"
}
up() { # up <extra args>: sets OUT (stdout), ERR, RC, CALLS (state-changing calls)
  OUT=$(cd "$FROM" && PD_BOT_FLEET_WAIT=0 PATH="$W/bin:$PATH" bash "$SCRIPT" --project shop --repo "web app" --run r1 \
    --ticket T1 --role worker --model claude-x-1 --mode auto "$@" 2>"$W/err"); RC=$?
  ERR=$(cat "$W/err"); CALLS=$(grep -vE '^(ls|checkouts)' "$W/calls" | tr '\n' ' ')
}
check() { if eval "$1"; then pass; else fail "rc=$RC calls=$CALLS out=$OUT err=$ERR"; fi; }

t "a new workspace: exact call order, settings and brief there before start, one JSON line"
world; echo mine > "$FROM/CLAUDE.local.md"; echo '{"localFiles":["CLAUDE.local.md"]}' > "$FROM/.claude/pd-bot.json"
up --copy specs/r1-T1/ --effort high --label "Fix it"
want='ws-new|shop checkouts start|shop|web app|--ws|src-07|--trust ls describe|u-1|Fix it '
json=$(jq -nc --arg c "$NEW" '{ws:"src-07",checkout:$c,name:"n-1",title:"Title 1",uuid:"u-1",model:"claude-x-1",mode:"auto"}')
check '[ $RC = 0 ] && [ "$(tr "\n" " " < "$W/calls")" = "$want" ] && [ "$OUT" = "$json" ] \
  && [ "$(jq -r "[.model,.effortLevel,.env.PD_BOT_ROLE,.env.PD_BOT_TICKET,.env.PD_BOT_RUN]|join(\" \")" "$W/at-start.json")" = "claude-x-1 high worker T1 r1" ] \
  && cmp -s "$FROM/CLAUDE.local.md" "$NEW/CLAUDE.local.md" && diff -r "$FROM/specs" "$NEW/specs" >/dev/null \
  && [ ! -e "$NEW/.claude/pd-bot.json" ]'

t "--ws uses that workspace, a default label, --keep-connectors reaches the settings"
world; up --ws src-04 --keep-connectors --copy specs/r1-T1/brief.md --copy "specs/r1-T1/pic s"
check '[ $RC = 0 ] && [ "$CALLS" = "start|shop|web app|--ws|src-04|--trust describe|u-1|r1/T1 worker " ] \
  && jq -e "has(\"disableClaudeAiConnectors\") | not" "$OLD/.claude/settings.local.json" >/dev/null && [ -f "$OLD/specs/r1-T1/pic s/one.png" ]'

t "--resume starts the latest conversation; without --ws it is a usage error"
world; up --resume; r1=$RC$CALLS; up --ws src-04 --resume
check '[ "$r1" = 2 ] && [ $RC = 0 ] && [ "$CALLS" = "start|shop|web app|--ws|src-04|--resume|latest describe|u-1|r1/T1 worker " ]'

t "--ws with a session running in it is refused and its settings stay"
world; jq -n --arg d "$OLD" '[{name:"busy-1",title:"x",uuid:"u",created:1,dir:$d}]' > "$W/ls.json"; up --ws src-04
check '[ $RC = 1 ] && [ -z "$CALLS" ] && [ ! -e "$OLD/.claude/settings.local.json" ] && [[ $ERR == *busy-1* ]]'

t "a Pod Bay list that prints an answer but fails is not believed"
world; echo ls > "$W/soft"; up --ws src-04; r1=$RC$CALLS; echo checkouts > "$W/soft"; up --ws src-04
check '[ "$r1" = 1 ] && [ $RC = 1 ] && [ -z "$CALLS" ] && [ ! -e "$OLD/.claude/settings.local.json" ]'

t "a step that fails stops the rest, is named with what exists, and nothing is deleted"
bad=""
expect() { # expect <case> <calls> <text in stderr>...
  local c="$1" w="$2" x; shift 2
  [ $RC = 1 ] && [ -z "$OUT" ] && [ "$CALLS" = "$w" ] || bad="$bad [$c: rc=$RC $CALLS $ERR]"
  for x in "$@"; do [[ $ERR == *"$x"* ]] || bad="$bad [$c: no '$x' in $ERR]"; done
}
S='start|shop|web app|--ws|src-07|--trust '
world; echo ws-new > "$W/fail"; up; expect ws-new 'ws-new|shop ' 'step ws-new failed' 'podbay: no ws-new today'
world; echo checkouts > "$W/fail"; up; expect checkouts 'ws-new|shop ' 'step find the checkout' 'workspace src-07 (new)'
world; echo broken > "$OLD/.claude/settings.local.json"; up --ws src-04; expect settings '' 'step settings failed' 'src-04 (was there before)' "checkout $OLD"
world; echo '{"localFiles":["nope.md"]}' > "$FROM/.claude/pd-bot.json"; up; expect local 'ws-new|shop ' 'step local-files failed' 'fleet settings in it'
[ -f "$NEW/.claude/settings.local.json" ] || bad="$bad [settings deleted]"
world; echo start > "$W/fail"; up --copy specs/r1-T1; expect start "ws-new|shop $S" 'step start failed' 'workspace src-07'
[ -f "$NEW/specs/r1-T1/brief.md" ] || bad="$bad [brief deleted]"
world; echo ls > "$W/fail"; up; expect ls "ws-new|shop $S" 'step find the started session failed' 'maybe a session'
world; echo describe > "$W/fail"; up; expect describe "ws-new|shop ${S}describe|u-1|r1/T1 worker " 'step describe failed' 'running session n-1'
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "a bad --copy is refused before a workspace is made"
world; bad=""; echo out > "$W/out.txt"
ln -s "$W/out.txt" "$FROM/specs/link.md"; ln -s r1-T1 "$FROM/specs/dirlink"; mkdir -p "$FROM/specs/in" "$FROM/specs/empty"; ln -s "$W/out.txt" "$FROM/specs/in/l"
for c in ../out.txt specs/../README /etc/hosts specs .claude specs/r1-T1/../../x specs/./r1-T1 specs/nope specs/link.md \
  specs/dirlink specs/dirlink/brief.md specs/in specs/empty; do
  up --copy "$c"; [ $RC = 2 ] && [ ! -s "$W/calls" ] || bad="$bad [$c rc=$RC $CALLS]"
done
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "a symlink in the workspace on the way of a --copy: refused, nothing written through it, no start"
world; mkdir "$W/outside" "$OLD/specs"; ln -s "$W/outside" "$OLD/specs/r1-T1"; up --ws src-04 --copy specs/r1-T1
check '[ $RC = 1 ] && [ -z "$CALLS" ] && [ -z "$(ls -A "$W/outside")" ] && [[ $ERR == *"step copy failed"* ]]'

t "ws src, a bad value, a missing or unknown option: exit 2 before any Pod Bay call"
world; bad=""
for c in "--ws src" "--ws ../x" "--mode bypassPermissions" "--role boss" "--effort max" "--ticket a/b" "--repo" "--nope x"; do
  # shellcheck disable=SC2086
  up $c; [ $RC = 2 ] && [ ! -s "$W/calls" ] || bad="$bad [$c rc=$RC $CALLS]"
done
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "--dry-run prints the steps and changes nothing, with and without --ws"
world; find "$W/shop" | sort > "$W/before"
up --dry-run --copy specs/r1-T1; r1=$RC$CALLS$OUT; e1=$ERR; up --dry-run --ws src-04
check '[ "$r1" = 0 ] && [ $RC = 0 ] && [ -z "$CALLS$OUT" ] && [[ $e1 == *ws-new*settings*specs/r1-T1*start*describe* ]] \
  && [ "$(find "$W/shop" | sort)" = "$(cat "$W/before")" ]'

finish
