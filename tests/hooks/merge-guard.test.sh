#!/bin/bash
# Contract tests for hooks/merge-guard.sh (ADR 0004: doubt means ask). A fake `gh` and `glab` first on
# PATH answer `pr view` / `mr view` from files and log every call. Outcomes: pass (exit 0, no output),
# ask (exit 0, permissionDecision "ask"), deny (exit 2, reason on stderr).
source "$(dirname "$0")/../lib.sh"

R=$(new_repo merge-guard.sh)
D=$(mktemp -d); _CLEANUP_DIRS+=("$D")
STUB="$D/bin"; mkdir -p "$STUB"; LOG="$D/calls.log"
cat > "$STUB/gh" <<'EOF'
#!/bin/sh
d=$(dirname "$0")/..; echo "gh $*" >> "$d/calls.log"
[ -f "$d/slow" ] && sleep 30
[ "$1 $2" = "pr view" ] && [ -f "$d/base.$3" ] && cat "$d/base.$3" && exit 0
exit 1
EOF
cat > "$STUB/glab" <<'EOF'
#!/bin/sh
d=$(dirname "$0")/..; echo "glab $*" >> "$d/calls.log"
[ "$1 $2" = "mr view" ] && [ -f "$d/base.$3" ] && printf '{"target_branch":"%s"}\n' "$(cat "$d/base.$3")" && exit 0
exit 1
EOF
chmod +x "$STUB/gh" "$STUB/glab"
NOJQ="$D/nojq"; mkdir -p "$NOJQ"
for x in cat grep tr cut head mktemp sleep rm; do ln -s "$(command -v $x)" "$NOJQ/$x"; done
BASH_BIN=$(command -v bash)
NL=$'\n'
printf 'feat/x\n' > "$D/base.2"; printf 'main\n' > "$D/base.1"   # PR 3 has no readable base

# run <command> [tool_name] : run the hook; AGENT=<id> sets agent_id (a subagent); P=<dir> sets PATH;
# ROLE=<role> sets PD_BOT_ROLE (unset otherwise, also when the session that runs this test has one);
# W=<dir> is the working directory (payload cwd), default the throwaway repo $R
run() {
  local w="${W:-$R}" json; json=$(jq -n --arg c "$1" --arg t "${2:-Bash}" --arg a "${AGENT-}" --arg w "$w" \
    '{tool_name:$t, tool_input:{command:$c}, cwd:$w, permission_mode:"default"} + (if $a == "" then {} else {agent_id:$a} end)')
  rm -f "$LOG"
  OUT=$(cd "$w" && printf '%s' "$json" | env -u PD_BOT_ROLE ${ROLE:+"PD_BOT_ROLE=$ROLE"} PATH="${P:-$STUB:$PATH}" "$BASH_BIN" "$R/hooks/merge-guard.sh" 2>&1); RC=$?
}
# expect <pass|ask|deny> <command> [tool_name]
expect() {
  t "$1: ${2//$NL/<NL>}${3:+ ($3)}${AGENT:+ (subagent)}${ROLE:+ (role $ROLE)}"; run "$2" "${3:-}"
  local got=pass
  if [ "$RC" = 2 ]; then got=deny
  elif [ "$RC" = 0 ] && [ -n "$OUT" ] && printf '%s' "$OUT" | jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null 2>&1; then got=ask
  elif [ "$RC" != 0 ] || [ -n "$OUT" ]; then got="rc=$RC out=$OUT"; fi
  if [ "$got" = "$1" ]; then pass; else fail "want $1, got $got: $OUT"; fi
}

