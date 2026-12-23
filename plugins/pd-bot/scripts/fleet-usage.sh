#!/bin/bash
# Keep a fleet run's usage numbers: write one tab-separated row per Claude Code transcript of a
# checkout (main sessions and their subagents) to a file. Call it before the workspace is removed.
#
#   fleet-usage.sh [--since <UTC time>] <checkout> <output file>
#
# --since 2026-01-31T08:00[:00][Z]: count only transcript lines from that time on, so a workspace
# or session reused from an earlier run does not bring that run's work along.
# Columns (a header line starts a new file): session, main|agent, models, requests, input,
# cache_write_5m, cache_write_1h, cache_read, output, first, last, heavy_runs.
# A request is one message id, with the usage of its last line; cache writes without a 5m/1h split
# count as 5m. heavy_runs counts Bash calls that start run-tests.sh or fleet-heavy.sh: a full suite,
# but also any small command sent through the lock. It does not count calls that only mention them in
# a comment, a heredoc body or a quoted string with a space, ";", "&" or "|".
# So it misses a run inside such a string (bash -c "...", a path with spaces) or behind a prefix it
# does not know (docker, xargs), and counts one that a false branch skipped.
# Numbers, timestamps, ids and model names only: never transcript text. Lines that are not JSON are
# skipped, and so is a transcript without a request. A second call replaces the rows of the sessions
# it writes and keeps the others; a session with a transcript it could not read keeps its old rows.
# Exit 1: no row for this checkout (nothing is written), or a transcript failed; 2: usage error.
# Needs jq.
set -u
usage() { echo "usage: fleet-usage.sh [--since <UTC time>] <checkout> <output file>" >&2; exit 2; }
since=""
if [ "${1:-}" = --since ]; then
  [ $# -ge 2 ] || usage
  re='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?Z?$'
  [[ $2 =~ $re ]] || usage
  since=${2%Z}; shift 2
fi
[ $# -eq 2 ] || usage
command -v jq >/dev/null 2>&1 || { echo "fleet-usage: jq is not installed" >&2; exit 1; }
dir=$(cd "$1" 2>/dev/null && pwd -P) || dir=$1
# Claude Code names a project folder after its path, every other character turned into "-".
P="$HOME/.claude/projects/${dir//[^a-zA-Z0-9]/-}"
[ -d "$P" ] || { echo "fleet-usage: no transcripts at $P" >&2; exit 1; }

# shellcheck disable=SC2016
FILTER='
  # The command without what only mentions a script: heredoc bodies, comments, quoted text.
  def bare: gsub("(?<!<)<<-?[ \\t]*[\"\u0027\\\\]?(?<t>[A-Za-z_]\\w*)[\"\u0027]?(?<rest>[^\\n]*)\\n([^\\n]*\\n)*?\\t*\\k<t>(?![^\\n])"; .rest)
    | gsub("(?<e>\\\\[\\s\\S])|(?<q>\"(\\\\[\\s\\S]|[^\"\\\\])*\"|\u0027[^\u0027]*\u0027)|(?<c>(?<![^\\s;&|(])#[^\\n]*)";
        if .c then "" elif .e then .e elif (.q | test("[\\s;&|]")) then "_" else .q end);
  def heavy: "(^|[;&|\\n(]) *(((if|then|do|else|while|!|time|nohup|env|timeout( +-[^ \\n]+( +[0-9]+[smh]?)?)* +[0-9]+[smh]?)|[A-Za-z_]\\w*=[^ \\n]*) +)*((bash|sh) +)?[^ \\n;&|]*(run-tests\\.sh|fleet-heavy\\.sh[\"\u0027]? +--)";
  [inputs | fromjson? | objects | select($since == "" or ((.timestamp | strings | .[0:$since | length]) // "") >= $since)] as $l
  | [$l[] | select(.type == "assistant") | .message | objects] as $a
  | (reduce ($a[] | select((.usage | type) == "object" and .model != "<synthetic>")) as $m ({}; .[$m.id | tostring] = $m) | [.[]]) as $r
  | select($r | length > 0)
  | [$a[] | .content | arrays | .[] | objects | select(.type == "tool_use" and .name == "Bash")] | unique_by(.id)
  | map(select(.input.command? | strings | bare | test(heavy))) | length as $heavy
  | def sum(f): [$r[] | .usage | f | numbers] | add // 0;
    [$l[] | .timestamp | strings | select(test("^[0-9TZ:.+-]+$"))] as $t
  | [$s, $k, ([$r[].model | strings | select(test("^[A-Za-z0-9._:/\\[\\]-]+$"))] | unique | join(",")), ($r | length),
     sum(.input_tokens),
     sum(.cache_creation | objects | .ephemeral_5m_input_tokens)
       + sum(if (.cache_creation | type) == "object" then empty else .cache_creation_input_tokens end),
     sum(.cache_creation | objects | .ephemeral_1h_input_tokens), sum(.cache_read_input_tokens), sum(.output_tokens),
     ($t | min), ($t | max), $heavy] | @tsv'

rows="" rc=0 bad=""
row() { # <session id> <main|agent> <file>; jq errors are dropped, they quote transcript values
  local r
  r=$(jq -Rnr --arg s "$1" --arg k "$2" --arg since "$since" "$FILTER" <"$3" 2>/dev/null) || { echo "fleet-usage: could not read $3" >&2; rc=1; bad="$bad $1"; }
  [ -z "$r" ] || rows="$rows$r"$'\n'
}
for f in "$P"/*.jsonl; do
  [ -f "$f" ] && { s=${f##*/}; row "${s%.jsonl}" main "$f"; }
done
for d in "$P"/*/subagents; do
  [ -d "$d" ] || continue
  s=${d%/subagents}; s=${s##*/}
  while IFS= read -r f; do row "$s" agent "$f"; done < <(find "$d" -type f -name '*.jsonl')
done
[ -n "$rows" ] || { echo "fleet-usage: no request in the transcripts at $P" >&2; exit 1; }
tmp="$2.tmp.$$"
if [ -s "$2" ]; then
  # A session is written whole: drop its old rows, or keep them when one of its transcripts failed.
  for s in $bad; do
    if cut -f1 "$2" | grep -qxF -- "$s"; then rows=$(printf '%s' "$rows" | awk -F'\t' -v s="$s" '$1 != s')$'\n'; fi
  done
  printf '%s' "$rows" | awk -F'\t' 'FILENAME == "-" { if (NF) new[$1] = 1; next } FNR == 1 || !($1 in new)' - "$2" >"$tmp"
else
  printf 'session\tkind\tmodels\trequests\tinput\tcache_write_5m\tcache_write_1h\tcache_read\toutput\tfirst\tlast\theavy_runs\n' >"$tmp"
fi || { rm -f "$tmp"; exit 1; }
{ printf '%s' "$rows" | awk 'NF' >>"$tmp" && mv "$tmp" "$2"; } || { rm -f "$tmp"; exit 1; }
exit "$rc"
