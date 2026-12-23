#!/bin/bash
# Make heavy runs (full test suites) on one machine take turns: one lock per user, all projects.
#
#   fleet-heavy.sh -- <command> [args]
#
# Exit status: the command's; 75 when the wait limit passed (the command did not run); 130 / 143 /
# 129 on INT / TERM / HUP; 2 on a usage error. The command gets no terminal input.
# PD_BOT_HEAVY_WAIT: wait limit in seconds (3600). PD_BOT_HEAVY_POLL: seconds between tries (5).
#
# The lock is $HOME/.pd-bot-heavy: numbered symlinks, the highest one is the lock ("<pid> <dir>"
# held, "free" released). A turn is taken by creating the next number, which only one waiter can
# do, so a dead holder's lock is taken over without anyone deleting it.
# Does not cover: a reused pid (read as a live holder until the wait limit), or a command that
# outlives a wrapper killed with KILL.
set -u
[ "${1:-}" = -- ] && [ $# -ge 2 ] || { echo "usage: fleet-heavy.sh -- <command> [args]" >&2; exit 2; }
shift
L="$HOME/.pd-bot-heavy"; mkdir -m 700 "$L" 2>/dev/null; [ -d "$L" ] || exit 1
limit=${PD_BOT_HEAVY_WAIT:-3600}; child="" said=""

top() { n=0; for f in "$L"/*; do f=${f##*/}; case $f in *[!0-9]*) ;; *) [ "$f" -gt "$n" ] && n=$f ;; esac; done
  held=$(readlink "$L/$n" 2>/dev/null); pid=${held%% *}; }
# A waiter marks itself with w.<pid>, only for the count in its message; a dead one is removed by the next.
others() { o=0; for f in "$L"/w.*; do [ -L "$f" ] && [ "${f##*.}" != $$ ] || continue
  if kill -0 "${f##*.}" 2>/dev/null; then o=$((o + 1)); else rm -f "$f"; fi; done; }
release() { rm -f "$L/w.$$"; top; [ "$pid" = $$ ] && ln -s free "$L/$((n + 1))"; }
stop() { trap '' INT TERM HUP; [ -n "$child" ] && { kill -TERM -- "-$child" 2>/dev/null; wait "$child"; } 2>/dev/null; exit "$1"; }

top
# Already inside our own turn (the command calls this script again): do not wait for ourselves.
[ -n "$held" ] && [ "$pid" = "${PD_BOT_HEAVY_HOLDER:-}" ] && exec "$@"
trap release EXIT; trap 'stop 130' INT; trap 'stop 143' TERM; trap 'stop 129' HUP
while :; do
  top
  if [ "$n" = 0 ] || [ "$held" = free ] || { [ -n "$held" ] && ! kill -0 "$pid" 2>/dev/null; }; then
    mine=$((n + 1))
    if ln -s "$$ $PWD" "$L/$mine" 2>/dev/null; then
      top; [ "$n" = "$mine" ] && break
      rm -f "$L/$mine"   # an older number than the current lock: we looked too long ago
    fi
  elif [ -n "$held" ]; then
    [ -L "$L/w.$$" ] || ln -s waiting "$L/w.$$" 2>/dev/null
    others
    [ "$held $o" = "$said" ] || { echo "fleet-heavy: waiting for pid $pid in ${held#* } (others waiting: $o)" >&2; said="$held $o"; }
  fi
  [ "$SECONDS" -lt "$limit" ] || { echo "fleet-heavy: gave up after ${limit}s; the command did not run" >&2; exit 75; }
  sleep "${PD_BOT_HEAVY_POLL:-5}"
done
rm -f "$L/w.$$"
for f in "$L"/*; do [ "${f##*/}" -lt "$mine" ] 2>/dev/null && rm -f "$f"; done

export PD_BOT_HEAVY_HOLDER=$$
set -m   # own process group, so that a signal reaches everything the command started
"$@" &
child=$!
wait "$child"
