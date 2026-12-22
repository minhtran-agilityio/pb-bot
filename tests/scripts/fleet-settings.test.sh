#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-settings.sh: each case uses a throwaway git checkout.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-settings.sh"

if ! command -v jq >/dev/null 2>&1; then
  t "fleet-settings tests (need jq)"; skip "jq is not installed; install jq to run these cases"
  finish
fi

# checkout → a fresh git repo that ignores .claude/settings.local.json
checkout() {
  local d; d=$(new_repo)
  printf '.claude/settings.local.json\n' >> "$d/.git/info/exclude"
  echo "$d"
}
apply() { # apply <checkout> [extra args]
  local d="$1"; shift
  OUT=$(bash "$SCRIPT" --checkout "$d" --role worker --model claude-sonnet-5-5 --mode auto "$@" 2>&1); RC=$?
}
restore() { OUT=$(bash "$SCRIPT" --checkout "$1" --restore 2>&1); RC=$?; }
S() { echo "$1/.claude/settings.local.json"; }
# jq_ok <file> <filter>: pass when the filter is true
jq_ok() { jq -e "$2" "$1" >/dev/null 2>&1; }

t "apply writes model, mode, role, ticket, run, effort and the token trim"
d=$(checkout)
apply "$d" --ticket T-1 --run r1 --effort high
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '.model == "claude-sonnet-5-5" and .permissions.defaultMode == "auto"
    and .env.PD_BOT_ROLE == "worker" and .env.PD_BOT_TICKET == "T-1" and .env.PD_BOT_RUN == "r1"
    and .effortLevel == "high" and .disableClaudeAiConnectors == true
    and (.enabledPlugins | length) > 0 and (.enabledPlugins | all(. == false))
    and (has("autoCompactWindow") | not)'; then pass
else fail "rc=$RC out=$OUT file=$(cat "$(S "$d")" 2>/dev/null)"; fi

t "restore puts every key back and keeps other keys and changes made since"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"model":"opus","env":{"MINE":"1"},"enabledPlugins":{"mine@m":true},"permissions":{"allow":["Bash(ls)"]}}' > "$(S "$d")"
apply "$d" --effort low
jq '.permissions.allow += ["Bash(pwd)"]' "$(S "$d")" > "$d/x.json" && mv "$d/x.json" "$(S "$d")"
restore "$d"
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '. == {"model":"opus","env":{"MINE":"1"},"enabledPlugins":{"mine@m":true},
    "permissions":{"allow":["Bash(ls)","Bash(pwd)"]}}'; then pass
else fail "rc=$RC file=$(cat "$(S "$d")")"; fi

t "the saved values live in the git directory, not the work tree"
d=$(checkout)
apply "$d"
if [ -f "$d/.git/pd-bot-fleet-settings.json" ] && [ -z "$(git -C "$d" status --porcelain)" ]; then pass
else fail "state or work tree wrong: $(git -C "$d" status --porcelain)"; fi

t "restore removes the settings file and the saved state when there was no file before"
restore "$d"
if [ "$RC" -eq 0 ] && [ ! -e "$(S "$d")" ] && [ ! -e "$d/.git/pd-bot-fleet-settings.json" ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "restore with nothing saved is a no-op"
restore "$d"
assert_rc_contains 0 "nothing to restore"

t "a second apply keeps the first apply's saved values"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"model":"opus"}' > "$(S "$d")"
apply "$d" --model first-model
apply "$d" --model second-model
restore "$d"
if jq_ok "$(S "$d")" '. == {"model":"opus"}'; then pass; else fail "file=$(cat "$(S "$d")")"; fi

t "--keep-connectors writes no connector trim"
d=$(checkout)
apply "$d" --keep-connectors
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" 'has("disableClaudeAiConnectors") == false and has("enabledPlugins") == false'; then pass
else fail "rc=$RC file=$(cat "$(S "$d")")"; fi

t "--keep-connectors after a trimmed apply puts the owner's connector values back"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"disableClaudeAiConnectors":false}' > "$(S "$d")"
apply "$d"
apply "$d" --keep-connectors
if jq_ok "$(S "$d")" '.disableClaudeAiConnectors == false and has("enabledPlugins") == false'; then pass
else fail "file=$(cat "$(S "$d")")"; fi

