# pd-bot skills

Skills run as `/pd-bot:<skill>`; an agent type is `pd-bot:<role>`. Each skill states a goal, the reasons
behind its rules, and what done looks like; the agent using it picks the method. The `SKILL.md` of each
skill is the source for its behavior.

A ticket needs an owner request clear enough to start (`pd-intake`, or `pd-shape` when decisions are open), a
worker who owns it end to end (`pd-work`), one independent review of the finished diff against the owner's
verbatim request (`pd-review`), and a PR that a human merges. In a fleet run (`pd-orchestrate`) each of these
is a session of its own. A prototype slice (ADR 0010) goes from one owner-confirmed behavior table to the PR:
`pd-shape` slice mode, `pd-work`, a blind `pd-verify` run.

| Skill | What it leaves behind |
|---|---|
| `pd-tickets` | GitHub issues, an epic, an optional milestone |
| `pd-setup` | Scaffold, project file or `## Run and test` proposal, merged deny rules, `specs/` ignored, orchestrator role choice, token trim, tracker recipe |
| `pd-writing-plans` | `specs/<slug>/plan.md` |
| `pd-intake` | READY / CONFIRM / GRILL / BLOCKED, a size S / M / L, `specs/<slug>/intent.md` |
| `pd-xia2` | A research brief, cited |
| `pd-shape` | An owner-confirmed `specs/<slug>/brief.md` (in slice mode with a behavior table); a design note when useful; an ADR PR only for an accepted repo-level decision |
| `pd-diagnosing-bugs` | A confirmed cause, a red test, then the fix |
| `pd-work` | Commits on its branch and a short plain report |
| `pd-compound` | A lesson in `docs/solutions/<category>/<slug>.md` (and its `INDEX.md` line) or an ADR in `docs/adr/` |
| `pd-review` | `pass` or `changes` with findings, from tests the reviewer ran |
| `pd-advise` | A solution with diagnosis and risks |
| `pd-verify` | A PASS or FAIL table from assertions, a still per row |
| `pd-finishing-a-development-branch` | Tests run, branch pushed, one PR; never merges |
| `pd-orchestrate` | One PR per ticket, a final report; stops each session once it has reported |

Agents in `agents/`: `implementer`, `researcher`, `advisor`, and `security-reviewer` for risky changes.

Where the shared rules live: boundaries in `rules/behavior.md`, which tests run when in
`pd-work/references/test-scope.md`, messages and briefs in `pd-orchestrate/references/protocol.md`, the tracker
recipe in `templates/tracker/README.md`, hooks in `hooks/README.md`, lessons in `docs/solutions/README.md`
(scaffolded by `/pd-bot:pd-setup`).
