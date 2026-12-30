#!/bin/bash
# Close one fleet session: stop it, put its settings back, keep its numbers and notes, remove its workspace.
#
#   fleet-down.sh --name SESSION --checkout DIR [--run-dir DIR --since UTC] [--save-specs DIR] \
#                 [--remove --project P --ws src-NN [--discard-specs]] [--dry-run]
#
# Steps, in this order; the first that fails ends the call, and a repeated call is safe:
#   1. podbay-dev stop. A session that is not running is fine; another session still in the checkout (with
#      --remove: in the workspace) is a failure, so a wrong --name stops nothing else.
#   2. fleet-settings.sh --restore.
#   3. --run-dir and --since (both or neither): fleet-usage.sh into <run-dir>/usage.
#   4. --save-specs: the content of the checkout's specs/ into DIR. Refused before any copy: a file that is there
#      with other content, a symlink or special file in specs/. No specs/ is fine.
#   5. --remove: podbay-dev ws-rm. Never --force, never src; DIR must be a checkout of that workspace, and the
#      usage and specs folders must be outside it. ws-rm does not protect gitignored files, so files in a specs/
#      that would be lost are refused at the start (exit 2) and again right before ws-rm (exit 1): those of this
#      checkout without --save-specs, and those of every other checkout in the workspace. --discard-specs accepts
#      the loss of all of them; it excludes --save-specs (to save one and drop the rest, save in a first call
#      without --remove).
# --dry-run: run the first checks (they only read), print the steps, change nothing.
#
# Everything is printed on stderr. Exit 0: every requested step worked. 1: a step failed, the workspace is kept.
# 2: usage error, nothing was done. 3: ws-rm refused or failed; Pod Bay's reason is above, the other steps are
# done, and the last line says whether the workspace is kept. PD_BOT_FLEET_WAIT: seconds to wait until the session is gone (30). Needs jq and git.
# usage and fail exit, so A && B || exit is a plain check, and $name in a jq filter is a jq variable.
# shellcheck disable=SC2015,SC2016
set -uo pipefail
unset CDPATH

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
  case "$p/" in "$scope"/*) say "$2 is inside $scope"; fail "$1" ;; esac
}
# sessions <jq filter> <jq args>...: from podbay-dev ls; fails when it does, or with --remove when one has no dir
sessions() {
  local filter="$1"; shift
  podbay-dev ls | jq -er --arg remove "$remove" "$@" 'def dir: .dir | strings | select(. != "");
    if $remove == "1" and any(.[]; [dir] == []) then error("a session has no dir") else . end | '"$filter"
}
# real <dir>: its path without symlinks, or as given when it cannot be entered
real() { (cd "$1" 2>/dev/null && pwd -P) || printf '%s\n' "$1"; }
# running: names of the sessions in the scope, on one line
running() {
  local list d n
  list=$(sessions 'map(select([dir] != []) | "\(dir)\t\(.name)") | join("\n")') || return 1
  while IFS=$'\t' read -r d n; do
    case "$(real "$d")/" in "$scope"/*) printf '%s ' "$n" ;; esac
  done <<<"$list"
}
# unsaved: what is in specs/ and not, with the same content, in the --save-specs folder; "new" leaves out what is
# only missing there
unsaved() {
  local f to
  [ -d "$checkout/specs" ] || return 0
  find "$checkout/specs" ! -type f ! -type d || echo "cannot read all of $checkout/specs"
  while IFS= read -r -d '' f; do
    to="$specs/${f#"$checkout/specs/"}"
    [ "${1:-}" = new ] && [ ! -e "$to" ] && [ ! -L "$to" ] && continue
    [ ! -L "$to" ] && cmp -s "$f" "$to" || echo "$f"
  done < <(find "$checkout/specs" -type f -print0)
}
# lost: one line per specs/ in the workspace whose files would go with it, unless --discard-specs
lost() {
  local d list
  [ "$remove" = 1 ] && [ "$discard" = 0 ] || return 0
  for d in "$scope"/* "$scope"/.[!.]*; do
    [ -e "$d/specs" ] || [ -L "$d/specs" ] || continue
    [ -n "$specs" ] && [ "$d" -ef "$checkout" ] && continue # unsaved looks at this one
    list=$(find "$d/specs" ! -type d) || { echo "cannot read all of $d/specs"; continue; }
    [ -z "$list" ] || echo "$(printf '%s\n' "$list" | wc -l | tr -d ' ') file(s) in $d/specs"
  done
}

name="" checkout="" run_dir="" since="" specs="" remove=0 discard=0 project="" ws="" dry=0
while [ $# -gt 0 ]; do
  case "$1" in
    --remove) remove=1; shift; continue ;;
    --discard-specs) discard=1; shift; continue ;;
    --dry-run) dry=1; shift; continue ;;
  esac
  [ $# -ge 2 ] && [ -n "$2" ] || usage "$1 needs a value"
  case "$1" in
    --name) name="$2" ;;
    --checkout) checkout="$2" ;;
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
[ "$discard" = 0 ] || [ -z "$specs" ] || usage "--save-specs and --discard-specs exclude each other"
[ -z "$ws" ] || [[ $ws =~ ^src-[0-9]+$ ]] || usage "--ws must be src-NN (never src, the owner's checkout)"
for c in podbay-dev jq git; do command -v "$c" >/dev/null 2>&1 || usage "$c is not installed"; done
# One path from here on, however it was typed; what Pod Bay lists is resolved before it is compared.
checkout=$(cd "$checkout" && pwd -P) || usage "cannot enter the --checkout"
scope="$checkout"
if [ "$remove" = 1 ]; then
  [ -n "$project" ] && [ -n "$ws" ] || usage "--remove needs --project and --ws"
  paths=$(podbay-dev checkouts | jq -er --arg p "$project" --arg w "$ws" \
    'map(select(.project == $p and .ws == $w) | .path) | join("\n")') || usage "podbay-dev checkouts failed"
  scope=""
  while IFS= read -r p; do # the parent too: a checkout that is a symlink to elsewhere is not in this workspace
    [ "$p" -ef "$checkout" ] && [ "$(dirname "$p")" -ef "$(dirname "$checkout")" ] && scope=$(dirname "$checkout")
  done <<<"$paths"
  [ -n "$scope" ] || usage "$checkout is not a checkout of $project/$ws in podbay-dev checkouts"
fi
left=$(lost)
if [ -n "$left" ]; then
  how="save each checkout in a call without --remove, then remove with --discard-specs"
  [ -n "$specs" ] || how="save this checkout with --save-specs DIR; for others, $how (alone, it accepts the loss)"
  usage "ws-rm would delete unsaved $left"$'\n'"$how"
fi

at=$(sessions 'map(select(.name == $n)) | if . == [] then "" else .[0] | [dir][0] // error("the session has no dir") end' --arg n "$name") || fail "list sessions"
[ -z "$at" ] || at=$(real "$at")
case "$at/" in
  /) say "stop: $name is not running" ;;
  "$checkout"/*)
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
  bad=$(unsaved new)
  [ -z "$bad" ] || { say "a symlink or special file, or there already with other content: $bad"; fail save-specs; }
  step save-specs cp -R "$checkout/specs/." "$specs/"
fi
[ "$remove" = 1 ] || exit 0
say "ws-rm: podbay-dev ws-rm $project $ws"
[ "$dry" = 0 ] || exit 0
left=$(lost; [ -z "$specs" ] || unsaved)
[ -z "$left" ] || { say "not saved, written after the first check: $left"; fail "ws-rm (not called)"; }
podbay-dev ws-rm "$project" "$ws" >&2 && [ ! -e "$checkout" ] && exit 0
if [ -e "$checkout" ]; then say "ws-rm did not remove $ws; the workspace is kept, every other step is done"
else say "ws-rm failed, but $checkout is gone; look at what is left in $scope"; fi
exit 3
