#!/bin/bash
# Doc-truth lint: the core docs must not reference paths that do not exist, and the
# hooks/README.md hook table must agree with plugins/pd-bot/hooks/hooks.json. Mechanizes the
# manual docs-vs-code audit (PR #9 and PR #10 were both drift-repair PRs — this makes
# the third drift a CI failure instead of a human re-audit).
#
# What is checked
#   1. Markdown link targets `](path)` in the core docs — always checked unless a URL.
#   2. Backticked tokens containing `/` whose first segment is a known repo root —
#      prose mentions of paths. Unknown roots (example paths, upstream repo slugs) are
#      out of scope. Placeholders (<>, *, [], {}, $) and specs/ (gitignored by design)
#      are skipped. `.claude/...` is a consumer's own folder and is stripped.
#      A path not found at the root is also tried under plugins/pd-bot/, as skills/<path>
#      and as skills/*/<path>
#      (per-skill docs reference their own files relative to the skill dir).
#   3. hooks/README.md hook table: every `hook.sh` row exists in plugins/pd-bot/hooks/; ✅ rows
#      are registered in hooks/hooks.json, ⬜ rows are not; every hooks/*.sh appears in the
#      table; every script hooks.json registers exists; the repo's .claude/settings.json wires no hooks.
#   4. Plugin docs: each backticked path in plugins/pd-bot/**/*.md resolves inside the plugin.
#
# Known limitations: bare tokens without a slash (e.g. `.mcp.json`) are only caught
# when written as markdown links; code-block contents are scanned like prose.
set -u
cd "$(dirname "$0")/.." || exit 1

# Scope: the docs an agent actually loads. The plugin's rules/*.md and agents/*.md reach every
# execution subagent, so a dangling path there misleads exactly as much as one in CLAUDE.md.
# nullglob so an empty folder yields no entries instead of a literal glob that would then be
# reported as a missing doc.
PLUGIN=plugins/pd-bot
shopt -s nullglob
DOCS=(CLAUDE.md README.md AGENTS.md $PLUGIN/skills/README.md $PLUGIN/agents/*.md $PLUGIN/rules/*.md)
shopt -u nullglob
KNOWN_ROOTS="plugins skills rules hooks docs templates agents scripts tests .github .claude"
FAILED=0
err() { printf '  ✗ %s\n' "$1"; FAILED=1; }

check_path() { # check_path <doc> <raw-path>
  local doc="$1" p="$2"
  p="${p#./}"
  case "$p" in
    ''|http://*|https://*|mailto:*|'~'*) return ;;
    *'<'*|*'>'*|*'*'*|*'{'*|*'['*|*'$'*|*'…'*) return ;;   # placeholders / globs / vars
    specs/*) return ;;                                      # local-only by design
    docs|docs/*) return ;;                                  # local-only (gitignored); plugin docs mean a consumer's docs/
    agents/PROJECT.md) return ;;                            # legacy file of a consuming project
    .claude/*) return ;;                                    # a consumer's own .claude/ folder: not in this repo
  esac
  [ -e "$p" ] && return
  # Docs inside the plugin cite plugin paths relative to the plugin root or a skill dir.
  [ -e "$PLUGIN/$p" ] && return
  [ -e "$PLUGIN/skills/$p" ] && return
  compgen -G "$PLUGIN/skills/*/$p" >/dev/null 2>&1 && return
  err "$doc references missing path: $p"
}

# ---- 1+2: path references in core docs ----
for doc in "${DOCS[@]}"; do
  [ -f "$doc" ] || { err "core doc missing: $doc"; continue; }

  # markdown link targets — checked regardless of shape (minus URLs/anchors)
  while IFS= read -r p; do
    case "$p" in '#'*) continue ;; esac
    check_path "$doc" "$p"
  done < <(grep -oE '\]\([^)]+\)' "$doc" | sed -E 's/^\]\(//; s/\)$//' | sort -u)

  # backticked slash-tokens — only when the first segment is a known repo root
  while IFS= read -r p; do
    local_first="${p%%/*}"
    case " $KNOWN_ROOTS " in
      *" $local_first "*) check_path "$doc" "$p" ;;
    esac
  done < <(grep -oE '`[^` ]*/[^` ]*`' "$doc" | tr -d '`' | sort -u)
