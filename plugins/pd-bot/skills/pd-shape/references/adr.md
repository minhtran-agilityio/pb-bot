# Repo-level decisions as ADRs

An ADR records a decision for the whole repository; a brief records the decisions of one feature.
Propose an ADR only when the decision meets all 3: it is hard to reverse; it affects architecture,
data, security or what users see beyond this feature; and it had two or more real options.

## When the owner says yes

Each command below shows the owner a permission prompt. Run them one at a time and show the exact
command, because a prompt shows only the command, not what it sends. A denied command ends the ADR
step: say which, and keep the decision in the brief.

1. Write `specs/<slug>/adr-decisions.json` (`{"run": "<slug>", "decisions": [...]}`), each with
   `stage: grilling`, `adr: true`, `owner_confirmed: true`, `decided_by: owner` and the fields in
   `${CLAUDE_PLUGIN_ROOT}/skills/pd-decision-record/SKILL.md`.
2. Branch from the fetched default branch in a separate worktree, so your own branch is untouched:
   `git fetch origin <default>`, then
   `git worktree add -b adr/<slug> <scratch path>/adr-<slug> origin/<default>`. In it run
   `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/write_adrs.py --input <file> --adr-dir <worktree>/docs/adr`
   (exit 2: fix the input).
3. `git add docs/adr`, show the owner `git diff --cached`, then `git commit`,
   `git push -u origin adr/<slug>` and `gh pr create` into the default branch.
   Never push to the default branch. Remove the worktree (`git worktree remove <path>`).
4. Add the ADR paths to the brief's `ADRs` section. The owner merges the PR.