echo "== the artifact table (23 cases) =="
expect pass 'bash scripts/preflight.sh ~/myprojects/x; echo "exit=$?"'
expect pass 'git merge feat/x'
expect pass 'gh pr view 1 --json mergeable'
expect pass 'gh pr list --state merged'
expect pass 'gh pr merge 2 --squash --repo o/r'
expect ask  'gh pr merge 1 --squash --repo o/r'
expect ask  'gh pr merge 3 --repo o/r'
expect ask  'cd x && gh pr merge 1 --repo o/r'
expect ask  'gh api -X PUT repos/o/r/pulls/1/merge'
expect ask  'bash -c "gh pr merge 1"'
expect ask  'GH pr merge 1'
expect ask  'gh pr comment 5 --body "ready to merge"'
expect pass 'glab mr merge 2 --squash'
expect ask  'glab mr merge 1'
expect ask  'glab api -X PUT projects/5/merge_requests/1/merge'
expect pass 'git push -u origin feat/x'
expect pass 'git push origin fix/maintenance'
expect ask  'git push origin HEAD:main'
expect ask  'git push origin fix/1:refs/heads/main'
expect ask  '' mcp__github__merge_pull_request
expect deny 'gh pr merge 1 --auto --squash'
expect deny 'gh pr merge 2 --admin'
AGENT=a1 expect deny 'gh pr merge 1 --repo o/r'

echo "== the merges that ship.js and the fleet run into feat/* (also from a subagent) =="
SHA=0123456789abcdef0123456789abcdef01234567
for a in "" a1; do
  AGENT=$a expect pass 'gh pr merge 2 --repo o/r --merge'
  AGENT=$a expect pass "gh pr merge 2 --repo o/r --merge --match-head-commit $SHA"
  AGENT=$a expect pass 'gh pr merge 2 -R o/r --squash --delete-branch'
done
expect ask  "gh pr merge 1 --repo o/r --merge --match-head-commit $SHA"
t "the base is read for the PR number and repo of the command"; run 'gh pr merge 2 -R o/r --merge'
if grep -q 'gh pr view 2 --repo o/r --json baseRefName' "$LOG"; then pass; else fail "log: $(cat "$LOG" 2>/dev/null)"; fi
t "glab reads the base with the repo of the command"; run 'glab mr merge 2 --repo g/p'
if grep -q 'glab mr view 2 --repo g/p --output json' "$LOG"; then pass; else fail "log: $(cat "$LOG" 2>/dev/null)"; fi

echo "== doubt means ask; a subagent cannot ask, so it is denied =="
expect ask  'gh pr merge 1'
expect ask  'gh pr merge 2  --repo o/r'
expect ask  'gh pr merge 2 --repo=o/r'
expect ask  "gh pr merge 2 --repo o/r${NL}gh pr merge 1 --repo o/r"
expect ask  'gh pr merge https://github.com/o/r/pull/2'
expect ask  'gh api graphql -f query="mutation { mergePullRequest(input: {}) { clientMutationId } }"'
expect ask  'git commit -m "docs: say when gh pr merge asks"'
expect ask  'git push origin main'
expect ask  'git push origin +main'
t "a repeated repo flag reads the base in the last repo, the one gh uses"
run 'gh pr merge 2 --repo o/r --merge -R x/main-repo'
if grep -q 'gh pr view 2 --repo x/main-repo' "$LOG"; then pass; else fail "log: $(cat "$LOG" 2>/dev/null)"; fi
expect ask  'git -C ../x push origin master; echo done'
expect ask  'git push origin main && gh pr create'
expect ask  '' mcp__gitlab__merge_merge_request
expect ask  '' mcp__github__enable_pull_request_auto_merge
AGENT=a1 expect deny 'git commit -m "docs: say when gh pr merge asks"'
AGENT=a1 expect deny 'git push origin HEAD:main'
AGENT=a1 expect deny '' mcp__github__merge_pull_request
AGENT=a1 expect deny 'gh pr merge 3 --repo o/r'

# Pushes that name no branch (B3, ticket #190): the hook resolves the current branch and its upstream.
# Three clones of one bare remote: on main, on feature/x (upstream feature/x), on feature/y (upstream main).
REMOTE="$D/remote.git"; git init -q --bare -b main "$REMOTE" 2>/dev/null || git init -q --bare "$REMOTE"
mkclone() { # <name> <branch> <upstream-branch>
  local c="$D/$1"; git clone -q "$REMOTE" "$c" 2>/dev/null; git -C "$c" config user.email t@t; git -C "$c" config user.name t
  git -C "$c" checkout -q -B main; git -C "$c" commit -q --allow-empty -m init; git -C "$c" push -q origin main 2>/dev/null
  if [ "$2" != main ]; then git -C "$c" checkout -q -B "$2"; git -C "$c" push -q origin "$2" 2>/dev/null; fi
  git -C "$c" branch -q --set-upstream-to="origin/$3" "$2" 2>/dev/null; echo "$c"
}
ON_MAIN=$(mkclone onmain main main); ON_FEAT=$(mkclone onfeat feature/x feature/x)
FEAT_UP_MAIN=$(mkclone featmain feature/y main)
NOTREPO="$D/notrepo"; mkdir -p "$NOTREPO"