done

# ---- 3: hooks/README.md hook table vs the plugin's hooks/ vs hooks/hooks.json ----
HOOKS_JSON=$PLUGIN/hooks/hooks.json
HOOKS_DOC=$PLUGIN/hooks/README.md
REGISTERED=""
if [ -f "$HOOKS_JSON" ]; then
  # Script names the plugin registers: every ".sh" word in a hook command or its args.
  REGISTERED=$(jq -r '.hooks[]?[]?.hooks[]? | (.command // empty), (.args[]? // empty)' "$HOOKS_JSON" 2>/dev/null \
    | grep -oE '[A-Za-z0-9_./${}-]+\.sh' | sed -E 's#.*/##' | sort -u)
else
  err "$HOOKS_JSON is missing"
fi
TABLE_HOOKS=$([ -f "$HOOKS_DOC" ] && grep -oE '^\| `[a-z0-9_-]+\.sh`' "$HOOKS_DOC" | tr -d '|` ')
[ -f "$HOOKS_DOC" ] || err "$HOOKS_DOC is missing"
for h in $TABLE_HOOKS; do
  [ -f "$PLUGIN/hooks/$h" ] || err "hook table references missing $PLUGIN/hooks/$h"
  row=$(grep -E "^\| \`$h\`" "$HOOKS_DOC")
  if echo "$row" | grep -q '✅'; then
    echo "$REGISTERED" | grep -qx "$h" || err "hook table says '$h' is wired but it is not in $HOOKS_JSON"
  else
    echo "$REGISTERED" | grep -qx "$h" && err "hook table says '$h' is dormant but $HOOKS_JSON registers it"
  fi
