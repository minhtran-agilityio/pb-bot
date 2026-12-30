# Specs

`specs/` is local scratch space. Keep it gitignored: nothing here is committed or shared.

A ticket's working notes go in one folder, `specs/<slug>/`, and every step uses the same slug: the
ticket id and a short title (`412-profile-page`), or a short kebab name for free text. Write the files
that help. The templates are in the pd-bot plugin, `templates/specs/`; drop a section that does not
apply.

| File | Written by | What it holds |
|---|---|---|
| `intent.md` | `pd-intake`; `pd-shape` adds to it | The request verbatim, the goal, acceptance criteria `AC<n>`, out of scope, verdict, depth and confirmed decisions. |
| `plan.md` | `writing-plans` | The steps, each with Files, Effort, Done-when and a parallel group. |
| `brief.md` | `pd-shape` | The feature brief the owner confirmed; for a prototype slice, the behavior table B1..Bn that the tests, the browser check and the PR use. |
| `research-brief.md` | `xia2`, depth L | What exists and what to reuse. |
| `prototype.html` | `pd-shape` (slice mode) | The prototype the slice was shaped from. Not used when `.claude/pd-bot.json` names a tracked `prototype` file. |
| `diagnosis.md` | `diagnosing-bugs` | The loop, the hypotheses and the confirmed cause. |
| `design.md` | `pd-shape` | The chosen approach and the options it beat. |
| `decision.md` | every step that decides | One entry `D<n>` per decision: decision, why, how to reverse, and the ADR path when one was written. |
| `design-choices.md` | `pd-work`, UI change | The table of design choices the PR shows. |

Anything worth keeping goes to a tracked place as well: durable decisions and depth L designs to
`docs/adr/`, reusable learnings to `docs/solutions/`. Delete a folder when you no longer need it.
