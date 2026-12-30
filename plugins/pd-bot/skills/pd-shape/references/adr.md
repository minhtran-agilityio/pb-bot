# Repo-level decisions as ADRs

An ADR records a decision for the whole repository. It must meet all 3: hard to reverse; affects architecture, data,
security or what users see beyond this feature; had two or more real options.

After the owner's yes, run these one at a time and show the exact command, because each raises a permission prompt that
shows only the command. A denied one ends the ADR step: say which, and keep the decision in the brief.

1. A separate worktree leaves your own branch untouched: `git fetch origin <default>`, then
   `git worktree add -b adr/<slug> <scratch path>/adr-<slug> origin/<default>`.
2. In it, the next numbered `docs/adr/NNNN-<slug>.md`, with the frontmatter and sections of the newest ADR there,
   `stage: grilling`, `decided_by: owner`, `status: accepted`.
3. `git add docs/adr`, show the owner `git diff --cached`, commit, `git push -u origin adr/<slug>` and `gh pr create` into
   the default branch; the owner merges it. Remove the worktree and put the ADR path in the brief.

An agent's own repo-level decision, made without the owner, gets `status: proposed` and names the agent in `decided_by`,
so the owner can reverse it.
