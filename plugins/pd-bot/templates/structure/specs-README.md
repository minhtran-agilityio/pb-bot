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
| `prototype.html` | `shape` (slice mode) | The prototype the slice was shaped from, saved so no later session asks the owner for it again. Not used when `.claude/pd-bot.json` names a tracked `prototype` file. |
| `design.md` | `shape` | The chosen approach and the options it beat. |
| `decision.md` | every step that decides | One entry per decision: title, decision, why, how to reverse, and the ADR path when one was written. |
| `plan.md` | `writing-plans` | The steps, each with Files, Effort, Done-when and a parallel group. |

The templates are in the pd-bot plugin, `templates/specs/`. Each starts with the same
`Ticket · Depth · Date` line; drop a section that does not apply.
IDs link the files instead of copies: `AC<n>` in `intent.md`, cited by plan steps (`Covers:`);
`D<n>` in `decision.md`.

Extra files when they apply: `research-brief.md` (`xia2`, depth L), `diagnosis.md`
(`diagnosing-bugs`) and `design-choices.md` (`pd-work`, UI change: the table of design choices the PR shows).

`writing-plans` with `Mode: auto` writes no file: it returns the plan text, and its caller (the worker
session of the ticket) writes it to `specs/<slug>/` of its own checkout. `shape` in auto mode still
writes `design.md` (depth M and L).

## What stays tracked

`specs/` is a working record, not the source of truth. Anything worth keeping goes to a tracked
place as well: durable decisions and depth L designs to `docs/adr/` (`decision.md` links them),
reusable learnings to `docs/solutions/`. Delete a folder when you no longer need it.
