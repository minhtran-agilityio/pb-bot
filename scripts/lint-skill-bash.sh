#!/bin/bash
# Lint the runnable bash in skills/**/*.md: every referenced shell variable must be assigned
# in the same document, or be a known environment variable.
#
# Why this exists (PR #158, Codex P1): trimming `using-git-worktrees` deleted the section that
# assigned `path=...` while a later step still ran
# `deploy-harness.sh --target "$path"`. Every route into that step reached it with `path`
# unset, so the command expanded to `--target ""` and `deploy-harness.sh` aborted
# (`${2:?--target needs a path}`) — a fresh worktree silently got no `.claude/`, i.e. no hooks
# and no skills. Three independent review oracles missed it because they read the skill as
# policy prose; the binding is code. This lint reads it as code.
#
# Scope: `bash`/`sh` fenced blocks in skills/**/*.md, treated as ONE document per file (a skill
# is read top to bottom, so an assignment in an earlier block covers a later reference).
#
# Three checks, in order of how much they can prove:
#   1. unbound-variable (above) — whole file, always runs.
#   2. `bash -n` syntax — per block, on blocks with no placeholder.
#   3. `shellcheck -S error` — per block, same scope, only when shellcheck is installed.
#
# Blocks containing a `<placeholder>` or `[optional]` are ILLUSTRATIVE, not runnable, and are
# skipped by 2 and 3: shellcheck parses `view_plan.py <slug>` as a stdin redirection and reports
# a parse error, which is noise, not signal. Severity is pinned to `error` for the same reason —
# at default severity these doc fragments emit SC2012 ("use find instead of ls", when `ls -1t`
# is exactly what was meant) and SC2046 on a deliberately unquoted `$(git merge-base …)…HEAD`
# range. A gate that fires on correct code teaches people to ignore it.
#
# Usage: bash scripts/lint-skill-bash.sh [--root DIR]
set -u
ROOT="."
[ "${1:-}" = "--root" ] && ROOT="${2:?--root needs a dir}"
cd "$ROOT" || exit 1

export LC_ALL=C

# Variables a skill may legitimately reference without assigning: the environment it runs in.
ENV_OK="
PATH HOME PWD OLDPWD USER SHELL TMPDIR EDITOR LANG TERM IFS PS1 RANDOM SECONDS LINENO BASH_SOURCE FUNCNAME OSTYPE
DISPLAY WAYLAND_DISPLAY
CLAUDE_PROJECT_DIR CLAUDE_PLUGIN_ROOT CLAUDE_SKILL_DIR ARGUMENTS PD_BOT_SHARED_BRANCHES BRANCH_ISOLATION_REASON
SESSION_KNOWLEDGE_DIR AUTO_TEST_CMD AUTO_TEST_PATTERN FULL_ARTIFACTS
VERIFY_USER VERIFY_PASSWORD
CI GITHUB_TOKEN GH_TOKEN
"
# shell/posix; display detection (writing-plans auto-view); harness-provided; the login variables the
# owner sets for the verify stage (read by name, never assigned in a skill); common CI.

WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT
HAS_SHELLCHECK=0; command -v shellcheck >/dev/null 2>&1 && HAS_SHELLCHECK=1

# extract <md> <dir>: write each ```bash / ```sh block of <md> to <dir>/<n> (n from 1) and all blocks,
# joined by one newline, to <dir>/body. A block runs from the line after an opener that ends its line
# to the next ``` (text before that ``` on its line belongs to the block). Prints the block count.
extract() {
  awk -v dir="$2" '
    function put(f, s) { printf "%s", s > f; close(f) }
    !inb && /```(bash|sh)$/ { inb = 1; blk = ""; next }
    inb {
      i = index($0, "```")
      if (i == 0) { blk = blk $0 "\n"; next }
      blk = blk substr($0, 1, i - 1); inb = 0
      n++; put(dir "/" n, blk); body = (n == 1 ? blk : body "\n" blk)
    }
    END { if (n) put(dir "/body", body); print n + 0 }
  ' "$1"
}

