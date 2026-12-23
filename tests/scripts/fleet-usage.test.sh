#!/bin/bash
# Contract tests for plugins/pd-bot/scripts/fleet-usage.sh, with written transcripts under a throwaway HOME.
source "$(dirname "$0")/../lib.sh"

SCRIPT="$ROOT/plugins/pd-bot/scripts/fleet-usage.sh"
if ! command -v jq >/dev/null 2>&1; then
  t "fleet-usage tests (need jq)"; skip "jq is not installed; install jq to run these cases"
  finish
fi

HOME=$(mktemp -d); export HOME; _CLEANUP_DIRS+=("$HOME")
CO="$HOME/work.d/co_1"; mkdir -p "$CO"
P="$HOME/.claude/projects/$(cd "$CO" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')"
mkdir -p "$P/s1/subagents/workflows/w1" "$P/s1/tool-results"
OUT_F="$HOME/usage.tsv"

# line <time> <message id> <model> <usage json> [content json]
line() {
  printf '{"type":"assistant","timestamp":"2026-01-01T00:00:%sZ","message":{"id":"%s","model":"%s","usage":%s,"content":[%s]}}\n' \
    "$1" "$2" "$3" "$4" "${5:-}"
}
u() { # u <input> <5m> <1h> <read> <output>
  printf '{"input_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"output_tokens":%s,"cache_creation":{"ephemeral_5m_input_tokens":%s,"ephemeral_1h_input_tokens":%s}}' \
    "$1" "$(($2 + $3))" "$4" "$5" "$2" "$3"
}
bash_use() { printf '{"type":"tool_use","id":"%s","name":"Bash","input":{"command":"%s"}}' "$1" "$2"; }

{
  echo '{"type":"user","timestamp":"2026-01-01T00:00:00Z","message":{"content":"SECRET-TEXT"}}'
  line 01 m1 model-a "$(u 1 1 1 1 1)" '{"type":"text","text":"SECRET-TEXT"}'
  line 02 m1 model-a "$(u 2 10 20 30 40)" "$(bash_use c1 'bash scripts/run-tests.sh')"
  echo '{"type":"assistant", broken'
  echo '[1,2]'
  line 03 m2 model-b "$(u 3 1 2 3 4)" "$(bash_use c2 'x/fleet-heavy.sh -- npm test')"
  line 04 m2 model-b "$(u 3 1 2 3 4)" "$(bash_use c3 'git grep run-tests.sh; cat scripts/run-tests.sh; bash -n scripts/run-tests.sh')"
  line 05 m3 '<synthetic>' "$(u 0 0 0 0 0)"
  line 05 m2 model-b "$(u 3 1 2 3 4)" "$(bash_use c4 'cat >t <<X\\n  use \"bash scripts/run-tests.sh\" here\\nX\\n# bash scripts/run-tests.sh runs it')"
  line 05 m2 model-b "$(u 3 1 2 3 4)" "$(bash_use c5 'cd x && PATH=\"$(a b):$PATH\" timeout 600 bash scripts/run-tests.sh')"
} >"$P/s1.jsonl"
line 06 a1 model-c '{"input_tokens":5,"cache_creation_input_tokens":7,"output_tokens":6}' >"$P/s1/subagents/agent-1.jsonl"
line 07 a2 model-c "$(u 1 0 0 0 1)" >"$P/s1/subagents/workflows/w1/agent-2.jsonl"
echo '{"type":"started"}' >"$P/s1/subagents/workflows/w1/journal.jsonl"
line 08 x1 model-x "$(u 9 9 9 9 9)" >"$P/s1/tool-results/saved.jsonl"

bash "$SCRIPT" "$CO" "$OUT_F" 2>"$HOME/err"; rc=$?
row() { grep "$(printf '^s1\t%s\t' "$1")" "$OUT_F"; }
tsv() { local IFS=$'\t'; echo "$*"; }

t "one row per message id with its last line; malformed lines and synthetic messages skipped"
want=$(tsv s1 main model-a,model-b 2 5 11 22 33 44 2026-01-01T00:00:00Z 2026-01-01T00:00:05Z 3)
if [ "$rc" -eq 0 ] && [ "$(row main)" = "$want" ]; then pass; else fail "rc=$rc got: $(row main) $(cat "$HOME/err")"; fi