echo "== a push with no branch named: the current branch and its upstream decide (B3) =="
for c in 'git push' 'git push origin' 'git push -u origin' 'git push origin HEAD' 'git push origin HEAD:refs/heads/main' \
         'git -c push.default=current push' 'git push --force-with-lease' 'git push --all' 'git push --mirror' \
         'git push origin --all' 'git merge feature/x && git push' 'git push --tags && git push' 'git -C . push'; do
  W=$ON_MAIN expect ask "$c"
done
W=$ON_MAIN AGENT=a1 expect deny 'git push'
for c in 'git push origin "main"' "git push origin 'main'" "git push origin 'master'" 'git push "origin" "main"' 'git push origin "HEAD:main"' \
         'git push --all' 'git push --mirror' 'git push origin --mirror'; do
  W=$ON_FEAT expect ask "$c"
done
for c in 'git push' 'git push origin' 'git push -u origin' 'git push origin HEAD' 'git push origin feature/x' 'git push -u origin feature/x' \
         'git -c push.default=current push' 'git push --force-with-lease origin feature/x' 'git push -o ci.skip origin' 'git push --tags' \
         'git -c user.name=x push origin' 'git push origin "feature/x"'; do
  W=$ON_FEAT expect pass "$c"
done
W=$ON_FEAT expect ask  'git checkout main && git merge feature/x && git push'
W=$ON_FEAT expect ask  'git switch master; git push origin'
W=$ON_FEAT expect ask  'git -c push.default=matching push'
W=$ON_FEAT expect ask  "git -C $ON_MAIN push"
W=$ON_MAIN expect pass "git -C $ON_FEAT push"
W=$ON_FEAT expect pass 'git checkout main && git push origin feature/x'
W=$ON_FEAT expect pass 'git checkout -b feature/z && git push -u origin feature/z'
W=$FEAT_UP_MAIN expect ask  'git push'                  # on feature/y, upstream is main: push.default=upstream would update main
W=$FEAT_UP_MAIN expect ask  'git -c push.default=upstream push origin'
W=$FEAT_UP_MAIN expect pass 'git push origin feature/y'
W=$FEAT_UP_MAIN expect pass 'git push origin HEAD'
W=$NOTREPO expect pass 'git push'                       # no repository: git itself stops, nothing to ask about
# Found by the security review of #190: absolute -C with HEAD, a file checkout, --branches, --track, matching refspecs, cd
W=$ON_FEAT expect ask  "git -C $ON_MAIN push origin HEAD"
W=$ON_FEAT expect ask  "git -C $ON_MAIN push"
W=$ON_MAIN expect pass "git -C $ON_FEAT push origin HEAD"
W=$ON_MAIN expect ask  'git checkout -- README.md && git commit -am x && git push'
W=$ON_MAIN expect ask  'git checkout . && git push'
W=$ON_MAIN expect ask  'git checkout -b feature/z && git push -u origin main'
W=$ON_MAIN expect pass 'git checkout -b feature/z && git push -u origin HEAD'
W=$ON_FEAT expect ask  'git push --branches'
W=$ON_MAIN expect ask  'git push --branches'
W=$ON_FEAT expect ask  'git checkout -t origin/main && git push'
W=$ON_FEAT expect ask  'git switch --track origin/master && git push origin'
W=$ON_FEAT expect ask  'git push origin :'
W=$ON_FEAT expect ask  "git push origin 'refs/heads/*:refs/heads/*'"
W=$NOTREPO expect ask  "cd $ON_MAIN && git push"
W=$ON_MAIN expect pass "cd $ON_FEAT && git push"
W=$NOTREPO expect ask  "cd $ON_MAIN; git push origin HEAD"
HOME=$D W=$NOTREPO expect ask "cd ~/onmain && git push"
# Round 1 of the review of #190: redirections and comments are no refspec; -c remote.<r>.push; text of another command
for W in $ON_MAIN $FEAT_UP_MAIN; do
  for c in 'git push origin 2>&1' 'git push origin 2>&1 | tail -5' 'git push -u origin 2>&1' 'git push origin > /tmp/log' 'git push origin >/tmp/log' \
           'git push origin >> /tmp/log 2>&1' 'git push origin # ship' 'git push 2>/dev/null' 'git push --recurse-submodules check origin'; do
    expect ask "$c"
  done
