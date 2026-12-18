#!/bin/bash
# The repo's own "stopCheck" (.claude/pd-bot.json, run by hooks/stop-check.sh when a worker stops):
# the L1 lints that scripts/run-tests.sh runs, plus the hook test of each changed hook.
# Quick on purpose; the whole suite still runs once before the PR (CLAUDE.md "Run and test").
# Does not run: the other suites, shellcheck (needs the pinned version).
set -u
cd "$(dirname "$0")/.." || exit 1
RC=0
for lint in lint-doc-truth lint-adr-paths lint-skill-bash check-hook-root-source check-no-python \
            check-plugin-validate check-plugin-version check-md-links check-allowed-tools; do
  bash "scripts/$lint.sh" >/dev/null 2>&1 || { echo "FAIL scripts/$lint.sh"; bash "scripts/$lint.sh" 2>&1 | tail -n 15; RC=1; }
done
# Changed files: uncommitted, plus commits the base lacks when origin/main is known.
base=$(git rev-parse --verify -q origin/main 2>/dev/null || echo HEAD)
changed=$( { git diff --name-only "$base" 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } | sort -u)
for f in $changed; do
  case "$f" in
    plugins/pd-bot/hooks/*.sh) name=$(basename "$f" .sh); t="tests/hooks/$name.test.sh" ;;
    tests/hooks/*.test.sh) t="$f" ;;
    *) continue ;;
  esac
  [ -f "$t" ] || continue
  bash "$t" >/dev/null 2>&1 || { echo "FAIL $t"; bash "$t" 2>&1 | tail -n 15; RC=1; }
done
exit "$RC"
