#!/bin/bash
# ADR 0009 as a check: the workflow (everything tracked outside apps/) holds no Python or JS.
#
# Verifies:        no tracked file outside apps/ ends in .py .js .mjs .cjs or .ts, and no non-comment
#                  line of a tracked .sh file or of a pd-bot workflow (.github/workflows/, except the
#                  Shape Board app's pod-shape-ci.yml) runs python, python3 or node as a word.
# Does not verify: the shell inside skill markdown, or a tool reached another way (an interpreter
#                  under another name, perl). A file name like src/app.py inside a string is fine.
#
# Why: the rule was prose only, and four scripts kept calling python3 after ADR 0009; one of them
# (lint-skill-bash.sh) skipped its whole check on a machine without python3.
# Usage: bash scripts/check-no-python.sh [--root DIR]
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ "${1:-}" = "--root" ] && ROOT="${2:?--root needs a dir}"
cd "$ROOT" || exit 1
export LC_ALL=C

ALL=$(git ls-files)
[ -n "$ALL" ] || { echo "  ✗ check-no-python: no tracked files (not a git checkout?)" >&2; exit 1; }
FILES=$(printf '%s\n' "$ALL" | grep -v '^apps/')
failed=0

ext=$(printf '%s\n' "$FILES" | grep -E '\.(py|js|mjs|cjs|ts)$')
if [ -n "$ext" ]; then
  echo "  ✗ Python or JS files outside apps/ (ADR 0009: write a short bash script instead):" >&2
  printf '%s\n' "$ext" | sed 's/^/      /' >&2
  failed=1
fi

scan=$(printf '%s\n' "$FILES" | grep -E '\.sh$|^\.github/workflows/.*\.ya?ml$' | grep -v '^\.github/workflows/pod-shape-ci\.yml$')
hits=$(printf '%s\n' "$scan" | while IFS= read -r f; do
    [ -f "$f" ] || continue
    grep -nE '(^|[^A-Za-z0-9_./-])(python|python3|node)([[:space:]]|$)' "$f" \
      | grep -vE '^[0-9]+:[[:space:]]*#' | sed "s|^|$f:|"
  done)
if [ -n "$hits" ]; then
  echo "  ✗ a shell script or a workflow runs Python or Node.js (ADR 0009: use bash, jq, awk or sed):" >&2
  printf '%s\n' "$hits" | sed 's/^/      /' >&2
  failed=1
fi

[ "$failed" = 0 ] || exit 1
echo "  ✓ no Python or JS outside apps/ ($(printf '%s\n' "$scan" | wc -l | tr -d ' ') shell and workflow files scanned)"
