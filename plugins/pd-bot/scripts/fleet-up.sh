#!/bin/bash
# Open one fleet session: workspace, settings, local files, brief, start, label.
#
#   fleet-up.sh --project P --repo R --run RUN --ticket ID --role worker|reviewer|tester|advisor|keeper \
#               --model ID --mode auto|acceptEdits [--effort E] [--keep-connectors] [--ws src-NN] [--from DIR] \
#               [--copy specs/PATH]... [--label TEXT] [--resume] [--dry-run]
#
# --ws: use this workspace, not a new one; refused while a session runs in its checkout (a session reads its
#   settings only at start). --resume continues its latest conversation and needs --ws.
# --from: your checkout, the source of `localFiles` and --copy (default: the git toplevel of the current folder).
# --copy: a file or folder under specs/, copied to the same path. Refused before anything is created: an absolute
#   path or `..`, a symlink on the way to it or inside it, a folder with no file.
# --label: the text the owner sees (default "RUN/ID ROLE"). --effort: as in fleet-settings.sh.
# --dry-run: run the checks (they only read), print the steps on stderr, change nothing, no JSON.
#
# stdout, on success only: {"ws","checkout","name","title","uuid","model","mode"} on one line; model and mode are
# the requested ones, so check the session's screen (`podbay-dev detail`). Progress goes to stderr.
# Exit 1: a step failed; stderr names it and what exists by then. Nothing after it ran and nothing was deleted.
# Exit 2: usage error or a refused --copy, nothing was created.
# PD_BOT_FLEET_WAIT: seconds to wait for Pod Bay to list a new checkout or session (30). Needs jq and git.
# usage and fail exit, so A && B || exit is a plain check, and $name in a jq filter is a jq variable.
# shellcheck disable=SC2015,SC2016
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exists=""
say()   { echo "fleet-up: $*" >&2; }
usage() { say "$*"; exit 2; }
fail()  { say "step $1 failed; nothing after it ran"; say "exists now: ${exists:-nothing from this call}"; exit 1; }
step()  { # step <name> <command>...
  local name="$1"; shift
  say "$name:$(printf ' %q' "$@")"
  [ "$dry" = 1 ] || "$@" >&2 || fail "$name"
}
# wait_for <podbay-dev subcommand> <jq args>...: the first non-empty result
wait_for() {
  local sub="$1" out end=$((SECONDS + ${PD_BOT_FLEET_WAIT:-30})); shift
  while :; do
    out=$(podbay-dev "$sub" | jq -c "$@") && [ -n "$out" ] && { printf '%s\n' "$out"; return 0; }
    [ "$SECONDS" -lt "$end" ] || return 1
    sleep 1
  done
}

project="" repo="" run="" ticket="" role="" model="" mode="" ws="" from="" label="" resume=0 dry=0
copies=() opts=()
while [ $# -gt 0 ]; do
  case "$1" in
    --keep-connectors) opts+=("$1"); shift; continue ;;
    --resume) resume=1; shift; continue ;;
    --dry-run) dry=1; shift; continue ;;
  esac
  [ $# -ge 2 ] && [ -n "$2" ] || usage "$1 needs a value"
  case "$1" in
    --project) project="$2" ;;
    --repo) repo="$2" ;;
    --run) run="$2" ;;
    --ticket) ticket="$2" ;;
    --role) role="$2" ;;
    --model) model="$2" ;;
    --mode) mode="$2" ;;
    --effort) opts+=("$1" "$2") ;;
    --ws) ws="$2" ;;
    --from) from="$2" ;;
    --copy) copies+=("${2%/}") ;;
    --label) label="$2" ;;
    *) usage "unknown option $1" ;;
  esac
  shift 2
done
for v in project repo run ticket role model mode; do [ -n "${!v}" ] || usage "--$v is required"; done
[ -z "$ws" ] || [[ $ws =~ ^src-[0-9]+$ ]] || usage "--ws must be src-NN (never src, the owner's checkout)"
[ "$resume" = 0 ] || [ -n "$ws" ] || usage "--resume needs --ws"
for c in podbay-dev jq git; do command -v "$c" >/dev/null 2>&1 || usage "$c is not installed"; done
opts=(--role "$role" --model "$model" --mode "$mode" --ticket "$ticket" --run "$run" ${opts[@]+"${opts[@]}"})
# fleet-settings.sh checks its values (exit 2) before it looks at the checkout; / is none, so nothing is written.
err=$(bash "$here/fleet-settings.sh" --checkout / "${opts[@]}" 2>&1); [ $? -ne 2 ] || usage "$err"
[ -n "$from" ] || from=$(git rev-parse --show-toplevel 2>/dev/null) || usage "not in a git checkout: pass --from"
from=$(cd "$from" 2>/dev/null && pwd -P) || usage "--from is not a directory"

