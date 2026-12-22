#!/bin/bash
# The repo's own "stopCheck" (.claude/pd-bot.json, run by hooks/stop-check.sh when a worker stops):
# the L1 lints that scripts/run-tests.sh runs, plus the hook test of each changed hook, once each.
# Quick on purpose; CI runs the whole suite on the PR, and a session runs it once only when no CI does.
# Does not run: the other suites, shellcheck (needs the pinned version).
# A hook test starts real hooks. Two things keep that from starting this script again without end:
# a run inside a run exits at once, and the tests do not inherit CLAUDE_PROJECT_DIR, which would
# point their hooks at this repo.
set -u
[ -z "${PD_BOT_IN_STOP_CHECK:-}" ] || exit 0
export PD_BOT_IN_STOP_CHECK=1
cd "$(dirname "$0")/.." || exit 1
unset CLAUDE_PROJECT_DIR
RC=0
for lint in lint-doc-truth lint-adr-paths lint-skill-bash check-hook-root-source check-no-python \
            check-plugin-validate check-plugin-version check-md-links check-allowed-tools; do
  bash "scripts/$lint.sh" >/dev/null 2>&1 || { echo "FAIL scripts/$lint.sh"; bash "scripts/$lint.sh" 2>&1 | tail -n 15; RC=1; }
done
# Changed files: uncommitted, plus commits the base lacks when origin/main is known.
base=$(git rev-parse --verify -q origin/main 2>/dev/null || echo HEAD)
changed=$( { git diff --name-only "$base" 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } | sort -u)
tests=""
log=$(mktemp) || log=/dev/null
trap '[ "$log" = /dev/null ] || rm -f "$log"' EXIT
for f in $changed; do
  case "$f" in
    plugins/pd-bot/hooks/*.sh) name=$(basename "$f" .sh); tests="$tests tests/hooks/$name.test.sh" ;;
    tests/hooks/*.test.sh) tests="$tests $f" ;;
  esac
done
# shellcheck disable=SC2086 # the list is split into its names on purpose
for t in $(printf '%s\n' $tests | sort -u); do
  [ -f "$t" ] || continue
  bash "$t" >"$log" 2>&1 || { echo "FAIL $t"; tail -n 15 "$log"; RC=1; }
done
exit "$RC"