t "subagent files get their own rows, unsplit cache writes count as 5m"
want=$(tsv s1 agent model-c 1 5 7 0 0 6 2026-01-01T00:00:06Z 2026-01-01T00:00:06Z 0)
if [ "$(row agent | grep -c .)" -eq 2 ] && row agent | grep -qxF "$want"; then pass; else fail "got: $(row agent)"; fi

t "a header and three rows, no transcript text, nothing from other .jsonl files"
if [ "$(wc -l <"$OUT_F" | tr -d ' ')" = 4 ] && ! grep -qE 'SECRET|model-x|run-tests' "$OUT_F"; then pass; else fail "$(cat "$OUT_F")"; fi

t "a second call for the same sessions replaces their rows, one header"
bash "$SCRIPT" "$CO" "$OUT_F"
if [ "$(wc -l <"$OUT_F" | tr -d ' ')" = 4 ] && [ "$(grep -c '^session' "$OUT_F")" = 1 ]; then pass; else fail "$(cat "$OUT_F")"; fi

t "a checkout without a transcript folder: exit 1, a message, no output file"
err=$(bash "$SCRIPT" "$HOME/nowhere" "$HOME/none.tsv" 2>&1); rc=$?
if [ "$rc" -eq 1 ] && [ ! -e "$HOME/none.tsv" ] && printf '%s' "$err" | grep -q 'no transcripts'; then pass; else fail "rc=$rc $err"; fi

# heavy_runs: each call in its own message of one transcript; the count is the last column
checks() { # checks <command>... → heavy_runs of a transcript with these Bash calls
  local d="$HOME/c$((++NC))" p c i=0; mkdir -p "$d"
  p="$HOME/.claude/projects/$(cd "$d" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')"; mkdir -p "$p"
  for c in "$@"; do i=$((i+1))
    jq -nc --arg c "$c" --arg i "$i" '{type:"assistant",timestamp:"2026-01-01T00:00:00Z",message:{id:$i,model:"m",usage:{input_tokens:1},content:[{type:"tool_use",id:$i,name:"Bash",input:{command:$c}}]}}'
  done >"$p/s.jsonl"
  bash "$SCRIPT" "$d" "$d/u.tsv" && tail -1 "$d/u.tsv" | cut -f12
}
NC=0

t "a mention in a string, a heredoc or a comment is not a heavy run"
bad=""
for c in $'git commit -m "fix: x\nbash scripts/run-tests.sh is green"' 'grep -nE "lint|run-tests.sh" CLAUDE.md' \
  'echo "the suite (run-tests.sh) passed"' 'git log --grep="x; run-tests.sh"' $'cat >p.sh <<\'EOF\'\nbash scripts/run-tests.sh\nEOF' \
  $'ls # don\'t; bash scripts/run-tests.sh' 'git grep run-tests.sh; cat scripts/run-tests.sh; bash -n scripts/run-tests.sh'; do
  got=$(checks "$c"); [ "$got" = 0 ] || bad="$bad [$c => $got]"
done
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "a run behind a prefix, a quoted path or a heredoc is a heavy run"
bad=""
for c in 'bash scripts/run-tests.sh 2>&1 | tail' './scripts/run-tests.sh' 'timeout -k 10 600 bash scripts/run-tests.sh' \
  'env CI=1 bash scripts/run-tests.sh' 'if bash scripts/run-tests.sh; then :; fi' 'cd x && PATH="$(a b):$PATH" bash scripts/run-tests.sh' \
  'bash "${ROOT}/scripts/fleet-heavy.sh" -- npm test' $'cat >f <<EOF\n it\'s\nEOF\nbash scripts/run-tests.sh'; do
  got=$(checks "$c"); [ "$got" = 1 ] || bad="$bad [$c => $got]"
done
if [ -z "$bad" ]; then pass; else fail "$bad"; fi

