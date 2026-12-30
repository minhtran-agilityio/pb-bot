#!/bin/bash
# Close one fleet session: stop it, put its settings back, keep its numbers and notes, remove its workspace.
#
#   fleet-down.sh --name SESSION --checkout DIR [--run-dir DIR --since UTC] [--save-specs DIR] \
#                 [--remove --project P --ws src-NN] [--dry-run]
#
# Steps, in this order; the first that fails ends the call, and a repeated call is safe:
#   1. podbay-dev stop. A session that is not running is fine; another session still in the checkout (with
#      --remove: in the workspace) is a failure, so a wrong --name stops nothing else.
#   2. fleet-settings.sh --restore.
#   3. --run-dir and --since (both or neither): fleet-usage.sh into <run-dir>/usage.
#   4. --save-specs: the content of the checkout's specs/ into DIR. Refused before any copy: a file that is there
#      with other content, a symlink or special file in specs/. No specs/ is fine.
#   5. --remove: podbay-dev ws-rm. Never --force, never src; DIR must be a checkout of that workspace, and the
#      usage and specs folders must be outside it.
# --dry-run: run the first checks (they only read), print the steps, change nothing.
#
# Everything is printed on stderr. Exit 0: every requested step worked. 1: a step failed, the workspace is kept.
# 2: usage error, nothing was done. 3: ws-rm refused; Pod Bay's reason is above, the workspace is kept and the
# other steps are done. PD_BOT_FLEET_WAIT: seconds to wait until the session is gone (30). Needs jq and git.
# usage and fail exit, so A && B || exit is a plain check.
# shellcheck disable=SC2015
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
say()   { echo "fleet-down: $*" >&2; }
usage() { say "$*"; exit 2; }
fail()  { say "step $1 failed; nothing after it ran, nothing was deleted"; exit 1; }
step()  { # step <name> <command>...
  local name="$1"; shift
  say "$name:$(printf ' %q' "$@")"
  [ "$dry" = 1 ] || "$@" >&2 || fail "$name"
}
# keep_dir <step> <dir>: make the folder; it must not go away with the workspace
keep_dir() {
  local p
  [ "$dry" = 0 ] || return 0
  mkdir -p "$2" && p=$(cd "$2" && pwd -P) || fail "$1"
  case "$p/" in "$real"/*) say "$2 is inside $real"; fail "$1" ;; esac
}
# running: names of the sessions in the scope, on one line; fails when Pod Bay does not answer
running() {
  podbay-dev ls | jq -er --arg a "$scope/" --arg b "$real/" \
    'map(select(.dir + "/" | startswith($a) or startswith($b)) | .name) | join(" ")'
}

name="" checkout="" run_dir="" since="" specs="" remove=0 project="" ws="" dry=0
while [ $# -gt 0 ]; do
  case "$1" in
    --remove) remove=1; shift; continue ;;
    --dry-run) dry=1; shift; continue ;;
  esac
  [ $# -ge 2 ] && [ -n "$2" ] || usage "$1 needs a value"
  case "$1" in
    --name) name="$2" ;;
    --checkout) checkout="${2%/}" ;;
    --run-dir) run_dir="$2" ;;
    --since) since="$2" ;;
    --save-specs) specs="$2" ;;
    --project) project="$2" ;;
    --ws) ws="$2" ;;
    *) usage "unknown option $1" ;;
  esac
  shift 2
done
[ -n "$name" ] || usage "--name is required"
[ -n "$checkout" ] && [ -d "$checkout" ] || usage "--checkout must be a directory"
[ -n "$run_dir" ] && [ -n "$since" ] || [ -z "$run_dir$since" ] || usage "--run-dir and --since go together"
[ -z "$ws" ] || [[ $ws =~ ^src-[0-9]+$ ]] || usage "--ws must be src-NN (never src, the owner's checkout)"
for c in podbay-dev jq git; do command -v "$c" >/dev/null 2>&1 || usage "$c is not installed"; done
scope="$checkout"; real=$(cd "$checkout" && pwd -P) || usage "cannot read $checkout"; own="$real"
if [ "$remove" = 1 ]; then
  [ -n "$project" ] && [ -n "$ws" ] || usage "--remove needs --project and --ws"
  podbay-dev checkouts | jq -e --arg p "$project" --arg w "$ws" --arg a "$checkout" --arg b "$real" \
    'any(.[]; .project == $p and .ws == $w and (.path == $a or .path == $b))' >/dev/null \
    || usage "$checkout is not a checkout of $project/$ws in podbay-dev checkouts"
  scope=$(dirname "$checkout"); real=$(dirname "$real")
fi

at=$(podbay-dev ls | jq -er --arg n "$name" 'map(select(.name == $n) | .dir)[0] // ""') || fail "list sessions"
case "$at/" in
  /) say "stop: $name is not running" ;;
  "$checkout"/*|"$own"/*)
    say "stop: podbay-dev stop $name"
    [ "$dry" = 1 ] || podbay-dev stop "$name" >&2 || PD_BOT_FLEET_WAIT=0 ;; # it may have ended by itself: look below
  *) usage "session $name runs in $at, not in $checkout" ;;
esac
end=$((SECONDS + ${PD_BOT_FLEET_WAIT:-30}))
while [ "$dry" = 0 ]; do
  left=$(running) || fail "list sessions"
  [ -n "$left" ] || break
  [ "$SECONDS" -lt "$end" ] || { say "still running in $scope: $left"; fail stop; }
  sleep 1
done

step restore bash "$here/fleet-settings.sh" --checkout "$checkout" --restore
if [ -n "$run_dir" ]; then
  keep_dir usage "$run_dir"
  step usage bash "$here/fleet-usage.sh" --since "$since" "$checkout" "$run_dir/usage"
fi
if [ -n "$specs" ] && [ ! -e "$checkout/specs" ] && [ ! -L "$checkout/specs" ]; then
  say "save-specs: no specs/ in $checkout"
elif [ -n "$specs" ]; then
  keep_dir save-specs "$specs"
  bad=$(find "$checkout/specs" ! -type f ! -type d) || fail save-specs
  while IFS= read -r -d '' f; do
    to="$specs/${f#"$checkout/specs/"}"
    if [ -L "$to" ] || { [ -e "$to" ] && ! cmp -s "$f" "$to"; }; then bad="$bad"$'\n'"$to"; fi
  done < <(find "$checkout/specs" -type f -print0)
  [ -z "$bad" ] || { say "a symlink or special file, or there already with other content: $bad"; fail save-specs; }
  step save-specs cp -R "$checkout/specs/." "$specs/"
fi
[ "$remove" = 1 ] || exit 0
say "ws-rm: podbay-dev ws-rm $project $ws"
[ "$dry" = 0 ] || exit 0
podbay-dev ws-rm "$project" "$ws" >&2 && [ ! -e "$checkout" ] && exit 0
say "ws-rm did not remove $ws; the workspace is kept, every other step is done"
exit 3
