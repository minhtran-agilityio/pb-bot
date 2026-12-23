#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-heavy.sh: each case has its own HOME, so its own lock.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-heavy.sh"
export PD_BOT_HEAVY_POLL=0.1 PD_BOT_HEAVY_WAIT=20
unset PD_BOT_HEAVY_HOLDER
newhome() { HOME=$(mktemp -d); export HOME; _CLEANUP_DIRS+=("$HOME"); W=$HOME; }
heavy() { bash "$SCRIPT" -- "$@"; }
await() { local i=0; while [ ! -e "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; }
# job <name>: a command that logs its start and end, with a pause between
job() { heavy bash -c 'echo "start $1" >>"$2"; touch "$2.$1"; sleep 0.3; echo "end $1" >>"$2"' _ "$1" "$W/log"; }
# serial <count>: the log holds <count> runs and no two overlap
serial() { awk -v want="$1" '$1=="start"{if(open!="")bad=1; open=$2; n++} $1=="end"{if(open!=$2)bad=1; open=""} END{exit !(n==want && !bad)}' "$W/log"; }
dead_lock() { mkdir -p "$HOME/.pd-bot-heavy"; sh -c : & local p=$!; wait $p; ln -s "$p /gone" "$HOME/.pd-bot-heavy/1"; }

t "the command's arguments and exit status pass through"
newhome
out=$(heavy bash -c 'printf "%s|" "$@"; exit 7' _ "a b" c); rc=$?
if [ "$rc" -eq 7 ] && [ "$out" = "a b|c|" ]; then pass; else fail "rc=$rc out=$out"; fi

t "usage errors exit 2"
bash "$SCRIPT" true >/dev/null 2>&1; a=$?; bash "$SCRIPT" -- >/dev/null 2>&1; b=$?
if [ "$a$b" = 22 ]; then pass; else fail "got $a $b"; fi

t "two runs take turns and the second names the holder"
newhome
job one & await "$W/log.one"; job two 2>"$W/err"; wait
if serial 2 && grep -q 'waiting for pid [0-9]* in /' "$W/err"; then pass; else fail "log=$(tr '\n' ' ' <"$W/log") err=$(cat "$W/err")"; fi

t "several waiters take over a dead holder's lock one at a time"
newhome; dead_lock
for i in 1 2 3 4; do job "$i" 2>/dev/null & done; wait
if serial 4; then pass; else fail "log=$(tr '\n' ' ' <"$W/log")"; fi

t "after the wait limit: exit 75, a message, and the command never ran"
newhome
heavy bash -c 'touch "$1"; sleep 2' _ "$W/held" & await "$W/held"
PD_BOT_HEAVY_WAIT=1 heavy touch "$W/ran" 2>"$W/err"; rc=$?
if [ "$rc" -eq 75 ] && [ ! -e "$W/ran" ] && grep -q 'did not run' "$W/err"; then pass; else fail "rc=$rc err=$(cat "$W/err")"; fi
wait

t "a command that calls the script again does not wait for itself"
newhome
PD_BOT_HEAVY_WAIT=1 heavy bash "$SCRIPT" -- true 2>/dev/null; rc=$?
if [ "$rc" -eq 0 ]; then pass; else fail "rc=$rc"; fi

for sig in INT:130 TERM:143 HUP:129; do
  t "${sig%:*} stops the command and its children, and releases the lock"
  newhome
  set -m   # a background job of a script ignores INT without job control
  bash "$SCRIPT" -- bash -c 'sleep 30 & echo $! >"$1.tmp"; mv "$1.tmp" "$1"; wait' _ "$W/pid" & p=$!
  set +m
  await "$W/pid"; kill -"${sig%:*}" "$p"; wait "$p"; rc=$?
  sleep 0.2
  PD_BOT_HEAVY_WAIT=1 heavy true 2>/dev/null; next=$?
  if [ "$rc" -eq "${sig#*:}" ] && [ "$next" -eq 0 ] && ! kill -0 "$(cat "$W/pid")" 2>/dev/null; then pass
  else fail "rc=$rc next=$next"; fi
done


t "a waiter says how many others wait, again when that changes, and no marker stays"
newhome
heavy bash -c 'touch "$1.held"; while [ ! -e "$1.go" ]; do sleep 0.1; done' _ "$W/h" & await "$W/h.held"
said() { local i=0; while ! grep -q "$2" "$1" 2>/dev/null && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; }
heavy true 2>"$W/a" & said "$W/a" 'others waiting: 0'
heavy true 2>"$W/b" & said "$W/b" 'others waiting: 1'; said "$W/a" 'others waiting: 1'
touch "$W/h.go"; wait
left=$(ls "$HOME/.pd-bot-heavy" | grep -c '^w\.')
if grep -q 'others waiting: 0' "$W/a" && grep -q 'others waiting: 1' "$W/a" && grep -q 'others waiting: 1' "$W/b" && [ "$left" = 0 ]; then pass
else fail "a=$(cat "$W/a") b=$(cat "$W/b") left=$left"; fi

t "a dead waiter is not counted and its marker goes; a waiter that gave up leaves none"
newhome
heavy bash -c 'touch "$1"; sleep 2' _ "$W/held" & await "$W/held"
sh -c : & dead=$!; wait $dead; ln -s /gone "$HOME/.pd-bot-heavy/w.$dead"
PD_BOT_HEAVY_WAIT=1 heavy true 2>"$W/err"; rc=$?
left=$(ls "$HOME/.pd-bot-heavy" | grep -c '^w\.')
if [ "$rc" -eq 75 ] && grep -q 'others waiting: 0' "$W/err" && [ "$left" = 0 ]; then pass; else fail "rc=$rc left=$left err=$(cat "$W/err")"; fi
wait

finish
