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

A bug fix starts with a test that fails for the reported reason (`pd-diagnosing-bugs`).

## Skills

| Skill | Use it when | Output |
|---|---|---|
| `pd-setup` | Once per project after installing the plugin (user-invoked) | Scaffold, `## Run and test` proposal, merged deny rules, `specs/` ignored |
| `pd-intake` | Before starting a ticket | READY / CONFIRM / GRILL / BLOCKED, a size S / M / L, `specs/<slug>/intent.md` |
| `pd-shape` | A finalized prototype, a GRILL ticket, or an unclear approach | An owner-confirmed `specs/<slug>/brief.md`; a design note when useful; ADR PR only for an accepted repo-level decision |
| `pd-xia2` | Before building on code or a library nobody has explained | A research brief, cited |
| `pd-writing-plans` | The work has enough moving parts that a written plan helps | `specs/<slug>/plan.md` |
| `pd-diagnosing-bugs` | A bug fix (user- or intake-invoked; Read its `SKILL.md`, it blocks the Skill tool) | A confirmed cause, a red test, then the fix |
| `pd-work` | A worker session got a ticket | Commits on its branch and a short plain report |
| `pd-review` | A review request arrives | `pass` or `changes` with findings, from tests the reviewer ran |
| `pd-uat` | Checking the running app against the owner's words, blind to plan and diff | A scenario table with PASS or FAIL per AC |
| `pd-verify` | A ticket has a `Verify:` row and its code is ready | A pass or fail table from assertions |
| `pd-finishing-a-development-branch` | The branch is done | Tests run, branch pushed, one PR; never merges |
| `pd-decision-record` | An agent decided something without asking | `decisions[]`, ADR files for the few that warrant one, a PR `## Decisions` section |
| `pd-tickets` | The owner has a brief and wants issues (user-invoked) | GitHub issues, an epic, an optional milestone |
| `pd-orchestrate` | The owner asks to run tickets with agent sessions | One PR per ticket, a final report |
| `pd-advise` | An advisor session gets a request | A solution with diagnosis and risks |
| `pd-compound` | A session produced a reusable learning | `docs/solutions/<category>/<slug>.md`, rebuilt `INDEX.md` |
| `pd-recall` | Starting a task, to see what `docs/solutions/` knows (user-invoked, read-only) | Matching records and a search surface |
| `pd-session-retro` | After a session with friction (user-invoked) | Ranked fix proposals; edits nothing |
| `pd-release-notes` | Drafting GitHub Release notes (`/pd-bot:pd-release-notes`); breaking changes come from a `!:` title, a `BREAKING CHANGE:` footer or a breaking label | A draft plus a fact-list JSON |
| `pd-release-summary` | A plain-language release summary from that fact list (user-invoked) | `docs/releases/v<version>-summary.md` |
| `pd-asd-ste100` | Writing English that an agent or tool must read without help | Text in ASD-STE100 style |

Agents in `agents/`: `implementer`, `researcher`, `advisor`, and `security-reviewer` for risky
changes.

## Knowledge

`pd-compound` writes lessons to `docs/solutions/` and rebuilds its `INDEX.md`; `pd-shape`,
`pd-xia2` and `pd-recall` read them. Decisions go to `docs/adr/`. Schema:
`docs/solutions/README.md` (scaffolded by `/pd-bot:pd-setup`).

## Hooks

`session-rules.sh` delivers `rules/behavior.md`; `session-role.sh` gives the main Pod Bay session
its orchestrator role; `secrets-scan.sh` blocks secrets in a commit; `merge-guard.sh` asks the owner
before a merge outside `feat/*` (ADR 0004).
`hooks/clean-worktrees.sh` removes merged worktrees and branches after a merge and at session start; every run (post-merge and session start) also skips a worktree another live process uses.

The full table is in the root `CLAUDE.md`.