# The --copy files go through fleet-local-files.sh, from a staging folder that lists them as localFiles.
if [ ${#copies[@]} -gt 0 ]; then
  stage=$(mktemp -d) || usage "cannot make a temporary folder"
  trap 'rm -rf "$stage"' EXIT
  files=""
  for rel in "${copies[@]}"; do
    case "/$rel/" in /specs/?*) ;; *) usage "--copy $rel: must be a path under specs/" ;; esac
    case "/$rel/" in */../*|*/./*|*//*) usage "--copy $rel: must be a plain path, with no '..'" ;; esac
    [ -e "$from/$rel" ] || usage "--copy $rel: not in $from"
    [ "$(cd "$from/$(dirname "$rel")" && pwd -P)" = "$from/$(dirname "$rel")" ] || usage "--copy $rel: a symlink is on the way to it"
    odd=$(find "$from/$rel" \( ! -type f ! -type d -o -name $'*\n*' \)) || usage "--copy $rel: cannot read all of it"
    [ -z "$odd" ] || usage "--copy $rel: holds a symlink or a special file: $odd"
    found=$(cd "$from" && find "$rel" -type f)
    [ -n "$found" ] || usage "--copy $rel: holds no file"
    files="$files$found"$'\n'
  done
  mkdir "$stage/.claude" && ln -s "$from/specs" "$stage/specs" \
    && printf '%s' "$files" | jq -Rn '{localFiles: [inputs]}' > "$stage/.claude/pd-bot.json" || usage "cannot write in $stage"
fi

checkout="" new=""
if [ -z "$ws" ]; then
  new=1
  if [ "$dry" = 1 ]; then
    step ws-new podbay-dev ws-new "$project"; ws=src-NN checkout="NEW-CHECKOUT"
  else
    say "ws-new: podbay-dev ws-new $project"
    exists="maybe a new workspace: see podbay-dev checkouts"
    out=$(podbay-dev ws-new "$project") || fail ws-new
    ws=$(printf '%s' "$out" | jq -r '[.. | objects | .ws | strings | select(test("^src-[0-9]+$"))][0] // empty')
    [ -n "$ws" ] || { say "no workspace name in: $out"; fail ws-new; }
    exists="workspace $ws (new)"
  fi
fi
if [ -z "$checkout" ]; then
  [ -n "$new" ] || PD_BOT_FLEET_WAIT=0
  checkout=$(wait_for checkouts -r --arg p "$project" --arg r "$repo" --arg w "$ws" \
    'map(select(.project == $p and .repo == $r and .ws == $w and .root == "projects"))[0].path // empty') \
    && [ -d "$checkout" ] || fail "find the checkout of $project/$repo in $ws"
  exists="${exists:-workspace $ws (was there before)}, checkout $checkout"
fi
if [ -z "$new" ]; then
  live=$(podbay-dev ls | jq -r --arg d "$checkout" 'map(select(.dir == $d) | .name) | join(" ")') || fail "list sessions"
  [ -z "$live" ] || { say "a session runs in $checkout: $live; stop it first"; fail "check that $ws is free"; }
fi

step settings bash "$here/fleet-settings.sh" --checkout "$checkout" "${opts[@]}"
exists="$exists, fleet settings in it"
if [ -f "$from/.claude/pd-bot.json" ]; then
  step local-files bash "$here/fleet-local-files.sh" --from "$from" --to "$checkout"
  step local-files-check bash "$here/fleet-local-files.sh" --check "$checkout" --from "$from"
fi
if [ ${#copies[@]} -gt 0 ]; then
  say "copy: ${copies[*]}"
  step copy bash "$here/fleet-local-files.sh" --from "$stage" --to "$checkout"
fi
how=(--trust); [ "$resume" = 0 ] || how=(--resume latest)
[ "$dry" = 1 ] || before="$exists" exists="$exists, maybe a session: see podbay-dev ls"
step start podbay-dev start "$project" "$repo" --ws "$ws" "${how[@]}"
label=${label:-$run/$ticket $role}
if [ "$dry" = 1 ]; then step describe podbay-dev describe UUID "$label"; exit 0; fi

session=$(wait_for ls --arg d "$checkout" \
  'map(select(.dir == $d and all(.name, .title, .uuid; . != null and . != ""))) | max_by(.created) // empty') \
  || fail "find the started session"
exists="$before, running session $(printf '%s' "$session" | jq -r .name)"
step describe podbay-dev describe "$(printf '%s' "$session" | jq -r .uuid)" "$label"
printf '%s' "$session" | jq -c --arg ws "$ws" --arg c "$checkout" --arg model "$model" --arg mode "$mode" \
  '{ws: $ws, checkout: $c, name, title, uuid, model: $model, mode: $mode}'
