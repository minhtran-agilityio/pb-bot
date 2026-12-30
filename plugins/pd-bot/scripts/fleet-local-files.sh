#!/bin/bash
# Copy the project's gitignored local files into a new fleet workspace, each at its exact path.
#
#   fleet-local-files.sh --from SRC_CHECKOUT --to DEST_CHECKOUT      copy
#   fleet-local-files.sh --check DIR [--from SRC_CHECKOUT]           only confirm they are present in DIR
#                                                                     (the list is read from DIR when --from is omitted)
#
# The list is the `localFiles` array of <SRC_CHECKOUT>/.claude/pd-bot.json (repo-relative paths, such as
# CLAUDE.local.md or .claude/ui-requests.md). No key or an empty list is a no-op (exit 0). A new
# workspace is a fresh clone, so a gitignored file is missing there until it is copied. A plain `cp`
# put a file inside a directory that stood at the target path, and Claude then silently did not load
# it: here a target that is a directory is an error, never a nest. Parent folders are created.
#
# Refuses (exit 1, one line per problem on stderr, every file is tried, one bad file stops no other): an absolute
# path or one with `..`, a source that is not a regular file, a target that is a directory, a symlink anywhere
# below the destination on the way to the file, the file itself included (a copy would write through it; the
# destination itself may be reached through a symlink), a copy that does not match its source. --check fails
# for such a symlink too: the file is then not at its exact path. Usage errors exit 2. Needs jq.
# Runs on macOS bash 3.2: no `cp -T`, no associative arrays.
set -u

die()   { echo "fleet-local-files: $*" >&2; exit 1; }
usage() { echo "fleet-local-files: $*" >&2; exit 2; }

# first_link <rel>: print the first symlink below $to on the way to <rel>, the file included; 1 if none.
first_link() {
  local p="$to" rest="$1"
  while [ -n "$rest" ]; do
    p="$p/${rest%%/*}"
    [ -L "$p" ] && { printf '%s\n' "$p"; return 0; }
    case "$rest" in */*) rest="${rest#*/}" ;; *) rest="" ;; esac
  done
  return 1
}

from="" to="" check=0
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage "$1 needs a value"
  case "$1" in
    --from) from="$2" ;;
    --to) to="$2" ;;
    --check) check=1; to="$2" ;;
    *) usage "unknown option $1" ;;
  esac
  shift 2
done
[ "$check" = 1 ] && [ -z "$from" ] && from="$to"
[ -n "$from" ] || usage "--from is required"
[ -n "$to" ] || usage "--to (or --check DIR) is required"
[ -d "$from" ] || die "$from is not a directory"
[ -d "$to" ] || die "$to is not a directory"
command -v jq >/dev/null 2>&1 || die "jq is required"

cfg="$from/.claude/pd-bot.json"
[ -f "$cfg" ] || { echo "fleet-local-files: no $cfg, nothing to do (nothing was checked)"; exit 0; }
echo "fleet-local-files: list from $cfg"
list=$(jq -r 'if (.localFiles // []) | type == "array" then (.localFiles // [])[] | tostring else error("localFiles is not an array") end' "$cfg") \
  || die "$cfg: localFiles must be an array of paths"
[ -n "$list" ] || { echo "fleet-local-files: no localFiles in $cfg, nothing to do (nothing was checked)"; exit 0; }

bad=0 n=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  n=$((n+1))
  case "$rel" in
    /*|..|../*|*/..|*/../*) echo "fleet-local-files: $rel: path must be repo-relative, with no '..'" >&2; bad=1; continue ;;
  esac
  src="$from/$rel"; dst="$to/$rel"
  if link=$(first_link "$rel"); then
    echo "fleet-local-files: $rel: $link is a symlink, so the file is not at its exact path (refused)" >&2; bad=1; continue
  fi
  if [ "$check" = 1 ]; then
    if [ -d "$dst" ]; then echo "fleet-local-files: $rel: is a directory in $to, not a file" >&2; bad=1
    elif [ ! -f "$dst" ]; then echo "fleet-local-files: $rel: missing in $to" >&2; bad=1
    fi
    continue
  fi
  if [ ! -f "$src" ]; then
    echo "fleet-local-files: $rel: source $src is not a regular file" >&2; bad=1; continue
  fi
  if [ -d "$dst" ]; then
    echo "fleet-local-files: $rel: target $dst is a directory; remove it or fix the path (nothing copied)" >&2; bad=1; continue
  fi
  mkdir -p "$(dirname "$dst")" || { echo "fleet-local-files: $rel: cannot create the parent folder" >&2; bad=1; continue; }
  if ! { cp "$src" "$dst" 2>/dev/null && cmp -s "$src" "$dst"; }; then
    echo "fleet-local-files: $rel: copy to $dst failed or differs" >&2; bad=1; continue
  fi
  echo "fleet-local-files: copied $rel"
done <<EOL
$list
EOL

[ "$bad" = 0 ] || exit 1
[ "$check" = 1 ] && echo "fleet-local-files: all $n file(s) present in $to"
exit 0