done
for f in $PLUGIN/hooks/*.sh; do
  [ -f "$f" ] || continue
  h=$(basename "$f")
  echo "$TABLE_HOOKS" | grep -qx "$h" || err "$PLUGIN/hooks/$h exists but is missing from the hook table"
done
for h in $REGISTERED; do
  [ -f "$PLUGIN/hooks/$h" ] || err "$HOOKS_JSON registers a script that does not exist: $h"
done
# A hook wired in both the plugin and the repo's .claude/settings.json would run twice.
if [ -f .claude/settings.json ] && jq -e '(.hooks // {}) | length > 0' .claude/settings.json >/dev/null 2>&1; then
  err ".claude/settings.json wires hooks; the plugin's hooks.json already does, so each would run twice"
fi

# ---- 4: plugin-side truth — lint the plugin tree, which is what a consumer receives ----
# Checks 1-2 resolve a path against the whole repo, so a plugin doc naming a file that exists
# only in the repo (scripts/run-tests.sh, docs/...) would pass while it is dangling in every
# consuming repo. Here each plugin doc is checked against the plugin tree alone.
# `${CLAUDE_PLUGIN_ROOT}/x` resolves from the plugin root and `${CLAUDE_SKILL_DIR}/x` from the
# skill's own folder. A doc MAY cite a repo-only path if the citation says "harness repo" or
# "harness checkout" within a line of it.
if [ "${SKIP_PLUGIN_LINT:-0}" != "1" ] && [ -d "$PLUGIN" ]; then
  # plugin_paths <doc> <rel> <skill-folder or "">: print "<rel>:<line>\t<path>" for each path a backtick
  # span of <doc> names under a plugin root (skills/, rules/, hooks/, agents/, templates/, workflows/,
  # scripts/). A line within one line of "harness repo" or "harness checkout" is skipped. A path
  # starts after a character that cannot be part of a path, and ends in .md .py .sh .json .ini .yml.
  plugin_paths() {
    LC_ALL=C awk -v rel="$2" -v skill="$3" '
      function repl(s, a, b,   i, o) { o = ""; while ((i = index(s, a)) > 0) { o = o substr(s, 1, i - 1) b; s = substr(s, i + length(a)) } return o s }
      { L[NR] = $0 }
      END {
        bt = "`"
        for (i = 1; i <= NR; i++) {
          w = L[i]; if (i > 1) w = L[i - 1] " " w; if (i < NR) w = w " " L[i + 1]
          if (index(w, "harness repo") || index(w, "harness checkout")) continue
          s = L[i]
          while (match(s, /`[^`]+`/)) {
            span = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH)
            span = repl(span, "${CLAUDE_PLUGIN_ROOT}/", "")
            if (index(span, "${CLAUDE_SKILL_DIR}/")) { if (skill == "") continue; span = repl(span, "${CLAUDE_SKILL_DIR}/", skill "/") }
            t = " " span
            while (match(t, /[^A-Za-z0-9_.\/-][A-Za-z0-9_.][A-Za-z0-9_.\/-]*\.(md|py|sh|json|ini|yml)/)) {
              p = substr(t, RSTART + 1, RLENGTH - 1); t = substr(t, RSTART + RLENGTH)
              if (p !~ /^(skills|rules|hooks|agents|templates|workflows|scripts)\// || index(p, "<")) continue
              if (p == "foo.py" || p == "plan.md" || p == "kb-embedding/voyage.md" || p == "agents/PROJECT.md") continue
              printf "%s:%d\t%s\n", rel, i, p
            }
          }
        }
      }' "$1"
  }
  # The last line of a doc that ends in a newline is an empty line too (as a split on newlines reads it):
  # it only matters as the "next line" of the last one, and an empty line adds no "harness" text.
  # A function, not inline: bash 3.2 (macOS) cannot parse a `case` pattern inside $( ).
  plugin_docs() {
    local doc rel s skill
    find "$PLUGIN" -name '*.md' -type f | while IFS= read -r doc; do
      rel=${doc#"$PLUGIN"/}
      case "/$rel" in */tests/*) continue ;; esac   # skills/*/tests/ hold dev fixtures, not instructions
      skill=""; case "$rel" in skills/*/*) s=${rel#skills/}; skill="skills/${s%%/*}" ;; esac
      plugin_paths "$doc" "$rel" "$skill"
    done
  }
  plugin_out=$(plugin_docs | while IFS="$(printf '\t')" read -r at p; do
      [ -e "$PLUGIN/$p" ] || printf '%s -> %s\n' "$at" "$p"
    done | LC_ALL=C sort -u)
  if [ -n "$plugin_out" ]; then
    while IFS= read -r line; do
      err "plugin tree: $line does not exist in the plugin (a consuming repo would not have it; say 'harness repo' nearby if it is repo-only)"
    done <<< "$plugin_out"
  fi
fi

# ---- 5: every skill a doc names is a skill of the plugin ----
# A removed or renamed skill must not stay a target (pd-uat, merged into pd-verify by ADR 0010).
# Spellings: `pd-bot:pd-<name>` (with or without a leading /) anywhere, and a backticked bare
# `pd-<name>` or `/pd-<name>`. `pd-bot` and `pd-bot-*` are the plugin's own names, not skills.
skill_docs() {
  local doc
  for doc in "${DOCS[@]}"; do [ -f "$doc" ] && printf '%s\n' "$doc"; done
  [ -d "$PLUGIN" ] && find "$PLUGIN" -name '*.md' -type f ! -path '*/tests/*'
}
# A function, not inline: bash 3.2 (macOS) cannot parse a `case` pattern inside $( ).
missing_skills() {
  local hit file rest line name
  while IFS= read -r hit; do
    file=${hit%%:*}; rest=${hit#*:}; line=${rest%%:*}
    name=${hit##*:}; name=${name#\`}; name=${name%\`}; name=${name#/}
    case "$name" in pd-bot|pd-bot-*) continue ;; esac
    [ -f "$PLUGIN/skills/$name/SKILL.md" ] || printf '%s:%s names skill %s\n' "$file" "$line" "$name"
  done
}
skill_out=$(skill_docs | LC_ALL=C sort -u | while IFS= read -r doc; do
    grep -HnoE 'pd-bot:pd-[a-z0-9-]*[a-z0-9]|`/?pd-[a-z0-9-]*[a-z0-9]`' "$doc" 2>/dev/null
  done | missing_skills | LC_ALL=C sort -u)
if [ -n "$skill_out" ]; then
  while IFS= read -r line; do
    err "$line, which is not in $PLUGIN/skills/"
  done <<< "$skill_out"
fi

if [ "$FAILED" -eq 0 ]; then
  echo "  ✓ doc-truth lint: doc paths exist; plugin docs resolve inside the plugin; hook table matches hooks.json; named skills exist"
  exit 0
fi
exit 1
