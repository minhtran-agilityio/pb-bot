# pd-bot skills

Skills run as `/pd-bot:<skill>`; an agent type is `pd-bot:<role>`. A skill states a goal and what done looks like; the
agent picks the method.

| Skill | What it leaves behind |
|---|---|
| `pd-setup` | A project set up once |
| `pd-orchestrate` | One reviewed PR per ticket and a final report. It first checks that a ticket is ready, and runs worker, reviewer and tester as sessions of their own |
| `pd-shape` | For open decisions: an owner-confirmed `specs/<slug>/brief.md`, in slice mode with a behavior table (ADR 0010) |
| `pd-work` | One worker's commits on its branch and a short report |
| `pd-review` | `pass` or `changes` with findings |
| `pd-verify` | A PASS or FAIL table with a still per row |
| `pd-finishing-a-development-branch` | Branch pushed, one PR; a human merges |

Agents in `agents/`: `implementer`, `researcher`, `advisor`, and `security-reviewer` for risky changes.
