---
name: pd-writing-plans
description: "Turn an agreed goal (and design or research, when they exist) into a short plan of steps in specs/<slug>/plan.md. Use when the work has enough moving parts that a written plan helps, or to split work across implementer agents."
allowed-tools: Read, Write, Grep, Glob, AskUserQuestion
---

# Writing Plans

A plan is worth writing when the work has several moving parts, or when steps go to separate
agents that need a clear contract. Size it to intake's size: S needs no plan; M a few steps; L a
plan a reader with no context could follow, with exact paths and a check per step.

Read `specs/<slug>/intent.md`, and `specs/<slug>/design.md`, a design ADR in `docs/adr/` and
`research-brief.md` when they exist. Write `specs/<slug>/plan.md` (local scratch) from
`${CLAUDE_PLUGIN_ROOT}/templates/specs/plan.md`.

## A good step

Small enough for one agent, checkable on its own:

- **Files**: the paths it creates or changes.
- **Covers**: the acceptance criteria (`AC1`, `AC2`) it proves.
- **Effort**: `low`, `medium` or `high`, with one line on why.
- **Done-when**: a command and its expected result, because "looks right" cannot be checked.
- **Parallel group**: steps that touch different files can share a group and run at the same
  time; steps that touch the same file go in separate groups, in order.

Write the checks first where you can, then the work that makes them pass. Format: `## Goal` (one
sentence), then `## Steps` with `### 1. <title>   (group A)` and the fields above as bullets.

## Auto mode

With `Mode: auto` the caller cannot answer. Take the recommended option on any ambiguity, return
it in `decisions[]`, and return the plan text instead of writing files. When blocked or unsure,
return `needs_advisor: true` with the question.
