# Repo-level decisions as ADRs

An ADR records a decision for the whole repository; a brief records the decisions of one feature. Propose
an ADR only when the decision meets all 3: it is hard to reverse; it affects architecture, data, security
or what users see beyond this feature; and it had two or more real options.

When the owner says yes, run these one at a time and show the exact command, because each raises a
permission prompt that shows only the command. A denied command ends the ADR step: say which, and keep the
decision in the brief.

1. Work in a separate worktree, so your own branch is untouched: `git fetch origin <default>`, then
   `git worktree add -b adr/<slug> <scratch path>/adr-<slug> origin/<default>`.
2. In it write the next numbered `docs/adr/NNNN-<slug>.md`, with the frontmatter and sections of the newest
   ADR there, `stage: grilling`, `decided_by: owner`, `status: accepted`.
3. `git add docs/adr`, show the owner `git diff --cached`, then commit, `git push -u origin adr/<slug>` and
   `gh pr create` into the default branch; the owner merges it. Remove the worktree.
4. Add the ADR path to the brief's `ADRs` section.

An agent's own repo-level decision, made without the owner, gets `status: proposed` and names the agent in
`decided_by`, so the owner can reverse it.
