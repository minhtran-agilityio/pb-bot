#!/bin/bash
# Contract tests for hooks/stop-check.sh: a worker may not stop while the project's stopCheck fails.
# The table is "role, config, tree, check result -> exit code". Exit 2 blocks the stop and puts the
# reason on stderr; every doubt exits 0 (fail open).
source "$(dirname "$0")/../lib.sh"

# Without a temp directory new_repo answers with nothing, and the git commands and hooks below would
# then run on whatever repo this file was started from, the real stop check included.
probe=$(mktemp -d) || { echo "stop-check.test: no temp directory; nothing was run" >&2; exit 1; }
rmdir "$probe"

# Inside a real stop hook this would point the hooks under test at this repo, not at their own.
unset CLAUDE_PROJECT_DIR

# The slow command of the time-limit cases. A kill partway leaves its own process group behind, so
# this file ends it on every exit; the odd number keeps the kill to this run.
NAP="37.$$"
trap 'pkill -f "sleep $NAP" 2>/dev/null' EXIT
trap 'exit 130' INT; trap 'exit 143' TERM

HOOK=stop-check.sh
IN='{"session_id":"s","hook_event_name":"Stop","stop_hook_active":false}'
IN_ACTIVE='{"session_id":"s","hook_event_name":"Stop","stop_hook_active":true}'

# fresh <json-config|->: a repo with one commit and (unless "-") a committed .claude/pd-bot.json,
# then one untracked file so the tree has a change. Sets REPO and MARK (the check appends to MARK).
fresh() {
  REPO=$(new_repo "$HOOK")
  MARK="$REPO/.git/ran.mark"
  : > "$REPO/README"
  if [ "$1" != "-" ]; then mkdir -p "$REPO/.claude"; printf '%s\n' "$1" > "$REPO/.claude/pd-bot.json"; fi
  git -C "$REPO" add -A && git -C "$REPO" commit -q -m init
  echo change > "$REPO/work.txt"
}
cfg() { printf '{"stopCheck": "%s"}' "$1"; }   # no quote or backslash inside $1
ran() { [ -s "$MARK" ]; }
run() { run_hook "$REPO" "$HOOK" "${1:-$IN}" "PD_BOT_ROLE=${ROLE:-worker}" "${@:2}"; }

ROLE=worker
t "role orchestrator -> 0, the check does not run"
fresh "$(cfg "echo x >> $PWD/none; exit 1")"; ROLE=orchestrator run
MARK=/nonexistent; assert_rc 0
t "no role at all -> 0"
fresh "$(cfg 'exit 1')"; OUT=$(cd "$REPO" && printf '%s' "$IN" | env -u PD_BOT_ROLE bash "hooks/$HOOK" 2>&1); RC=$?; assert_rc 0
ROLE=worker

t "worker, no config file -> 0"
fresh -; run; assert_rc 0
t "worker, config without stopCheck -> 0"
fresh '{"orchestrator": "off"}'; run; assert_rc 0
t "worker, unreadable (invalid) config -> 0"
fresh 'not json at all'; run; assert_rc 0

t "passing check -> 0, and it ran"
fresh "$(cfg "echo x >> \$PWD/.git/ran.mark; exit 0")"; run
if [ "$RC" -eq 0 ] && ran; then pass; else fail "rc=$RC ran=$(ran && echo yes || echo no)"; fi

t "failing check -> 2, stderr names the failure and shows the output"
fresh "$(cfg "echo BOOM-LINE; exit 3")"; run
assert_rc_contains 2 "BOOM-LINE"
t "failing check -> message carries the exit code"
echo "$OUT" | grep -qF "exit 3" && pass || fail "no exit code in: $OUT"

t "failing check -> only the last 40 lines are shown"
fresh "$(cfg "for i in \$(seq 1 100); do echo line-\$i; done; exit 1")"; run
if [ "$RC" -eq 2 ] && echo "$OUT" | grep -qx "line-100" && echo "$OUT" | grep -qx "line-61" && ! echo "$OUT" | grep -qx "line-60"; then pass
else fail "rc=$RC out: $(echo "$OUT" | head -3 | tr '\n' ' ')"; fi

