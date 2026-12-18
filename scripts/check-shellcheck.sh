#!/bin/bash
# Run shellcheck over the harness shell scripts. CI and a contributor run the same file list and,
# when they install it with scripts/install-shellcheck.sh, the same shellcheck version.
#
# Verifies:        shellcheck exits 0 for plugins/pd-bot/hooks/*.sh, plugins/pd-bot/scripts/*.sh,
#                  the three scripts/check-plugin-*.sh, and scripts/release.sh, scripts/release-tag.sh
#                  scripts/release-guard.sh, scripts/check-pod-shape-ds.sh and
#                  scripts/install-shellcheck.sh and scripts/stop-check.sh.
# Does not verify: any other shell file, or the shell inside skill markdown (see
#                  lint-skill-bash.sh).
#
# Without shellcheck it prints one skip line and exits 0, so a contributor is not blocked. CI sets
# REQUIRE_SHELLCHECK=1, which turns that skip into a failure: a gate that quietly vanishes when
# the install breaks is no gate. Same convention as REQUIRE_CLAUDE_CLI=1.
#
# Version: scripts/shellcheck-version pins it. Versions disagree on this tree (0.9.0 reports SC2317
# where 0.11.0 is clean), so a different version warns, and fails under REQUIRE_SHELLCHECK=1.
set -u
cd "$(dirname "$0")/.." || exit 1

if ! command -v shellcheck >/dev/null 2>&1; then
  if [ "${REQUIRE_SHELLCHECK:-}" = 1 ]; then
    echo "  ✗ shellcheck: not installed and REQUIRE_SHELLCHECK=1" >&2
    exit 1
  fi
  echo "  skip — shellcheck not installed; CI will fail this"
  exit 0
fi

want=$(cat scripts/shellcheck-version); want=${want#v}
have=$(shellcheck --version | sed -n 's/^version: //p')
if [ "$have" != "$want" ]; then
  msg="shellcheck $have is not the pinned $want; install it with: PATH=\"\$(bash scripts/install-shellcheck.sh):\$PATH\""
  if [ "${REQUIRE_SHELLCHECK:-}" = 1 ]; then echo "  ✗ $msg" >&2; exit 1; fi
  echo "  ! $msg" >&2
fi

shellcheck --version
shellcheck plugins/pd-bot/hooks/*.sh plugins/pd-bot/scripts/*.sh \
  scripts/check-plugin-install.sh scripts/check-plugin-version.sh scripts/check-plugin-validate.sh \
  scripts/release.sh scripts/release-tag.sh scripts/release-guard.sh scripts/check-pod-shape-ds.sh \
  scripts/install-shellcheck.sh scripts/stop-check.sh
