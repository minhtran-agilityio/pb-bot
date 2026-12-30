# pd-bot skills

Skills run as `/pd-bot:<skill>`; an agent type is `pd-bot:<role>`. Each skill states a goal, the reasons behind its rules
and what done looks like; the agent using it picks the method.

| Skill | What it leaves behind |
|---|---|
| `pd-setup` | A project set up once: scaffold, project file, deny rules, tracker recipe |
| `pd-orchestrate` | One reviewed PR per ticket and a final report. It first checks that a ticket is ready, and runs worker, reviewer and tester as sessions of their own |
| `pd-shape` | For open decisions: an owner-confirmed `specs/<slug>/brief.md`, in slice mode with a behavior table (ADR 0010) |
| `pd-work` | One worker's commits on its branch and a short report |
| `pd-review` | `pass` or `changes` with findings, against the owner's verbatim request, from tests the reviewer ran |
| `pd-verify` | A PASS or FAIL table from assertions, a still per row, blind to plan and diff |
| `pd-finishing-a-development-branch` | Branch pushed, one PR; a human merges |

Agents in `agents/`: `implementer`, `researcher`, `advisor`, and `security-reviewer` for risky changes.
