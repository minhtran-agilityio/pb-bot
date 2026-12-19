#!/bin/bash
# Contract tests for scripts/lint-doc-truth.sh.
#
# The scope cases are the point: agents/*.md and rules/*.md were NOT linted until
# PR #121, which is how stale `skills/pd-xia2/PROJECT.md` pointers survived in agents/
# (found by hand in PR #119). These tests are the regression guard against a future
# edit narrowing DOCS back to the four top-level docs.
source "$(dirname "$0")/../lib.sh"

LINT="$ROOT/scripts/lint-doc-truth.sh"

# A minimal repo the lint can run against: one wired hook, a CLAUDE.md table row
# describing it, and a plugin hooks.json registering it. Anything the lint's part-3
# hook-table check needs, and nothing else.
lint_repo() {
  local d; d=$(mktemp -d); _CLEANUP_DIRS+=("$d")
  P="$d/plugins/pd-bot"
  mkdir -p "$d/scripts" "$P/hooks" "$P/agents" "$P/rules" "$P/skills"
  cp "$LINT" "$d/scripts/"
  printf '#!/bin/bash\nexit 0\n' > "$P/hooks/demo.sh"
  printf '# demo\n' > "$d/CLAUDE.md"
  cat > "$P/hooks/README.md" <<'MD'
# demo

| Hook | Trigger | Action | Wired |
|---|---|---|---|
| `demo.sh` | PreToolUse | demo | ✅ |
MD
  cat > "$P/hooks/hooks.json" <<'JSON'
{"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"bash","args":["${CLAUDE_PLUGIN_ROOT}/hooks/demo.sh"]}]}]}}
JSON
  : > "$d/README.md"
  : > "$d/AGENTS.md"
  : > "$P/skills/README.md"
  echo "$d"
}

run_lint() { OUT=$(cd "$1" && bash scripts/lint-doc-truth.sh 2>&1); RC=$?; }

t "baseline fixture is clean (exit 0)"
r=$(lint_repo)
run_lint "$r"
assert_rc 0

t "SCOPE: a dangling path in rules/*.md is caught (regression guard for DOCS)"
r=$(lint_repo)
printf 'See `rules/nope.md` for details.\n' > "$r/plugins/pd-bot/rules/behavior.md"
run_lint "$r"
assert_rc_contains 1 "rules/nope.md"

t "a dangling path in the plugin tree is caught even when the repo has that file"
r=$(lint_repo)
mkdir -p "$r/scripts"; : > "$r/scripts/only-in-repo.sh"
mkdir -p "$r/plugins/pd-bot/skills/demo"
printf 'Run `scripts/only-in-repo.sh` first.\n' > "$r/plugins/pd-bot/skills/demo/SKILL.md"
run_lint "$r"
assert_rc_contains 1 "plugin tree: skills/demo/SKILL.md:1 -> scripts/only-in-repo.sh"

t "a CLAUDE_PLUGIN_ROOT and a CLAUDE_SKILL_DIR path that exist in the plugin pass"
r=$(lint_repo)
mkdir -p "$r/plugins/pd-bot/skills/demo/scripts" "$r/plugins/pd-bot/scripts"
: > "$r/plugins/pd-bot/skills/demo/scripts/x.sh"; : > "$r/plugins/pd-bot/scripts/y.sh"
printf 'Run `${CLAUDE_SKILL_DIR}/scripts/x.sh` and `bash ${CLAUDE_PLUGIN_ROOT}/scripts/y.sh`.\n' > "$r/plugins/pd-bot/skills/demo/SKILL.md"
run_lint "$r"
assert_rc 0

t "a CLAUDE_PLUGIN_ROOT path that does not exist in the plugin is caught"
r=$(lint_repo)
mkdir -p "$r/plugins/pd-bot/skills/demo"
printf 'Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/gone.sh`.\n' > "$r/plugins/pd-bot/skills/demo/SKILL.md"
run_lint "$r"
assert_rc_contains 1 "scripts/gone.sh"

t "a hook row marked dormant in hooks/README.md but registered in hooks.json is caught"
r=$(lint_repo)
sed -i.bak 's/| ✅ |/| ⬜ |/' "$r/plugins/pd-bot/hooks/README.md"
run_lint "$r"
assert_rc_contains 1 "is dormant but"

t "a hook script with no row in hooks/README.md is caught"
r=$(lint_repo)
printf '#!/bin/bash\nexit 0\n' > "$r/plugins/pd-bot/hooks/extra.sh"
run_lint "$r"
assert_rc_contains 1 "extra.sh exists but is missing from the hook table"

t "a hook marked wired in hooks/README.md but missing from hooks.json is caught"
r=$(lint_repo)
printf '{"hooks":{}}\n' > "$r/plugins/pd-bot/hooks/hooks.json"
run_lint "$r"
assert_rc_contains 1 "'demo.sh' is wired but it is not in"

t "a repo settings.json that also wires hooks is caught (it would run twice)"
r=$(lint_repo)
mkdir -p "$r/.claude"; printf '{"hooks":{"PreToolUse":[{"hooks":[{"command":"x"}]}]}}\n' > "$r/.claude/settings.json"
run_lint "$r"
assert_rc_contains 1 "would run twice"

t "SCOPE: a dangling path in agents/*.md is caught (regression guard for DOCS)"
r=$(lint_repo)
printf 'Read `agents/ghost.md` first.\n' > "$r/plugins/pd-bot/agents/implementer.md"
run_lint "$r"
assert_rc_contains 1 "agents/ghost.md"

t "a real path in rules/*.md passes"
r=$(lint_repo)
printf 'Registered in `hooks/demo.sh`.\n' > "$r/plugins/pd-bot/rules/behavior.md"
run_lint "$r"
assert_rc 0

t "placeholder paths in rules/*.md are skipped, not flagged"
r=$(lint_repo)
printf 'Write `tests/services/test_<entity>.py` next to it.\n' > "$r/plugins/pd-bot/rules/local-rule.md"
run_lint "$r"
assert_rc 0

t "empty agents/ and rules/ produce no 'core doc missing' (nullglob guard)"
r=$(lint_repo)
rmdir "$r/plugins/pd-bot/agents" "$r/plugins/pd-bot/rules"
run_lint "$r"
if [ "$RC" -eq 0 ] && ! echo "$OUT" | grep -q 'core doc missing'; then pass
else fail "rc=$RC out: $(echo "$OUT" | head -3 | tr '\n' ' ')"; fi

t "a plugin doc that sends a reader to a removed skill is caught (pd-uat, ADR 0010)"
r=$(lint_repo)
mkdir -p "$r/plugins/pd-bot/skills/demo"
printf 'Then run `/pd-bot:pd-gone 12`.\n' > "$r/plugins/pd-bot/skills/demo/SKILL.md"
run_lint "$r"
assert_rc_contains 1 "skills/demo/SKILL.md:1 names skill pd-gone"

t "a core doc that names a removed skill is caught"
r=$(lint_repo)
printf 'Check it with `pd-bot:pd-gone`.\n' > "$r/CLAUDE.md"
run_lint "$r"
assert_rc_contains 1 "CLAUDE.md:1 names skill pd-gone"

t "a bare backticked skill name that does not exist is caught (the spelling main's skills table used)"
r=$(lint_repo)
printf '| `pd-gone` | checks the app |\n' > "$r/plugins/pd-bot/skills/README.md"
run_lint "$r"
assert_rc_contains 1 "skills/README.md:1 names skill pd-gone"

t "pd-bot and pd-bot-ci are names, not skills, and pass"
r=$(lint_repo)
printf 'The `pd-bot` plugin, the `pd-bot-ci` job.\n' > "$r/plugins/pd-bot/skills/README.md"
run_lint "$r"
assert_rc 0

t "a doc that names an existing skill passes"
r=$(lint_repo)
mkdir -p "$r/plugins/pd-bot/skills/pd-real"
printf 'Use `pd-bot:pd-real`, `/pd-bot:pd-real` and `pd-real`.\n' > "$r/plugins/pd-bot/skills/pd-real/SKILL.md"
run_lint "$r"
assert_rc 0

t "an unknown root in a backticked token is still out of scope (no false positive)"
r=$(lint_repo)
printf 'Upstream lives at `someorg/somerepo`.\n' > "$r/plugins/pd-bot/rules/behavior.md"
run_lint "$r"
assert_rc 0

finish
