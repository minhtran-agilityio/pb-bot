# pd-bot skills

Skills run as `/pd-bot:<skill>`; an agent type is `pd-bot:<role>`. Each skill states a goal, the
reasons behind its rules, and what done looks like; the agent using it picks the method. The
`SKILL.md` of each skill is the source for its behavior.

## How work flows

There is no fixed stage order. A ticket needs: an owner request clear enough to start
(`pd-intake`, `pd-shape` when decisions are open), a worker who owns it end to end (`pd-work`),
one independent review of the finished diff against the owner's verbatim request (`pd-review`),
and a PR that a human merges (`pd-finishing-a-development-branch`). Everything else is a tool the
worker reaches for when the ticket calls for it.

In a fleet run (`pd-orchestrate`) the main session assigns one worker session per ticket in a Pod
Bay workspace, a separate session reviews, and an advisor session (`pd-advise`) helps when the
orchestrator is stuck.

A prototype slice (one part of a prototype, ADR 0010) takes a shorter path: `pd-shape` in slice
mode saves the prototype and ends on an owner-confirmed behavior table (B1..Bn); the worker writes a
failing test per row before the code; a session other than the worker runs the table in the browser
with `pd-verify`, blind to plan and diff; the PR shows the table with PASS or FAIL per row and the
stills. No `pd-tickets`, no second intake.

Tickets live in the project's own tracker. Skills read and comment on them through the project's
tracker recipe, `.claude/pd-bot/tracker.md`, which `pd-setup` writes (GitHub and Tazko examples in
`templates/tracker/`); without one, the owner pastes the ticket text.

A bug fix starts with a test that fails for the reported reason (`pd-diagnosing-bugs`).

Tests run to the change: each round runs the tests and e2e specs the diff can affect, and the
full suite runs once per ticket, by CI or the reviewer (`pd-work/references/test-scope.md`).

## Skills

| Skill | Use it when | Output |
|---|---|---|
| `pd-setup` | Once per project after installing the plugin (user-invoked) | Scaffold, `## Run and test` proposal (targeted, full and e2e commands), merged deny rules, `specs/` ignored, orchestrator role choice, token trim, tracker recipe |
| `pd-intake` | Before starting a ticket | READY / CONFIRM / GRILL / BLOCKED, a size S / M / L, `specs/<slug>/intent.md` |
| `pd-shape` | A finalized prototype, one part of a prototype (slice mode), a GRILL ticket, or an unclear approach | An owner-confirmed `specs/<slug>/brief.md` (in slice mode with `prototype.html` and a behavior table); a design note when useful; ADR PR only for an accepted repo-level decision |
| `pd-xia2` | Before building on code or a library nobody has explained | A research brief, cited |
| `pd-writing-plans` | The work has enough moving parts that a written plan helps | `specs/<slug>/plan.md` |
| `pd-diagnosing-bugs` | A bug fix (user- or intake-invoked; Read its `SKILL.md`, it blocks the Skill tool) | A confirmed cause, a red test, then the fix |
| `pd-work` | A worker session got a ticket | Commits on its branch and a short plain report |
| `pd-review` | A review request arrives | `pass` or `changes` with findings, from tests the reviewer ran |
| `pd-verify` | A behavior table or a `Verify:` row is ready to run on the app (blind to plan and diff for a table) | A PASS or FAIL table from assertions, a still per row |
| `pd-finishing-a-development-branch` | The branch is done | Tests run, branch pushed, one PR; never merges |
| `pd-tickets` | The owner has a brief and wants GitHub issues (user-invoked; GitHub only, a slice skips it) | GitHub issues, an epic, an optional milestone |
| `pd-orchestrate` | The owner asks to run tickets with agent sessions | One PR per ticket, a final report; stops each session once it has reported |
| `pd-advise` | An advisor session gets a request | A solution with diagnosis and risks |
| `pd-compound` | A session produced a reusable learning | A lesson in `docs/solutions/<category>/<slug>.md` (and its `INDEX.md` line) or an ADR in `docs/adr/` |

Agents in `agents/`: `implementer`, `researcher`, `advisor`, and `security-reviewer` for risky
changes.

## Knowledge

`pd-compound` writes lessons to `docs/solutions/` (and updates its `INDEX.md`) and ADRs to `docs/adr/`; `pd-shape` and
`pd-xia2` read them. Decisions go to `docs/adr/`. Schema:
`docs/solutions/README.md` (scaffolded by `/pd-bot:pd-setup`).

## Hooks

`session-rules.sh` delivers `rules/behavior.md`; `session-role.sh` gives the main Pod Bay session
its orchestrator role; `secrets-scan.sh` blocks secrets in a commit; `merge-guard.sh` asks the owner
before a merge outside `feat/*` (ADR 0004).
`hooks/clean-worktrees.sh` removes merged worktrees and branches after a merge and at session start; every run (post-merge and session start) also skips a worktree another live process uses.

The full table is in the root `CLAUDE.md`.