# unbound <md> <body>: report each variable referenced but never bound in <body>, once, in order.
unbound() {
  awk -v p="$1" -v envok="$(printf '%s' "$ENV_OK" | tr '\n' ' ')" '
    BEGIN { n = split(envok, e, /[ \n]+/); for (i = 1; i <= n; i++) if (e[i] != "") bound[e[i]] = 1 }
    { line[NR] = $0 }
    END {
      for (k = 1; k <= NR; k++) {
        s = line[k]
        if (match(s, /^[ \t\r\f\v]*((export|local)[ \t]+|declare[ \t]+(-[A-Za-z0-9_]+[ \t]+)?)?[A-Za-z_][A-Za-z0-9_]*=/)) {
          v = substr(s, RSTART, RLENGTH); sub(/=$/, "", v); sub(/.*[ \t]/, "", v); bound[v] = 1
        }
        t = s
        while (match(t, /(^|[^A-Za-z0-9_])for[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]+in([^A-Za-z0-9_]|$)/)) {
          v = substr(t, RSTART, RLENGTH); sub(/^.*for[ \t]+/, "", v); sub(/[ \t]+in.*$/, "", v); bound[v] = 1
          t = substr(t, RSTART + 1)
        }
        t = s
        while (match(t, /(^|[^A-Za-z0-9_])read[ \t]+(-[A-Za-z0-9_]+[ \t]+)*[A-Za-z_][A-Za-z0-9_]*/)) {
          v = substr(t, RSTART, RLENGTH); sub(/^.*read[ \t]+/, "", v)
          while (sub(/^-[A-Za-z0-9_]+[ \t]+/, "", v)) {}
          bound[v] = 1; t = substr(t, RSTART + 1)
        }
      }
      for (k = 1; k <= NR; k++) {
        t = line[k]
        while (match(t, /\$\{?[A-Za-z_][A-Za-z0-9_]*/)) {
          v = substr(t, RSTART + 1, RLENGTH - 1); sub(/^\{/, "", v); t = substr(t, RSTART + RLENGTH)
          if (v in bound) continue
          printf "  ✗ %s: `$%s` is referenced in a bash block but never assigned (block-line %d). Assign it, derive it inline, or add it to ENV_OK in scripts/lint-skill-bash.sh if it is genuinely environmental.\n", p, v, k > "/dev/stderr"
          bound[v] = 1; bad = 1
        }
      }
      exit bad
    }
  ' "$2"
}

# The skill docs in path order (a folder before a sibling whose name extends it, as a path sorts).
DOCS=$(find plugins/pd-bot/skills -name '*.md' -type f | tr '/' '\001' | sort | tr '\001' '/')
if [ -z "$DOCS" ]; then echo "  ✗ skill-bash lint: no skill docs found under plugins/pd-bot/skills (is find on PATH?)" >&2; exit 1; fi

# 1. Unbound variables, whole file: each doc with a bash block gets a folder WORK/<n> of its blocks.
failed=0; checked=0
LIST="$WORK/list"; : > "$LIST"
for p in $DOCS; do
  d="$WORK/$((checked + 1))"; mkdir "$d"
  if [ "$(extract "$p" "$d")" -eq 0 ]; then rmdir "$d"; continue; fi
  checked=$((checked + 1)); printf '%s\t%s\n' "$d" "$p" >> "$LIST"
  unbound "$p" "$d/body" || failed=1
done

# 2 and 3. bash -n and shellcheck -S error, per runnable block. A block carrying `<placeholder>` or
# `[optional]` is documentation, not a script; comment-only lines do not count (`# see <type>/<slug>`).
runnable=0; skipped=0
while IFS="$(printf '\t')" read -r d p; do
  idx=1
  while [ -f "$d/$idx" ]; do
    b="$d/$idx"
    if grep -v '^[[:space:]]*#' "$b" | grep -Eq '<[a-z][-a-z0-9_. ]*>|\[[a-z][-a-z0-9_.]*\]'; then
      skipped=$((skipped + 1)); idx=$((idx + 1)); continue
    fi
    runnable=$((runnable + 1))
    f="$d/block$idx.sh"; { printf '#!/bin/bash\n'; cat "$b"; } > "$f"
    if ! err=$(bash -n "$f" 2>&1); then
      echo "  ✗ $p block #$idx: bash syntax error" >&2
      printf '%s\n' "$err" | awk -v f="$f" -v r="$p #$idx" '{ while ((i = index($0, f)) > 0) $0 = substr($0, 1, i - 1) r substr($0, i + length(f)); print }' \
        | sed -e '/./,$!d' | sed -n '1,3p' | sed 's/^/      /' >&2
      failed=1
    fi
    if [ "$HAS_SHELLCHECK" = 1 ]; then
      out=$(shellcheck -S error -f gcc "$f")
      if [ -n "$out" ]; then
        printf '%s\n' "$out" | sed 's/^[^:]*:[^:]*:[^:]*://; s/^[[:space:]]*//' | while IFS= read -r l; do
          echo "  ✗ $p block #$idx: $l" >&2
        done
        failed=1
      fi
    fi
    idx=$((idx + 1))
  done
done < "$LIST"

if [ "$failed" = 1 ]; then
  printf '\n  skill-bash lint: problems in runnable skill blocks.\n' >&2
  exit 1
fi
if [ "$HAS_SHELLCHECK" = 1 ]; then sc="shellcheck -S error"; else sc="shellcheck absent — syntax only"; fi
echo "  ✓ skill-bash lint: $checked doc(s), $runnable runnable block(s) checked ($skipped illustrative skipped); no unbound vars, $sc clean"
