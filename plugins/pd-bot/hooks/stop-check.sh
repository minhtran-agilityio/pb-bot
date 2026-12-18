#!/bin/bash
# Stop hook: before a worker session stops, run the project's own quick check; when it fails,
# keep the worker going. "Done means you ran it" (rules/behavior.md) then holds after a
# compaction too, because the harness enforces it and not only the prose.
#
# Stop hook contract (https://code.claude.com/docs/en/hooks.md, sections "Stop" and "Exit code 2"):
#   exit 0 = Claude may stop; exit 2 = Claude may not stop and reads stderr as the reason; any
#   other code = a non-blocking hook error (Claude stops anyway). stdin JSON carries
#   stop_hook_active: true when Claude is already continuing because of a stop hook.
#
# Runs when    PD_BOT_ROLE=worker (fleet-settings.sh sets it). Any other session: exit 0, silent.
# Command      <project>/.claude/pd-bot.json key "stopCheck": a string run with `bash -c` from the
#              project root. Optional "stopCheckTimeout": seconds (default 90; hooks.json allows 120).
# Skips when   the tree has no change against HEAD and HEAD holds no commit that the upstream (or
#              origin/main, origin/master, main, master) lacks. When that cannot be told: runs.
# Loop cap     With stop_hook_active true, at most MAX_BLOCKS consecutive blocks, counted in a file
#              in the git dir; then it lets Claude stop with a stderr note. Without the cap a
#              check that never turns green (a broken environment, a flaky test) would trap the
#              worker. Claude Code has its own cap of 8; ours is lower on purpose.
# Time limit   The command runs in its own process group, in the background; a poll loop kills the
#              group after the limit (no timeout(1) on macOS). A killed run is no verdict: exit 0.
# Fails open   No git, no config, no command, an unreadable file, any doubt: exit 0 (ADR 0004).
# Needs        bash 3.2 and BSD tools. jq when present, else grep/sed.
MAX_BLOCKS=3
DEFAULT_LIMIT=90
TAIL_LINES=40

[ "${PD_BOT_ROLE:-}" = "worker" ] || exit 0
command -v git >/dev/null 2>&1 || exit 0

INPUT=$(cat 2>/dev/null) || INPUT=""
ACTIVE=0
printf '%s' "$INPUT" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && ACTIVE=1

PROJECT="${CLAUDE_PROJECT_DIR:-}"
[ -n "$PROJECT" ] || PROJECT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$PROJECT" 2>/dev/null || exit 0
GITDIR=$(git rev-parse --absolute-git-dir 2>/dev/null) || exit 0
STATE="$GITDIR/pd-bot-stop-check.count"

# read_key <name>: the string value of a top-level key of the project config, or nothing.
CONFIG="$PROJECT/.claude/pd-bot.json"
[ -f "$CONFIG" ] || exit 0
read_key() {
  if command -v jq >/dev/null 2>&1; then
    jq -r --arg k "$1" 'if type == "object" then (.[$k] | if type == "string" or type == "number" then tostring else empty end) else empty end' "$CONFIG" 2>/dev/null
  else
    sed -En "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p; s/.*\"$1\"[[:space:]]*:[[:space:]]*([0-9]+).*/\\1/p" "$CONFIG" 2>/dev/null \
      | head -n 1 | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'
  fi
}
CMD=$(read_key stopCheck) || exit 0
[ -n "$CMD" ] || exit 0
LIMIT=$(read_key stopCheckTimeout) || LIMIT=""
case "$LIMIT" in ''|*[!0-9]*|0) LIMIT=$DEFAULT_LIMIT ;; esac

# A stop that is not a continuation starts a new count.
[ "$ACTIVE" = 1 ] || rm -f "$STATE" 2>/dev/null

# has_work: exit 0 unless it is sure that there is nothing to check.
has_work() {
  local st base n
  st=$(git status --porcelain 2>/dev/null) || return 0
  [ -z "$st" ] || return 0
  git rev-parse --verify -q HEAD >/dev/null 2>&1 || return 0
  base=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || base=""
  if [ -z "$base" ]; then
    for b in origin/main origin/master main master; do
      git rev-parse --verify -q "$b" >/dev/null 2>&1 && { base=$b; break; }
    done
  fi
  [ -n "$base" ] || return 0
  n=$(git rev-list --count "$base..HEAD" 2>/dev/null) || return 0
  [ "$n" != 0 ]
}
has_work || exit 0

if [ "$ACTIVE" = 1 ]; then
  count=$(cat "$STATE" 2>/dev/null); case "$count" in ''|*[!0-9]*) count=0 ;; esac
  if [ "$count" -ge "$MAX_BLOCKS" ]; then
    rm -f "$STATE" 2>/dev/null
    echo "pd-bot stop-check: the check failed $MAX_BLOCKS times in a row; letting the session stop. Tell the owner the check is still red." >&2
    exit 0
  fi
fi

OUTFILE=$(mktemp 2>/dev/null) || exit 0
trap 'rm -f "$OUTFILE"' EXIT

# Own process group (set -m) so a kill reaches the children of `bash -c`, not only the shell.
set -m
bash -c "$CMD" </dev/null >"$OUTFILE" 2>&1 &
PID=$!
set +m
waited=0
while kill -0 "$PID" 2>/dev/null; do
  if [ "$waited" -ge "$LIMIT" ]; then
    kill -TERM -- "-$PID" 2>/dev/null; kill -TERM "$PID" 2>/dev/null
    sleep 1
    kill -KILL -- "-$PID" 2>/dev/null; kill -KILL "$PID" 2>/dev/null
    wait "$PID" 2>/dev/null
    echo "pd-bot stop-check: the check ran over $LIMIT s and was stopped; that is no verdict, so the session may stop." >&2
    exit 0
  fi
  sleep 1
  waited=$((waited + 1))
done
wait "$PID" 2>/dev/null
RC=$?

if [ "$RC" -eq 0 ]; then
  rm -f "$STATE" 2>/dev/null
  exit 0
fi

count=$(cat "$STATE" 2>/dev/null); case "$count" in ''|*[!0-9]*) count=0 ;; esac
printf '%s\n' $((count + 1)) > "$STATE" 2>/dev/null
{
  echo "pd-bot stop-check: the project check failed (exit $RC): $CMD"
  echo "Fix it and run it again before you stop. Last $TAIL_LINES lines of its output:"
  tail -n "$TAIL_LINES" "$OUTFILE"
} >&2
exit 2
