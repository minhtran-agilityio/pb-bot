# Specs

`specs/` is local scratch space, gitignored: nothing here is committed or shared. A ticket's working notes go in one
folder, `specs/<slug>/`, and every step uses the same slug: the ticket id and a short title (`412-profile-page`), or a
short kebab name for free text. Write only the files that help.

| File | What it holds |
|---|---|
| `intent.md` | The request verbatim, the goal, acceptance criteria, out of scope, verdict, size, confirmed decisions |
| `brief.md` | From `pd-shape`: the feature brief the owner confirmed; for a prototype slice, the behavior table B1..Bn that the tests, the browser check and the PR use |
| `prototype.html` | The prototype a slice was shaped from, unless `.claude/pd-bot.json` names a tracked `prototype` file |
| `design.md`, `decision.md` | The chosen approach and what it beat; one entry `D<n>` per decision |
| `plan.md`, `design-choices.md` | A worker's steps; the design choices of a UI change that the PR shows |

Durable decisions and size L designs also go to `docs/adr/`, reusable learnings to `docs/solutions/`. Delete a folder when
you no longer need it.
