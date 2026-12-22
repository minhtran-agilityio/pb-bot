#!/bin/bash
# Prepare a Pod Bay workspace checkout so the session started in it runs a fleet role unattended.
#
#   fleet-settings.sh --checkout DIR --role ROLE --model ID --mode auto|acceptEdits \
#                     [--ticket ID] [--run ID] [--effort low|medium|high|xhigh] [--keep-connectors]
#   fleet-settings.sh --checkout DIR --restore
#
# Effort: --effort X writes X; without it the script writes "medium", so a fleet session never inherits the
# effort of the user's own settings (raise it only for a stated reason). --restore puts back the saved earlier
# value (or its absence) like any other key.
#
# Run it before `podbay-dev start`, and with --restore after the session stops. It sets these keys
# in <DIR>/.claude/settings.local.json: model, effortLevel, permissions.defaultMode, env.PD_BOT_ROLE,
# env.PD_BOT_TICKET, env.PD_BOT_RUN, subagentPromptCacheTtl "1h" (a subagent that waits for a long
# run does not pay to write its context again), and the token trim of fleet-trim.json (next to this script:
# disableClaudeAiConnectors and enabledPlugins; --keep-connectors skips the trim). Every other key
# stays. The values the keys had before (or that they were absent, or that the file did not exist)
# go to `pd-bot-fleet-settings.json` in the checkout's git directory, never in the work tree. A
# second apply keeps the first apply's saved values. --restore puts back only those keys and keeps
# any other change made since; it removes the file if there was none before and nothing else is in it.
#
# Refuses (exit 1, reason on stderr): a settings file that git does not ignore, a symlinked file or
# .claude directory, a settings file that is not a JSON object. The mode is auto or acceptEdits only
# (a fleet session keeps its permission checks). Usage errors exit 2. Needs jq and git.
# usage and die exit, so A && B || exit is a plain check.
# shellcheck disable=SC2015
set -u

TRIM="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fleet-trim.json"
REL=".claude/settings.local.json"

die()   { echo "fleet-settings: $*" >&2; exit 1; }
usage() { echo "fleet-settings: $*" >&2; exit 2; }

checkout="" restore=0 role="" model="" mode="" ticket="" run="" effort="" keep=0
while [ $# -gt 0 ]; do
  case "$1" in
    --restore) restore=1; shift; continue ;;
    --keep-connectors) keep=1; shift; continue ;;
  esac
  [ $# -ge 2 ] || usage "$1 needs a value"
  case "$1" in
    --checkout) checkout="$2" ;;
    --role) role="$2" ;;
    --model) model="$2" ;;
    --mode) mode="$2" ;;
    --ticket) ticket="$2" ;;
    --run) run="$2" ;;
    --effort) effort="$2" ;;
    *) usage "unknown option $1" ;;
  esac
  shift 2
done

command -v jq >/dev/null 2>&1 || die "jq is required; install it (brew install jq, apt install jq)"
[ -n "$checkout" ] && [ -d "$checkout" ] || usage "--checkout must be a directory"

if [ "$restore" = 1 ]; then
  [ -z "$role$model$mode$ticket$run$effort" ] && [ "$keep" = 0 ] || usage "--restore takes only --checkout"
else
  [ -n "$role" ] && [ -n "$model" ] && [ -n "$mode" ] || usage "--role, --model and --mode are required (or --restore)"
  case "$mode" in auto|acceptEdits) ;; *) usage "--mode must be auto or acceptEdits" ;; esac
  case "$role" in worker|reviewer|tester|advisor|keeper) ;; *) usage "--role is not a known role" ;; esac
  [ -n "$effort" ] || effort=medium
  case "$effort" in low|medium|high|xhigh) ;; *) usage "--effort must be low, medium, high or xhigh" ;; esac
  printf '%s' "$model" | grep -Eq '^[A-Za-z0-9][]A-Za-z0-9._:@[-]{0,99}$' || usage "--model is not a model id"
  for v in "$ticket" "$run"; do
    [ -z "$v" ] || printf '%s' "$v" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$' \
      || usage "--ticket and --run must be letters, digits, dot, dash or underscore"
  done
fi

cdir="$checkout/.claude"
file="$checkout/$REL"
[ ! -L "$cdir" ] || die "$cdir is a symlink"
[ ! -L "$file" ] || die "$file is a symlink"
gitdir=$(git -C "$checkout" rev-parse --absolute-git-dir 2>/dev/null) || die "$checkout is not a git checkout"
state="$gitdir/pd-bot-fleet-settings.json"
[ ! -L "$state" ] || die "$state is a symlink"