t "a file git does not ignore is refused and nothing is written"
d=$(new_repo)
# a global gitignore may already ignore it; un-ignore it for this repo
printf "!.claude/settings.local.json\n" >> "$d/.git/info/exclude"
apply "$d"
if [ "$RC" -eq 1 ] && echo "$OUT" | grep -q "not ignored" && [ ! -e "$(S "$d")" ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "bypassPermissions is refused"
d=$(checkout)
apply "$d" --mode bypassPermissions
assert_rc 2

t "a symlinked settings file is refused"
d=$(checkout); mkdir -p "$d/.claude"; echo '{}' > "$d/real.json"; ln -s "$d/real.json" "$(S "$d")"
apply "$d"
assert_rc_contains 1 "symlink"

t "a symlinked .claude directory is refused"
d=$(checkout); mkdir -p "$d/elsewhere"; ln -s "$d/elsewhere" "$d/.claude"
apply "$d"
assert_rc_contains 1 "symlink"

t "invalid JSON is refused and left alone"
d=$(checkout); mkdir -p "$d/.claude"; printf '{nope' > "$(S "$d")"
apply "$d"
if [ "$RC" -eq 1 ] && [ "$(cat "$(S "$d")")" = '{nope' ] && [ ! -e "$d/.git/pd-bot-fleet-settings.json" ]; then pass
else fail "rc=$RC out=$OUT"; fi

t "a non-object env is refused"
d=$(checkout); mkdir -p "$d/.claude"; printf '%s' '{"env":"x"}' > "$(S "$d")"
apply "$d"
assert_rc 1

t "a directory that is not a git checkout is refused"
d=$(mktemp -d); _CLEANUP_DIRS+=("$d")
apply "$d"
assert_rc_contains 1 "not a git checkout"

t "usage errors exit 2: missing option, bad role, bad model, bad ticket, bad effort, restore with options"
d=$(checkout); bad=0
bash "$SCRIPT" --checkout "$d" --role worker --model m >/dev/null 2>&1; [ $? -eq 2 ] || bad=1
apply "$d" --role nobody; [ "$RC" -eq 2 ] || bad=1
apply "$d" --model 'bad model;x'; [ "$RC" -eq 2 ] || bad=1
apply "$d" --ticket '../x'; [ "$RC" -eq 2 ] || bad=1
apply "$d" --effort max; [ "$RC" -eq 2 ] || bad=1
bash "$SCRIPT" --checkout "$d" --restore --role worker >/dev/null 2>&1; [ $? -eq 2 ] || bad=1
bash "$SCRIPT" --checkout "$d/nope" --restore >/dev/null 2>&1; [ $? -eq 2 ] || bad=1
if [ "$bad" -eq 0 ]; then pass; else fail "a usage error did not exit 2"; fi

t "Bedrock and Vertex style model ids are accepted"
d=$(checkout)
apply "$d" --model 'us.anthropic.claude-sonnet-5-5-v1:0'
[ "$RC" -eq 0 ] && apply "$d" --model 'claude-opus-5-5[1m]'
assert_rc 0

t "an empty ticket and run leave those keys out"
d=$(checkout)
apply "$d"
if jq_ok "$(S "$d")" '(.env | has("PD_BOT_TICKET") or has("PD_BOT_RUN")) == false'; then pass
else fail "file=$(cat "$(S "$d")")"; fi

t "without --effort the script writes effortLevel medium"
d=$(checkout)
apply "$d"
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '.effortLevel == "medium"' && echo "$OUT" | grep -q "effort medium"; then pass
else fail "rc=$RC out=$OUT file=$(cat "$(S "$d")")"; fi

t "an explicit --effort wins over the medium default"
d=$(checkout)
apply "$d" --effort xhigh
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '.effortLevel == "xhigh"'; then pass
else fail "rc=$RC file=$(cat "$(S "$d")")"; fi

t "restore puts back the user's earlier effortLevel after a default apply"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"effortLevel":"high"}' > "$(S "$d")"
apply "$d"
restore "$d"
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '. == {"effortLevel":"high"}'; then pass
else fail "rc=$RC file=$(cat "$(S "$d")")"; fi

t "restore removes the default effortLevel when the user had none"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"env":{"MINE":"1"}}' > "$(S "$d")"
apply "$d"
restore "$d"
if [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '. == {"env":{"MINE":"1"}}'; then pass
else fail "rc=$RC file=$(cat "$(S "$d")")"; fi

t "apply writes the one-hour subagent cache, with the connector trim and without it"
d=$(checkout); e=$(checkout)
apply "$d"; apply "$e" --keep-connectors
if jq_ok "$(S "$d")" '.subagentPromptCacheTtl == "1h"' && jq_ok "$(S "$e")" '.subagentPromptCacheTtl == "1h"' \
  && jq_ok "$(S "$d")" 'has("promptCacheTtl") == false'; then pass
else fail "file=$(cat "$(S "$d")") $(cat "$(S "$e")")"; fi

t "restore puts back the user's earlier subagent cache lifetime"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"subagentPromptCacheTtl":"5m"}' > "$(S "$d")"
apply "$d"
during=$(jq -r .subagentPromptCacheTtl "$(S "$d")")
restore "$d"
if [ "$during" = 1h ] && [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '. == {"subagentPromptCacheTtl":"5m"}'; then pass
else fail "during=$during rc=$RC file=$(cat "$(S "$d")")"; fi

t "restore removes the subagent cache lifetime when the user had none"
d=$(checkout); mkdir -p "$d/.claude"
printf '%s' '{"env":{"MINE":"1"}}' > "$(S "$d")"
apply "$d"
during=$(jq -r .subagentPromptCacheTtl "$(S "$d")")
restore "$d"
if [ "$during" = 1h ] && [ "$RC" -eq 0 ] && jq_ok "$(S "$d")" '. == {"env":{"MINE":"1"}}'; then pass
else fail "during=$during rc=$RC file=$(cat "$(S "$d")")"; fi

finish
