#!/bin/bash
# Test entry point — run everything CI runs:
#   L1  syntax (bash -n) and repo lints
#   L2  hook contract tests          (tests/hooks/*.test.sh)
#   L3  script integration tests     (tests/scripts/*.test.sh)
# Usage: bash scripts/run-tests.sh
set -u
cd "$(dirname "$0")/.." || exit 1
FAILED=0
# Every failure is also recorded here and reprinted at the end, so a red run names what
# failed instead of leaving it to be found in ~1000 lines of output.
FAILED_STEPS=()
fail() { FAILED=1; FAILED_STEPS+=("$1"); }
STEP_LOG="$(mktemp)"
# Suites run through a pipe; keep colour on a terminal.
if [ -t 1 ]; then export PD_BOT_TEST_COLOR=1; fi
ESC="$(printf '\033')"
# record_details <ERE>: add each STEP_LOG line matching the marker <ERE>, minus the marker, to
# the summary. Colour codes are removed first so they cannot hide a marker.
record_details() {
  local line found=0
  while IFS= read -r line; do
    found=1
    FAILED_STEPS+=("    ${line:-(unnamed case)}")
  done < <(sed "s/${ESC}\[[0-9;]*m//g" "$STEP_LOG" | grep -E "$1" | sed -E "s/$1//")
  [ "$found" -eq 1 ] || FAILED_STEPS+=("    (no case names found; see the log above)")
}

echo "== L1: syntax =="
for f in plugins/pd-bot/hooks/*.sh plugins/pd-bot/scripts/*.sh scripts/*.sh tests/lib.sh tests/*/*.test.sh; do
  bash -n "$f" || { echo "  ✗ syntax: $f"; fail "syntax: $f"; }
done
echo "  ✓ bash -n clean"

for lint in lint-doc-truth lint-adr-paths lint-skill-bash check-hook-root-source check-no-python \
            check-plugin-validate check-plugin-version check-md-links check-allowed-tools; do
  echo "== L1: $lint =="
  bash "scripts/$lint.sh" || fail "scripts/$lint.sh"
done

# Suites are hermetic (each works in its own mktemp repo — see tests/lib.sh), so they run
# in parallel. Each writes its own log, replayed below in glob order so output reads as if
# serial. PD_BOT_TEST_JOBS=1 restores a serial run; PD_BOT_SKIP_SUITES (space-separated
# paths) skips suites the caller already ran.
SUITE_JOBS="${PD_BOT_TEST_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}"
SUITE_OUT="$(mktemp -d)"; trap 'rm -rf "$STEP_LOG" "$SUITE_OUT"' EXIT
SUITES=()
for suite in tests/hooks/*.test.sh tests/scripts/*.test.sh; do
  case " ${PD_BOT_SKIP_SUITES:-} " in
    *" $suite "*) echo ""; echo "== $suite =="; echo "  skip — listed in PD_BOT_SKIP_SUITES" ;;
    *) SUITES+=("$suite") ;;
  esac
done
echo ""
echo "== L2/L3: ${#SUITES[@]} suites, $SUITE_JOBS parallel jobs =="
# shellcheck disable=SC2016
printf '%s\n' "${SUITES[@]}" | xargs -P "$SUITE_JOBS" -I{} bash -c \
  'key=$(printf %s "$1" | tr / _); bash "$1" >"$2/$key.log" 2>&1; echo $? >"$2/$key.rc"' _ {} "$SUITE_OUT"
for suite in "${SUITES[@]}"; do
  key="$(printf %s "$suite" | tr / _)"
  echo ""
  echo "== $suite =="
  cat "$SUITE_OUT/$key.log" 2>/dev/null
  cp "$SUITE_OUT/$key.log" "$STEP_LOG" 2>/dev/null || : > "$STEP_LOG"
  if [ "$(cat "$SUITE_OUT/$key.rc" 2>/dev/null)" != 0 ]; then
    fail "$suite"
    record_details '^  (FAIL  |not ok )'
  fi
done

echo ""
if [ "$FAILED" -eq 0 ]; then
  echo "ALL GREEN"
else
  echo "FAILURES:"
  printf '  %s\n' "${FAILED_STEPS[@]}"
fi
exit "$FAILED"