t "odd value types keep the row and copy no text into the output or stderr"
p="$HOME/.claude/projects/$(cd "$HOME" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')"; mkdir -p "$p"
echo '{"type":"assistant","timestamp":"SECRET text","message":{"id":7,"model":"SECRET text","usage":{"input_tokens":"SECRET","output_tokens":2,"cache_creation":"SECRET"},"content":[{"type":"tool_use","id":"a","name":"Bash","input":{"command":["SECRET"]}}]}}' >"$p/s.jsonl"
out=$(bash "$SCRIPT" "$HOME" "$HOME/odd.tsv" 2>&1); rc=$?
if [ "$rc" -eq 0 ] && [ "$(grep -c . "$HOME/odd.tsv")" = 2 ] && ! { echo "$out"; cat "$HOME/odd.tsv"; } | grep -q SECRET; then pass; else fail "rc=$rc $out $(cat "$HOME/odd.tsv" 2>/dev/null)"; fi

t "a project folder with no request in it: exit 1, no output file"
: >"$p/s.jsonl"
bash "$SCRIPT" "$HOME" "$HOME/empty.tsv" >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 1 ] && [ ! -e "$HOME/empty.tsv" ]; then pass; else fail "rc=$rc"; fi

t "rows of other sessions in the file stay, and a grown session gets one new row"
printf 'other\tmain\tm\t1\t0\t0\t0\t0\t0\tx\tx\t0\n' >>"$OUT_F"
line 09 m9 model-a "$(u 1 0 0 0 1)" >>"$P/s1.jsonl"
bash "$SCRIPT" "$CO" "$OUT_F"
if [ "$(wc -l <"$OUT_F" | tr -d ' ')" = 5 ] && grep -q '^other' "$OUT_F" && [ "$(row main | cut -f4)" = 3 ]; then pass; else fail "$(cat "$OUT_F")"; fi

t "a transcript that cannot be read keeps the session's earlier rows: exit 1"
cp "$OUT_F" "$HOME/before.tsv"
echo FAILME >"$P/s1/subagents/agent-9.jsonl"; chmod 000 "$P/s1/subagents/agent-9.jsonl"
if [ -r "$P/s1/subagents/agent-9.jsonl" ]; then skip "this user reads every file"; else
  bash "$SCRIPT" "$CO" "$OUT_F" 2>/dev/null; rc=$?
  if [ "$rc" -eq 1 ] && cmp -s "$OUT_F" "$HOME/before.tsv"; then pass; else fail "rc=$rc $(cat "$OUT_F")"; fi
fi
rm -f "$P/s1/subagents/agent-9.jsonl"

t "--since counts only what happened from that time: requests, runs and whole sessions before it are left out"
CO2="$HOME/co2"; mkdir -p "$CO2"
P2="$HOME/.claude/projects/$(cd "$CO2" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')"; mkdir -p "$P2"
line 01 o1 m "$(u 1 0 0 0 1)" >"$P2/old.jsonl"
{ line 02 r1 m "$(u 5 0 0 0 1)" "$(bash_use a 'bash scripts/run-tests.sh')"
  line 10.500 r2 m "$(u 7 0 0 0 1)"; } >"$P2/reused.jsonl"
bash "$SCRIPT" --since 2026-01-01T00:00:10Z "$CO2" "$HOME/since.tsv"; rc=$?
want=$(tsv reused main m 1 7 0 0 0 1 2026-01-01T00:00:10.500Z 2026-01-01T00:00:10.500Z 0)
if [ "$rc" -eq 0 ] && [ "$(sed 1d "$HOME/since.tsv")" = "$want" ]; then pass; else fail "rc=$rc $(cat "$HOME/since.tsv")"; fi

t "--since with a time it cannot compare, or without a value: exit 2"
bad=""
for v in yesterday 2026-01-01T00:00:00+07:00 ''; do
  bash "$SCRIPT" --since "$v" "$CO2" "$HOME/x.tsv" >/dev/null 2>&1; [ $? -eq 2 ] || bad="$bad [$v]"
done
bash "$SCRIPT" --since >/dev/null 2>&1; [ $? -eq 2 ] || bad="$bad [no value]"
if [ -z "$bad" ] && [ ! -e "$HOME/x.tsv" ]; then pass; else fail "$bad"; fi

t "the last column is named for what it counts"
if head -1 "$OUT_F" | grep -q "$(printf '\theavy_runs$')"; then pass; else fail "$(head -1 "$OUT_F")"; fi

finish
