---
ticket: none
stage: decision
status: accepted
confidence: medium
decided_by: owner
date: 2026-12-10
---

# 0008. The flow gives the model goals and criteria, not policing scripts

## Context

pd-bot grew a layer of structure that made up for weaker models:
- a run log CLI that checked every state change and parsed evidence files before it allowed `done`;
- evidence checkers that ran before a merge;
- a Stop hook that blocked the end of a session until it saw test output;
- a hook that reminded the session to review a new PR;
- a script that refused Opus for a worker at depth S or M;
- five fixed specialist agents and a mandated order of stages;
- a ratchet on the wording of prompts.

The article "Unhobbling agent harnesses" (Anthropic, 2026-12-08) measured this kind of structure on current models. Verification rituals, a reviewer at each step, mandated delegation and boosters raised cost by 11 % to 89 % with no gain in accuracy. Its advice: give goals, the reasons behind them and completion criteria; check once against clear criteria at the end; keep required approvals and real boundaries; show the real limits; treat each part of the harness as a hypothesis.

The owner decided to follow that advice for the whole flow.

## Decision

- **Removed.** These parts are gone:
  - `fleet-run.py` and its run log CLI;
  - `fleet-check.sh` and `fleet-gate.sh`;
  - `plan_groups.py`;
  - the `stop-evidence` and `pr-opened` hooks;
  - the worker model guard in `fleet-settings.py`;
  - the agents `test-runner`, `task-reviewer`, `intent-reviewer`, `qa-writer` and `qa-verifier`;
  - the skills `pd-intent-review` and `pd-implement`;
  - the STE prose baseline check.
- **The orchestrator decides.** It splits, orders and parallelizes the work itself. It gives each worker a short brief (objective, context, done_when, what to show) and picks each model and effort by judgment.
- **One check, at the end.** A different session reviews the finished work against the owner's request and the done_when, once, and runs the tests itself. A failed task is retried a few times. After that, the owner gets one specific question.
- **State is a plain file.** The orchestrator keeps it in `<git dir>/pd-bot/runs/<run>/notes.md` and writes it itself. A new orchestrator resumes by reading it.
- **Capacity is a fact to read, not a reservation system.** The orchestrator reads the free memory, disk and running sessions with plain shell before it starts a session, and it waits instead of overloading the machine.
- **Kept as boundaries:**
  - `merge-guard.sh`: a merge into main needs the owner's approval of that PR;
  - `secrets-scan.sh`;
  - the deny rules in `settings.json`;
  - no force-push, never touching secrets, never weakening a test, a failing repro test before a bug fix;
  - `clean-worktrees.sh` and the session role and rules hooks.
- **Repo checks stay.** The CI checks that the plugin loads and that skills do not pre-allow wide commands are checks of this repository, not of the model at work.

## Consequences

- Less text to load and fewer extra sessions on each ticket. The model can use a better method than the one written down.
- Nothing stops a session that claims "done" without running the tests. The independent review at the end, and the owner's approval for main, are the checks.
- A run's notes can be incomplete or wrong. The orchestrator checks them against `podbay-dev ls`, git and the open PRs when it resumes.
- Each removed part can come back if a measured failure shows that it is needed (the article's "treat it as a hypothesis").
- ADR 0007 is superseded.

## Alternatives

- **Keep the run log CLI but stop gating `done`.** It is still 2,300 lines that the model must learn, for state that a plain notes file holds.
- **Remove the boundaries too.** Not wanted: approvals and secret handling protect against actions that cannot be undone, and the article keeps them.