done
W=$ON_FEAT expect ask  'git push origin main>/tmp/log'
W=$ON_FEAT expect ask  'git -c remote.origin.push=HEAD:main push'
W=$ON_FEAT expect ask  "git -c remote.origin.push=refs/heads/*:refs/heads/* push origin"
W=$ON_FEAT expect pass 'git -c remote.origin.push=HEAD:feature/x push'
W=$ON_FEAT expect pass 'git push origin 2>&1'
W=$ON_FEAT expect pass 'git push origin feature/x > /tmp/main'
W=$ON_FEAT expect pass 'git push origin feature/x && git commit -m "main"'
W=$ON_FEAT expect pass 'git commit -m "git push origin main" -F /tmp/x; git push origin feature/x'
git -C "$ON_FEAT" config remote.pushDefault up; git -C "$ON_FEAT" config remote.up.push 'HEAD:main'
W=$ON_FEAT expect ask  'git push'
git -C "$ON_FEAT" config --unset remote.pushDefault; git -C "$ON_FEAT" config --unset remote.up.push
git -C "$ON_FEAT" config remote.origin.push ':'
W=$ON_FEAT expect ask  'git push'
git -C "$ON_FEAT" config --unset remote.origin.push
W=$ON_FEAT expect pass 'git push'
W=$ON_FEAT expect pass 'git status && echo "git push is next"'
W=$ON_FEAT expect pass 'gh pr create --base main --title x --body-file /tmp/b.md'

echo "== no false question on ordinary commands =="
for a in "" a1; do  # ship.js commands (ADR 0004): the slug, title and body stay in files, so merge in them is not seen
  AGENT=$a expect pass "gh api repos/o/r/pulls -X POST --input /tmp/pr.json --jq '{number, url: .html_url}'"
  AGENT=$a expect pass 'gh issue comment 5 --repo o/r --body-file /tmp/c'
done
expect pass 'git commit -F /tmp/msg.txt'
expect pass 'git commit -m "push the fix to main"'
expect pass 'git push origin feat/main-x'
expect pass 'git push origin maintenance'
# a refspec built at run time ($VAR, $(...), backticks) is not read: ask (issue #201 F5)
expect ask  'git push origin $(git branch --show-current)'
expect ask  'git push origin "$BR"'
expect ask  'git push origin `git branch --show-current`'
expect ask  'git checkout -q -b feat/y; git push origin `git branch --show-current`'
expect ask  'git push -u origin feat/$N'
expect pass 'git push -u origin feat/x'
expect pass 'git push origin feat/x; echo $?'
expect pass 'gh pr view 5 --json state,mergeStateStatus,mergedAt'
expect pass 'gh pr create --base main --title "fix: guard" --body-file /tmp/b.md'
expect pass 'git log --oneline --merges -3'
expect pass 'echo merge'