t "check runs from the repo root"
fresh "$(cfg "test -f README || exit 1")"; mkdir -p "$REPO/sub"
OUT=$(cd "$REPO/sub" && printf '%s' "$IN" | env PD_BOT_ROLE=worker CLAUDE_PROJECT_DIR="$REPO" bash "$REPO/hooks/$HOOK" 2>&1); RC=$?; assert_rc 0

t "clean tree with nothing past the base -> 0, the check did not run"
fresh "$(cfg "echo x >> \$PWD/.git/ran.mark; exit 1")"; rm -f "$REPO/work.txt"; run
if [ "$RC" -eq 0 ] && ! ran; then pass; else fail "rc=$RC ran=$(ran && echo yes || echo no)"; fi

t "clean tree but a commit past the base -> the check runs"
fresh "$(cfg "echo x >> \$PWD/.git/ran.mark; exit 1")"; rm -f "$REPO/work.txt"
git -C "$REPO" checkout -q -b topic; echo more > "$REPO/more.txt"; git -C "$REPO" add more.txt; git -C "$REPO" commit -q -m more; run
if [ "$RC" -eq 2 ] && ran; then pass; else fail "rc=$RC ran=$(ran && echo yes || echo no)"; fi

t "loop cap: 3 blocks in a row (1 fresh + 2 active), then 0 with a note"
fresh "$(cfg "exit 1")"
run "$IN"; r0=$RC; run "$IN_ACTIVE"; r1=$RC; run "$IN_ACTIVE"; r2=$RC; run "$IN_ACTIVE"; r3=$RC
if [ "$r0 $r1 $r2 $r3" = "2 2 2 0" ] && echo "$OUT" | grep -q "failed 3 times"; then pass
else fail "rcs: $r0 $r1 $r2 $r3 out: $(echo "$OUT" | head -2 | tr '\n' ' ')"; fi
t "loop cap: a fresh stop (not active) counts again from zero"
run "$IN"; assert_rc 2

t "a pass resets the count"
fresh "$(cfg "test -f \$PWD/.git/pass || exit 1")"
run "$IN"; run "$IN_ACTIVE"; touch "$REPO/.git/pass"; run "$IN_ACTIVE"; ok=$RC; rm "$REPO/.git/pass"; run "$IN_ACTIVE"
if [ "$ok" -eq 0 ] && [ "$RC" -eq 2 ]; then pass; else fail "pass rc=$ok then rc=$RC"; fi

t "time limit kills a slow command (and its children) -> 0 within seconds"
fresh '{"stopCheck": "sleep '"$NAP"'; echo x >> $PWD/.git/ran.mark; exit 1", "stopCheckTimeout": 2}'
start=$(date +%s); run; took=$(( $(date +%s) - start ))
if [ "$RC" -eq 0 ] && [ "$took" -lt 15 ] && ! ran && echo "$OUT" | grep -q "ran over 2 s"; then pass
else fail "rc=$RC took=${took}s out: $(echo "$OUT" | head -2 | tr '\n' ' ')"; fi
t "time limit leaves no orphan child behind"
if pgrep -f "sleep $NAP" >/dev/null 2>&1; then fail "a sleep $NAP survived the kill"; else pass; fi

t "no jq on PATH: the grep fallback reads stopCheck and runs it"
fresh '{"stopCheck": "echo FALLBACK-OK; exit 1", "stopCheckTimeout": 5}'
NOJQ=$(mktemp -d); _CLEANUP_DIRS+=("$NOJQ")
for tool in bash sed awk grep cat dirname printf tr pwd head tail git mktemp rm sleep kill date env seq test wc sort; do
  p=$(command -v "$tool" 2>/dev/null) && [ -x "$p" ] && ln -sf "$p" "$NOJQ/$tool"
done
run "$IN" "PATH=$NOJQ"
assert_rc_contains 2 "FALLBACK-OK"

