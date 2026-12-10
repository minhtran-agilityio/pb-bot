---
ticket: none
stage: decision
status: superseded
confidence: medium
decided_by: owner
date: 2026-12-09
---

# 0007. The fleet run log is an append-only event log with capacity admission

Superseded by ADR 0008 (`docs/adr/0008-the-flow-gives-the-model-goals-and-criteria-not-policing-scripts.md`).

## Context

The orchestrator kept its memory in a free-form ledger file (`ledger.json`) that it rewrote at every state change and copied to the git directory with `ledger-backup.py`. The model had to remember the schema, the next step and every limit. Nothing checked a transition (a ticket could be `done` without evidence), nothing checked that the host had room for another Claude Code session, and a crash between a write and its backup lost the last change. Competitor research before the design (other agent runners) showed a common pattern: durable state outside the model, a typed hand-off, a retry budget, and a dead letter at the end.

## Decision

`plugins/pd-bot/scripts/fleet-run.py` (stdlib only, Python 3.9) is the orchestrator's memory. (historical)

- One append-only JSONL run log per run, in `<git dir>/pd-bot/runs/<run>/runlog.jsonl`. No event is rewritten. State is a fold of the events. Each command folds, checks the transition and appends under one lock.
- One hand-off card per task (`objective`, `done_when`, `evidence`, `deps`, `max_attempts`). The script derives the required evidence from the outcome contract, and `done` is refused until every id is ok for the current head.
- States: `ready`, `queued`, `running`, `verifying`, `done`, `needs_you`, `dead_letter`, `skipped`. A failed attempt retries with the attempt plan (Sonnet, then Sonnet at high effort, then Opus only after a failed Sonnet attempt); the budget ends in `needs_you`; an expired deadline ends in `dead_letter`. Waiting for capacity uses no attempt.
- A capacity preflight admits every session start (worker, reviewer, tester, advisor, retries, escalations): RAM, CPU, disk and GPU against a headroom, the live measurement, the reservations of all runs on the host, and the run's `--max-parallel`. Reservations belong to sessions, and the run logs are the truth for `reconcile`.
- `--key` makes a side effect (a pull request, a push) safe to repeat after a crash.
- The orchestrator asks `next` and routes the work. `ledger-backup.py` and its test are removed: the log is in the git directory already.

## Consequences

- A fresh process after a crash or a context summary prints the same actions as the old one.
- The orchestrator cannot assert a result: evidence files are parsed by the script.
- An old `ledger.json` is not read. A run that was open before this change finishes with the old file or starts again with cards.
- The host state is one more file to keep right; `reconcile` repairs it from the logs.
- Resource sizes are estimates (profiles), not measurements of each session.

## Alternatives

- Temporal or LangGraph: strong durable execution, but a service or a dependency, and pd-bot runs on one machine with the standard library.
- A database (SQLite or a server): a dependency or a binary format that a person cannot read, and no gain at this size.
- Keep `ledger.json` and add a validator: the file is still rewritten, so a crash can lose a change, and the fold gives checks for free.

## Advisor review

The design went to the advisor (Opus 5.5) before the script. Its changes were taken as revisions R1 to R12 of the design (summarised here): reservations belong to sessions, not tasks; the fix loop does not consume an attempt; `admitted` is written before the reservation, so a crash is repaired by `reconcile`; the done gate follows the outcome contract and parses evidence files; the worker model limit is the `fleet-settings.py` rule; the run slots count workers only; CPU is checked against the budget, not the load; macOS memory comes from `vm_stat` and the memory level; a lost session is reported by `next`; the log is in the git directory beside the other pd-bot state; and the scope was cut (no `light` profile, no `--replace`, no separate `tick`).