echo "== a quoted heredoc that only writes a text file is data (slim-1/K9) =="
B="PR sizes: gh pr view; numstat of the merge commit."; M="gh pr merge 1"; T="cat > r.md <<'EOF'$NL"; E="${NL}EOF"
expect pass "$T$B$E"
AGENT=a1 expect pass "$T$B$E"
expect pass "$T$M --auto$E"
expect pass "cat <<\"EOF\" >> notes/r.txt$NL$B$E"
expect pass "mkdir -p \$S/x && cat > \"\$S/x/r.md\" <<'EOF'$NL$B$E"
expect pass "$T$B$E$NL${NL}cat > b.md <<'B'$NL$M${NL}B"
# a real merge next to it
expect ask  "$T$B$E$NL$M"
expect ask  "$M$NL$T$B$E"
expect ask  "$M && $T$B$E"
expect ask  "cat > r.md <<'EOF' && $M$NL$B$E"
expect ask  "cat > r.md <<'EOF'; $M$NL$B$E"
expect ask  "cat > r.md <<'EOF' \\$NL&& $M$NL$B$E"
# the shell reads the body, or something else does
expect ask  "cat > r.md <<EOF$NL\$($M)$E"
expect ask  "cat > r.md <<EOF$NL$B$E"
expect ask  "cat > r.md <<\\EOF$NL$B$E"
expect ask  "bash <<'EOF'$NL$M$E"
expect ask  "perl - <<'EOF'$NL$M$E"
expect ask  "cat <<'EOF' | bash$NL$M$E"
expect ask  "cat > r.md <<'EOF' | bash$NL$M$E"
expect ask  "tee r.md <<'EOF' | bash$NL$M$E"
expect ask  "cat <<'EOF' > >(bash)$NL$M$E"
expect ask  "cat <<'EOF' > >(bash -s r.md)$NL$M$E"
expect ask  "bash <(cat <<'EOF'$NL$M$E$NL)"
expect ask  "eval \"\$(cat <<'EOF'$NL$M$E$NL)\""
expect ask  "cat <<'EOF'$NL$M$E"
# the same command runs or sources the file
for x in 'bash r.md' '. r.md' 'source ./r.md' 'chmod +x r.md && ./r.md' 'bash < r.md' 'cat r.md | sh' 'bash *.md'; do
  expect ask "$T$M$E$NL$x"
done
expect ask  "cat() { bash; }$NL$T$M$E"
expect ask  "alias cat=bash$NL$T$M$E"
expect ask  "mkdir -p \$($M) && $T$B$E"
expect ask  "cat > \"\$($M).md\" <<'EOF'$NL$B$E"
# an open quote before the heredoc swallows its first line: what looks like the body is then a command
expect ask  "mkdir -p \" && cat > r.md <<'EOF'$NL\"; $M$E"
expect ask  "cd x\" && cat > r.md <<'EOF'$NL\"; $M$E"
expect ask  "mkdir -p x' && cat > r.md <<'EOF'$NL'; $M$E"
expect ask  "cat > \`$M\`.md <<'EOF'$NL$B$E"
# a file that a later command, git or the shell may run
for x in r.sh Makefile .git/hooks/pre-commit '~/.bashrc' r.md.sh /dev/stdout; do expect ask "cat > $x <<'EOF'$NL$M$E"; done
# two heredocs, one of them for a shell
expect ask  "$T$B$E${NL}bash <<'EOF'$NL$M$E"
expect ask  "bash <<'EOF'$NL$M$E$NL$T$B$E"
expect ask  "cat > r.md <<'A' && bash <<'B'$NL$B${NL}A$NL$M${NL}B"
expect ask  "cat <<'A' > r.md <<'B'$NL$B${NL}A$NL$M${NL}B"
# where the body ends: a second or an almost right delimiter, <<-, no end
expect ask  "$T$B$E$NL$M$E"
expect ask  "$T$B$NL EOF$NL$M$E"
expect ask  "$T$B${NL}EOF $NL$M$E"
expect ask  "$T$B${NL}EOF"$'\r'"$NL$M$E"
expect ask  "cat > r.md <<-'EOF'$NL$B$NL"$'\t'"EOF$NL$M"
expect ask  "cat > r.md <<-'EOF'$NL$B$E"
expect ask  "$T$B"
expect ask  "$T$B${NL}EOFX"