# put_all <pairs JSON>: reads settings JSON on stdin and sets each [path, value]; null or ""
# removes the key. Then env, permissions and enabledPlugins go when left empty.
put_all() {
  jq --argjson pairs "$1" '
    reduce $pairs[] as $p (.;
      if $p[1] == null or $p[1] == "" then delpaths([$p[0]]) else setpath($p[0]; $p[1]) end)
    | reduce ("env", "permissions", "enabledPlugins") as $k (.;
      if (.[$k] | type) == "object" and (.[$k] | length) == 0 then del(.[$k]) else . end)'
}

write_file() { # write_file <path>: the new content is on stdin; the file is replaced in one step
  local tmp
  tmp=$(mktemp "$(dirname "$1")/.pd-bot-settings.XXXXXX") || die "cannot write in $(dirname "$1")"
  if cat > "$tmp" && chmod 600 "$tmp" && mv "$tmp" "$1"; then return 0; fi
  rm -f "$tmp"; die "cannot write $1"
}

if [ "$restore" = 1 ]; then
  [ -e "$state" ] || { echo "fleet-settings: nothing to restore"; exit 0; }
  jq -e '.saved | type == "array"' "$state" >/dev/null 2>&1 \
    || die "$state is not a valid restore state; check $file by hand and delete it"
  cur='{}'; [ -f "$file" ] && cur=$(cat "$file")
  pairs=$(jq -c '[.saved[] | [.path, .value]]' "$state")
  out=$(printf '%s' "$cur" | put_all "$pairs") || die "$file is not valid JSON; fix it by hand first"
  if [ "$(jq -r '.file_existed' "$state")" = false ] && [ "$out" = '{}' ]; then
    rm -f "$file"; echo "fleet-settings: removed $file (there was none before)"
  else
    printf '%s\n' "$out" | write_file "$file"; echo "fleet-settings: restored the fleet keys in $file"
  fi
  rm -f "$state"
  exit 0
fi

# Apply. Every check runs before anything is written.
git -C "$checkout" check-ignore -q -- "$REL"; rc=$?
[ "$rc" -ne 1 ] || die "$REL is not ignored by git in $checkout: add it to .gitignore first, so the role settings are never committed"
[ "$rc" -eq 0 ] || die "git check-ignore failed in $checkout"
existed=true; [ -f "$file" ] || existed=false
cur='{}'; [ "$existed" = true ] && cur=$(cat "$file")
printf '%s' "$cur" | jq -e '. as $d | type == "object"
  and all(("permissions", "env", "enabledPlugins"); ($d[.] // {}) | type == "object")' >/dev/null 2>&1 \
  || die "$file is not a JSON object (or permissions, env or enabledPlugins in it is not an object); fix it by hand first"
old="{\"file_existed\":$existed,\"saved\":[]}"
if [ -e "$state" ]; then
  jq -e '.saved | type == "array"' "$state" >/dev/null 2>&1 \
    || die "$state is not a valid restore state; check $file by hand and delete it"
  old=$(cat "$state")
fi

trim='[]'
if [ "$keep" = 0 ]; then
  trim=$(jq -c '[[["disableClaudeAiConnectors"], true]]
    + [(.enabledPlugins // {}) | to_entries[] | [["enabledPlugins", .key], (.value | not | not)]]' "$TRIM") \
    || die "cannot read $TRIM"
fi
pairs=$(jq -nc --argjson trim "$trim" \
  --arg model "$model" --arg mode "$mode" --arg role "$role" --arg ticket "$ticket" \
  --arg run "$run" --arg effort "$effort" '
  [[["model"], $model], [["permissions", "defaultMode"], $mode], [["env", "PD_BOT_ROLE"], $role],
   [["env", "PD_BOT_TICKET"], $ticket], [["env", "PD_BOT_RUN"], $run], [["effortLevel"], $effort],
   [["subagentPromptCacheTtl"], "1h"]] + $trim')

# Save the current value of each key we set, unless an earlier apply saved it already.
new_state=$(printf '%s' "$old" | jq -c --argjson cur "$cur" --argjson pairs "$pairs" '
  reduce $pairs[] as $p (.;
    if any(.saved[]; .path == $p[0]) then . else .saved += [{path: $p[0], value: ($cur | getpath($p[0]))}] end)')
if [ "$keep" = 1 ]; then
  # An earlier apply may have written the trim: put the owner's connector values back.
  cur=$(printf '%s' "$cur" | put_all "$(printf '%s' "$new_state" | jq -c '
    [.saved[] | select(.path[0] == "disableClaudeAiConnectors" or .path[0] == "enabledPlugins") | [.path, .value]]')")
fi
mkdir -p "$cdir"
printf '%s\n' "$new_state" | write_file "$state"
printf '%s' "$cur" | put_all "$pairs" | write_file "$file"
echo "fleet-settings: $file: model $model, mode $mode, role $role, effort $effort${ticket:+, ticket $ticket}$([ "$keep" = 1 ] && echo ', connectors kept' || echo ', token trim on')"
