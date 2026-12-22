#!/bin/bash
# SessionStart hook: deliver rules/behavior.md as session context (a plugin has no "rules"
# component). No jq: sed and awk escape the text. Always exit 0; a missing file prints nothing.
ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
FILE="$ROOT/rules/behavior.md"
[ -f "$FILE" ] || exit 0
TAB=$(printf '\t')
BODY=$(sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e "s/$TAB/\\\\t/g" -e 's/\r$//' "$FILE" \
  | awk '{ printf "%s%s", $0, "\\n" }')
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$BODY"
exit 0