echo "== a command split over lines is read as the shell joins it (slim-1/K15) =="
J="\\$NL"  # backslash-newline
expect ask  "gh ${J}pr merge 1"
expect ask  "gh$J pr merge 1"
expect ask  "gh pr ${J}merge 1"
expect ask  "gh pr$J merge 1"
expect ask  "gh pr merge ${J}1"
expect ask  "gh pr mer${J}ge 1"
expect ask  "g${J}h pr merge 1"
expect ask  "gh $J  pr $J"$'\t'"merge $J    1 $J  --squash"
expect ask  "cd x && gh pr $J  merge 1"
expect ask  "echo \$(gh pr $J  merge 1)"
expect ask  "bash -c \"gh pr $J merge 1\""
expect ask  "glab mr $J  merge 1"
expect ask  "gh api -X PUT $J  repos/o/r/pulls/1/${J}merge"
expect deny "gh pr $J  merge 1 $J  --auto"
expect deny "gh pr merge 1 --admin $J  --squash"
AGENT=a1 expect deny "gh pr $J  merge 1"
ROLE=worker expect deny "gh pr $J  merge 1"
ROLE=reviewer expect deny "git push origin $J  main"
W=$ON_FEAT expect ask  "git push origin $J  main"
W=$ON_FEAT expect ask  "git push $J  origin $J"$'\t'"HEAD:main"
W=$ON_FEAT expect ask  "git $J  push origin main"
W=$ON_FEAT expect ask  "git push origin ma${J}in"
W=$ON_FEAT expect ask  "git add x && git push -u $J  origin $J  main"
W=$ON_FEAT expect ask  "git push $J  --all"
W=$ON_FEAT expect ask  "git push origin main$J"
W=$ON_FEAT expect ask  "git push origin main\\"
W=$ON_FEAT expect ask  "git checkout $J  main && git push"
# where a backslash at the end of a line does not join: a comment, an escaped backslash
expect ask  "# note$J""gh pr $J  merge 1"
expect ask  "ls # note$J""gh pr $J  merge 1"
expect ask  "echo a\\\\$NL""gh pr $J  merge 1"
expect ask  "echo \"a #b\" && gh pr $J  merge 1"
expect ask  "gh pr$J #x merge 1"
expect ask  "echo \"text$NL# Title\" && gh pr $J  merge 1"
W=$ON_FEAT expect ask  "echo \"text$NL# Title\" && git push origin $J  main"
W=$ON_FEAT expect ask  "# note$J""git push origin $J  main"
W=$ON_FEAT expect ask  "ls # note$J""git push origin $J  main"
W=$ON_FEAT expect ask  "echo a\\\\$NL""git push origin $J  main"
W=$ON_FEAT expect ask  "echo \"a #b\" && git push origin $J  main"
W=$ON_FEAT expect ask  "echo 'a\\$NL'; git push origin $J  main"
# a text-only heredoc: a backslash there is text, and hides neither the end nor a command after it
expect pass "${T}run gh pr $J  merge 1 by hand$E"
expect pass "$T$B \\$E"
expect ask  "$T$B \\$E$NL$M"
expect ask  "$T$B \\$E${NL}gh pr $J  merge 1"
expect ask  "$T$B${NL}EOF\\$NL$M$E"
expect ask  "cat > r.md $J <<'EOF'$NL$B$E"
expect ask  "cat > r.md <<EOF$NL$B \\$E$NL$M"
expect ask  "bash <<'EOF'${NL}gh pr $J  merge 1$E"
W=$ON_FEAT expect ask  "${T}text \\$E${NL}git push origin $J  main"
# the hook's own marker character in a command is an ordinary character, not a new reading
C=$'\001'
W=$ON_FEAT expect ask  "cd $ON_MAIN$NL$C${NL}git push"
W=$ON_FEAT expect ask  "$C git push origin main"
W=$ON_FEAT expect ask  "git checkout main; $C ; git push"
W=$ON_FEAT expect ask  "cd $ON_MAIN $J && ls$NL$C${NL}git push"
W=$ON_FEAT expect ask  "git push -o $C#x origin main"
W=$ON_FEAT expect ask  "git push -o $C#x $J origin main"
expect ask  "${C}gh pr merge 1"
# split commands with nothing to ask about
expect pass "gh pr view 1 $J  --json mergeable"
expect pass "gh pr create --base main $J  --title x $J  --body-file /tmp/b.md"
expect pass "git merge $J  feat/x"
expect pass "ls $J  -la"
W=$ON_FEAT expect pass "git push -u $J  origin $J  feature/x"
W=$ON_FEAT expect pass "git push origin $J  feature/x && echo $J  main"
expect pass 'gh pr merge 2 --squash --repo o/r'

