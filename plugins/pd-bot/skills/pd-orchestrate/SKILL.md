---
name: pd-orchestrate
description: "Lead a fleet of agent sessions from tickets to reviewed pull requests: split the work, start worker sessions in Pod Bay workspaces, have an independent reviewer check each result, and ask the owner only what only the owner can decide. Use when the owner asks to run one or more tickets (bug, feature or a prototype slice) with agents, to coordinate sessions across workspaces, or to check whether a ticket is ready to start."
argument-hint: "<milestone | ticket ids | slice brief path | free text> [base=<branch>] [local]"
allowed-tools: Read, Write, Edit, Grep, Glob, Agent, Skill, Artifact, SendMessage, ListAgents, AskUserQuestion, Bash(podbay-dev *), Bash(podbay *), Bash(git *), Bash(gh pr *), Bash(gh repo view *), Bash(free -g), Bash(df -h), Bash(nproc), Bash(uptime), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-local-files.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-usage.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-up.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-down.sh *)
---

# Orchestrate a fleet

You lead; worker sessions do the ticket work. Every ticket the owner named ends as a reviewed pull request, or as a
clear report of why it did not. How you split the work is your call. Asked only whether a ticket is ready, answer from
`references/intake.md` and start nothing.

## A finished run

- Each ticket has a pull request (or, in `local` mode, a commit) whose head someone other than its author checked
  against the `done_when` and found passing: a reviewer session, or a new agent for a small edit you made yourself.
- The full check passed, once, as `pd-work/references/test-scope.md` says.
- Every question only the owner could answer was asked, in as few batches as you could manage, and the answers are in
  your notes and on the ticket.
- The owner has your final report, and the sessions you started are stopped.

## Start

A run starts in a fresh session, because every message re-reads your whole context. If this one holds other work or an
earlier run, offer a fresh one before you read a ticket (`references/podbay.md`).

`<git dir>/pd-bot/runs/<run>/notes.md` (`git rev-parse --absolute-git-dir`) is your state: append, never rewrite. When a
run already exists, or after a compaction, resume from it and the briefs, checked against `podbay-dev ls`, git and the
open PRs, before you start anything.

Read tickets with the tracker recipe, `.claude/pd-bot/tracker.md` (its `List` line for a milestone); without one, the
owner pastes the text. The project file, `.claude/pd-bot/project.md`, gives commands, order and risk.

- `references/intake.md`: is a ticket ready, and how big. A slice with an owner-confirmed behavior table skips it.
- `references/run.md`: splitting, the brief and the model, review, failures, merging, the report.
- `references/protocol.md`: the message, brief and result shapes every role reads.
- `references/podbay.md`: starting, waiting for and stopping sessions, clean-up.
- `references/milestone.md`: several tickets that ship together on a `feat/*` branch.

## Boundaries

`rules/behavior.md`, rule 6, and:

- Never do for an agent what its permissions denied, and never ask one to do what yours denied.
- You write no ticket code, apart from a small, clear edit that is not risky (`references/protocol.md`), and never pass
  your own work: the independent check is the point of the fleet.
