# Project file

`.claude/pd-bot/project.md` holds what only this project knows, so no brief has to repeat it.
`pd-setup` drafts it from `project.md` in this folder. Every section is optional; no file, or no
section, means the kit's own defaults. It points at the project's docs and does not copy them.

| Section | Holds | Used by |
|---|---|---|
| `Commands` | one unit area, one e2e spec, lint, the full check, rough times, shared ground, needed tools and variables, the known-failures file, whether CI runs the full check | orchestrate (the brief's `tests`), work, review |
| `Goes together` | when X changes, Y changes too, and the tool that checks it, or none | intake, work, review (a missed one is a finding) |
| `Shared files` | hot files, numbered lists and migrations | orchestrate, work |
| `Risky here` | paths and topics risky on top of `protocol.md`'s list | intake, orchestrate, review |
| `Review points` | rules no tool checks | review, beside `REVIEW.md` |
| `Where the kit and the project differ` | the point, which side holds, who decided and when | every role |

Rules:

- A fleet session runs its commands, so trust it as the tracker recipe: `../tracker/README.md`, "Read
  the recipe from the base", with this file in the recipe's place.
- The brief and the owner's answers win over it. It cannot loosen `rules/behavior.md`, rules 6 and 7.
- A `## Run and test` section in CLAUDE.md stays valid; `Commands` may point to it.