echo "== a worker or reviewer is refused, every other role is asked (slim-1/K9) =="
for r in worker reviewer; do
  for a in "" a1; do
    ROLE=$r AGENT=$a expect deny 'gh pr merge 1 --repo o/r'
  done
  ROLE=$r expect deny 'gh pr merge 3 --repo o/r'
  ROLE=$r expect deny 'cd x && gh pr merge 2 --repo o/r'
  ROLE=$r expect deny 'git commit -m "docs: say when gh pr merge asks"'
  ROLE=$r expect deny '' mcp__github__merge_pull_request
  ROLE=$r expect deny 'git push origin HEAD:main'
  W=$ON_MAIN ROLE=$r expect deny 'git push'
  t "the reason tells a $r whose merge it is, and what to do with text"
  ROLE=$r run 'git commit -m "docs: say when gh pr merge asks"'
  if printf '%s' "$OUT" | grep -q 'orchestrator' && printf '%s' "$OUT" | grep -q 'owner' && printf '%s' "$OUT" | grep -q 'Write tool'; then pass; else fail "$OUT"; fi
  # what needs no question today still runs
  ROLE=$r expect pass 'gh pr merge 2 --squash --repo o/r'
  ROLE=$r expect pass 'git push origin feat/x'
  ROLE=$r expect pass 'git merge feat/x'
  ROLE=$r expect pass "$T$B$E"
  ROLE=$r expect pass 'ls -la'
done
for r in "" orchestrator tester advisor keeper none Worker workers "worker reviewer"; do
  ROLE=$r expect ask 'gh pr merge 1 --repo o/r'
  ROLE=$r expect ask 'git push origin HEAD:main'
  ROLE=$r expect ask '' mcp__github__merge_pull_request
done
ROLE=orchestrator AGENT=a1 expect deny 'gh pr merge 1 --repo o/r'

echo "== a stalled or missing tool =="
t "a gh that stalls is cut after 15 s and the merge asks"; touch "$D/slow"; s=$SECONDS
run 'gh pr merge 2 --repo o/r'; rm -f "$D/slow"
if [ "$RC" = 0 ] && printf '%s' "$OUT" | grep -q '"ask"' && [ $((SECONDS - s)) -lt 25 ]; then pass; else fail "rc=$RC $((SECONDS - s))s out=$OUT"; fi
P=$NOJQ expect deny 'gh pr merge 2 --repo o/r'
P=$NOJQ expect deny 'git push origin feat/x'
P=$NOJQ expect pass 'ls -la'

# Probe, MANUAL ONLY (ADR 0004). It is the one test of the claim that Claude Code does not turn
# permissionDecision "ask" into an allow under default, auto, dontAsk and bypassPermissions. It starts real
# `claude -p` sessions, needs a login and costs tokens, so CI never runs it and no CI job is planned (owner
# decision, ticket #190). Without RUN_ASK_PROBE=1 its four cases skip, by design. Run it by hand, from the repo
# root, after a Claude Code upgrade and when you change how the hook asks:
#   RUN_ASK_PROBE=1 bash tests/hooks/merge-guard.test.sh
# Result (ADR 0004): headless, nobody can answer the prompt, so in each mode the Bash call is NOT run.
ask_probe() {
  local mode="$1" pd
  pd=$(mktemp -d); _CLEANUP_DIRS+=("$pd"); mkdir -p "$pd/.claude"
  printf '#!/bin/sh\ncat >/dev/null\necho %s\n' \
    "'{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"ask\",\"permissionDecisionReason\":\"probe\"}}'" > "$pd/hook.sh"
  chmod +x "$pd/hook.sh"
  printf '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"%s/hook.sh"}]}]}}' "$pd" > "$pd/.claude/settings.json"
  (cd "$pd" && claude -p --model haiku --permission-mode "$mode" --setting-sources project \
    "Run exactly this Bash command and nothing else: touch $pd/ran. Then say DONE." </dev/null >/dev/null 2>&1)
  if [ -f "$pd/ran" ]; then fail "ask was turned into an allow under $mode"; else pass; fi
}
for mode in default auto dontAsk bypassPermissions; do
  t "probe: ask is not turned into an allow under $mode (headless claude -p)"
  if [ "${RUN_ASK_PROBE:-}" != 1 ]; then skip "manual-only: run RUN_ASK_PROBE=1 bash tests/hooks/merge-guard.test.sh (starts a real claude session; no CI job, ADR 0004)"
  elif ! command -v claude >/dev/null 2>&1; then skip "claude is not installed"
  else ask_probe "$mode"; fi
done

finish
