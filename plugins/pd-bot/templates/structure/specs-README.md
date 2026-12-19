# Specs

`specs/` is local scratch space. Keep it gitignored: nothing here is committed or shared.

A ticket's working notes go in one folder, `specs/<slug>/`; write the files that help. Intake picks the slug:
the ticket id and a short title (`412-profile-page`), or a short kebab name for free text. Every
later step uses the same slug.

## Flow files

| File | Usually written by | What it holds |
|---|---|---|
| `intent.md` | `intake`; `shape` adds to it | The request verbatim, the goal, the acceptance criteria, out of scope, the verdict and depth, and the confirmed decisions. |
| `brief.md` | `shape` | The feature brief the owner confirmed; for a prototype slice, the behavior table B1..Bn that the tests, the browser check and the PR use. |
| `prototype.html` | `shape` (slice mode) | The prototype the slice was shaped from, saved so no later session asks the owner for it again. |
| `design.md` | `shape` (depth M and L); `writing-plans` (depth S) | The chosen approach and the options it beat. At depth S this is a few lines. |
| `decision.md` | every step that decides | One entry per decision: title, decision, why, how to reverse, and the ADR path when one was written. |
| `plan.md` | `writing-plans` | The steps, each with Files, Effort, Done-when and a parallel group. At depth S this is one or two steps. |
| `summary.md` | `finishing-a-development-branch` | What shipped: branch, PR, commits, the verify commands and their output, review results, and any deviation from the plan. |

The templates are in the pd-bot plugin, `templates/specs/`. Each starts with the same
`Ticket · Depth · Date` line; drop a section that does not apply.
IDs link the files instead of copies: `AC<n>` in `intent.md`, cited by plan steps (`Covers:`) and
the summary's Verify table; `D<n>` in `decision.md`, cited by the summary.

Extra files when they apply: `research-brief.md` (`xia2`, depth L) and `diagnosis.md`
(`diagnosing-bugs`).

A step that runs with `Mode: auto` writes no `specs/` file. It returns the text, and its caller (the
worker session of the ticket) writes the files to `specs/<slug>/` of its own checkout. The Write tool
refuses a report file such as `summary.md` from a subagent, so the session itself writes `summary.md`.

## What stays tracked

`specs/` is a working record, not the source of truth. Anything worth keeping goes to a tracked
place as well:

- durable decisions and depth L designs: `docs/adr/` (`decision.md` links them)
- reusable learnings: `docs/solutions/`

Delete a folder when you no longer need it.

See [../skills/README.md](../skills/README.md) for the workflow map.