t "not a git repo -> 0"
D=$(mktemp -d); _CLEANUP_DIRS+=("$D"); mkdir -p "$D/hooks" "$D/.claude"; cp "$ROOT/plugins/pd-bot/hooks/$HOOK" "$D/hooks/"
printf '{"stopCheck": "exit 1"}' > "$D/.claude/pd-bot.json"
OUT=$(cd "$D" && printf '%s' "$IN" | env PD_BOT_ROLE=worker GIT_CEILING_DIRECTORIES="$(dirname "$D")" bash "hooks/$HOOK" 2>&1); RC=$?; assert_rc 0

# chain <changed file>...: a throwaway repo whose stopCheck is this repo's scripts/stop-check.sh. Its
# stub test counts its starts, starts the hook again as a hook test does, and gives up at the second
# start, so a recursion stays bounded. The lints are absent there, which does not matter. Sets STARTS.
chain() {
  local d f; d=$(new_repo); mkdir -p "$d/scripts" "$d/tests/hooks" "$d/.claude" "$d/plugins/pd-bot/hooks"
  cp "$ROOT/scripts/stop-check.sh" "$d/scripts/"; cp "$ROOT/plugins/pd-bot/hooks/$HOOK" "$d/plugins/pd-bot/hooks/"
  printf '{"stopCheck": "bash scripts/stop-check.sh"}\n' > "$d/.claude/pd-bot.json"
  cat > "$d/tests/hooks/stop-check.test.sh" <<'STUB'
echo x >> .git/starts
[ "$(grep -c . .git/starts)" -lt 2 ] || exit 0
printf '{}' | PD_BOT_ROLE=worker bash plugins/pd-bot/hooks/stop-check.sh
STUB
  git -C "$d" add -A && git -C "$d" commit -q -m init
  for f in "$@"; do echo '# changed' >> "$d/$f"; done
  (cd "$d" && printf '%s' "$IN" | env -u PD_BOT_IN_STOP_CHECK PD_BOT_ROLE=worker CLAUDE_PROJECT_DIR="$d" \
    bash plugins/pd-bot/hooks/$HOOK >/dev/null 2>&1)
  STARTS=$(grep -c . "$d/.git/starts" 2>/dev/null)
}

t "a changed hook test that starts the hook does not start the stop check again"
chain tests/hooks/stop-check.test.sh
if [ "$STARTS" = 1 ]; then pass; else fail "the test started $STARTS times"; fi

t "a changed hook has its test run once, also when the test changed with it"
chain plugins/pd-bot/hooks/$HOOK; a=$STARTS
chain plugins/pd-bot/hooks/$HOOK tests/hooks/stop-check.test.sh
if [ "$a $STARTS" = "1 1" ]; then pass; else fail "started $a and $STARTS times"; fi


t "without a temp directory this file stops before it touches any repo"
if [ -n "${IN_COPY:-}" ] || TMPDIR=/nonexistent mktemp -d >/dev/null 2>&1; then skip "mktemp works without TMPDIR here"
else
  # A copy in a throwaway repo, which holds no stop check and no hook to start: bounded either way.
  d=$(new_repo); mkdir -p "$d/tests/hooks"; cp "$ROOT/tests/lib.sh" "$d/tests/"; cp "$ROOT/tests/hooks/stop-check.test.sh" "$d/tests/hooks/"
  git -C "$d" add -A && git -C "$d" commit -q -m init
  : > "$d/mine.txt"   # uncommitted work, which an unguarded run commits
  (cd "$d" && IN_COPY=1 TMPDIR=/nonexistent bash tests/hooks/stop-check.test.sh >/dev/null 2>&1); rc=$?
  n=$(git -C "$d" rev-list --count HEAD)
  if [ "$rc" -ne 0 ] && [ "$n" = 1 ] && [ "$(git -C "$d" status --porcelain)" = "?? mine.txt" ]; then pass; else fail "rc=$rc commits=$n"; fi
fi

finish
