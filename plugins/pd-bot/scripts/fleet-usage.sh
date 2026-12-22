#!/bin/bash
# Keep a fleet run's usage numbers: append one tab-separated row per Claude Code transcript of a
# checkout (main sessions and their subagents) to a file. Call it before the workspace is removed.
#
#   fleet-usage.sh <checkout> <output file>
#
# Columns (a header line starts a new file): session, main|agent, models, requests, input,
# cache_write_5m, cache_write_1h, cache_read, output, first, last, full_checks.
# A request is one message id, with the usage of its last line; cache writes without a 5m/1h split
# count as 5m. full_checks counts Bash calls that start run-tests.sh or fleet-heavy.sh; a mention in a
# string or a comment is not one.
# Numbers, ids and model names only: never transcript text. Lines that are not JSON are skipped, and
# so is a transcript without a request. A second run appends the rows again.
# Exit 1: no transcripts for this checkout, or jq failed; 2: usage error. Needs jq.
set -u
[ $# -eq 2 ] || { echo "usage: fleet-usage.sh <checkout> <output file>" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "fleet-usage: jq is not installed" >&2; exit 1; }
dir=$(cd "$1" 2>/dev/null && pwd -P) || dir=$1
# Claude Code names a project folder after its path, every other character turned into "-".
P="$HOME/.claude/projects/${dir//[^a-zA-Z0-9]/-}"
[ -d "$P" ] || { echo "fleet-usage: no transcripts at $P" >&2; exit 1; }
[ -s "$2" ] || printf 'session\tkind\tmodels\trequests\tinput\tcache_write_5m\tcache_write_1h\tcache_read\toutput\tfirst\tlast\tfull_checks\n' >>"$2" || exit 1

row() { # <session id> <main|agent> <file>
  jq -Rnr --arg s "$1" --arg k "$2" '
    def check: "(^|[;&|\\n(]) *([A-Za-z_][A-Za-z_0-9]*=(\"[^\"]*\"|[^ \\n]*) +)*((time|nohup|timeout +[0-9]+[smh]?) +)*((bash|sh) +)?[^ \\n;&|]*(run-tests\\.sh|fleet-heavy\\.sh[\"\u0027]? +--)";
    [inputs | fromjson? | objects] as $l
    | [$l[] | select(.type == "assistant") | .message | objects] as $a
    | (reduce ($a[] | select(.usage != null and .model != "<synthetic>")) as $m ({}; .[$m.id // ""] = $m) | [.[]]) as $r
    | select($r | length > 0)
    | [$a[] | .content | arrays | .[] | select(.type == "tool_use" and .name == "Bash")] | unique_by(.id)
    | map(select(.input.command // "" | test(check))) | length as $checks
    | def sum(f): [$r[] | .usage | f // 0] | add;
      [$l[] | .timestamp | strings] as $t
    | [$s, $k, ([$r[].model] | unique | join(",")), ($r | length), sum(.input_tokens),
       sum(.cache_creation | if . then .ephemeral_5m_input_tokens else null end)
         + sum(if .cache_creation then 0 else .cache_creation_input_tokens end),
       sum(.cache_creation.ephemeral_1h_input_tokens), sum(.cache_read_input_tokens), sum(.output_tokens),
       ($t | min), ($t | max), $checks] | @tsv' <"$3"
}

rc=0
for f in "$P"/*.jsonl; do
  [ -f "$f" ] && { s=${f##*/}; row "${s%.jsonl}" main "$f" >>"$2" || rc=1; }
done
for d in "$P"/*/subagents; do
  [ -d "$d" ] || continue
  s=${d%/subagents}; s=${s##*/}
  while IFS= read -r f; do row "$s" agent "$f" >>"$2" || rc=1; done < <(find "$d" -type f -name '*.jsonl')
done
exit "$rc"
