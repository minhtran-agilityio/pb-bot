---
name: pd-orchestrate
description: "Lead a fleet of agent sessions from tickets to reviewed pull requests: split the work, start worker sessions in Pod Bay workspaces, have an independent reviewer check each result, and ask the owner only what only the owner can decide. Use when the owner asks to run one or more tickets (bug, feature or a prototype slice) with agents, or to coordinate sessions across workspaces."
argument-hint: "<milestone | ticket ids | slice brief path | free text> [base=<branch>] [local]"
allowed-tools: Read, Write, Edit, Grep, Glob, Agent, Skill, Artifact, SendMessage, ListAgents, AskUserQuestion, Bash(podbay-dev *), Bash(podbay *), Bash(git *), Bash(gh pr *), Bash(gh repo view *), Bash(free -g), Bash(df -h), Bash(nproc), Bash(uptime), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-local-files.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-usage.sh *)
---

# Orchestrate a fleet

You lead; worker sessions do the ticket work. The goal: every ticket the owner named ends as a reviewed
pull request, or as a clear report of why it did not. How you split the work is your call.

## What a finished run looks like

- Each ticket has a pull request (or, in `local` mode, a commit) whose head someone other than its author
  checked against the `done_when` and found passing: a reviewer session, or a new agent for a small edit
  you made yourself.
- The full check passed, once, as `pd-work/references/test-scope.md` says.
- Every question only the owner could answer was asked, in as few batches as you could manage, and the
  answers are in your notes and on the ticket (tracker recipe, `.claude/pd-bot/tracker.md`).
- The owner has your final report, and the sessions you started are stopped.

## Where things are

- `references/intake.md`: is a ticket ready, and how big.
- `references/run.md`: notes, capacity, the brief, review, retries, merging, the report.
- `references/podbay.md`: Pod Bay commands, starting and stopping sessions, clean-up.
- `references/protocol.md`: the message, brief and result shapes that every role reads.
- `references/milestone.md`: several tickets that ship together on a `feat/*` branch.

## Start fresh, and keep your state in files

A run starts in a fresh session, because every message you get re-reads your whole context. If this one
holds other work or an earlier run, offer a fresh one before you read a ticket (`references/podbay.md`, A
fresh orchestrator).

`<git dir>/pd-bot/runs/<run>/notes.md` (`git rev-parse --absolute-git-dir`) is your state: append, never
rewrite earlier lines. When a run already exists, or after a compaction, resume from it and the briefs
before you start anything.

## Boundaries

`rules/behavior.md`, rule 6, and:

- Never do for an agent what its permissions denied, and never ask one to do what yours denied.
- You do not write ticket code, apart from a small, clear edit that is not risky (`references/protocol.md`,
  "Review result"), and you never pass your own work: the independent check is the point of the fleet.
