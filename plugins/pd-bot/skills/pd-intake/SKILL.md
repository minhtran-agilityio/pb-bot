---
name: pd-intake
description: "Readiness check for one ticket (a ticket id, a pasted ticket or free text): READY, CONFIRM, GRILL or BLOCKED, and a size of S, M or L. Use before starting work on a ticket."
allowed-tools: Read, Write, Grep, Glob, AskUserQuestion, Bash(ls *), Bash(test -n *)
---

# Intake: is this ticket ready?

Goal: whoever works the ticket can start without guessing what the owner wants, and can tell when
it is done. Read the ticket with the project's tracker recipe (`.claude/pd-bot/tracker.md`;
contract in `${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`), or the text the owner pasted.
Look up facts yourself in the code and docs (the owner answers decisions, not facts), and write
`specs/<slug>/intent.md` from `${CLAUDE_PLUGIN_ROOT}/templates/specs/intent.md` with the owner's
request quoted verbatim. Do not plan or implement. A slice brief with an owner-confirmed
behavior table (`pd-shape` slice mode) skips intake: the table already is the check. The project
file (`${CLAUDE_PLUGIN_ROOT}/templates/project/README.md`) names what is risky and goes together here.

When `.claude/pd-bot.json` has `prototype` and the ticket's only spec is a claude.ai artifact link, never
open it; say in Reason that the spec belongs in the tracked file or the ticket text (`rules/behavior.md` rule 7).

## Verdict

- **READY**: the goal fits one sentence; each acceptance criterion can be checked by a command or
  visible behavior; scope is clear; dependencies are done; no decision is left for a human; and
  a `Verify:` row exists (a line starting `Verify:` in the body or a Confirmed decisions comment),
  or the ticket itself states the exact check (a repro with its expected result, or criteria with
  exact values). Then write that check as the `Verify:` row in `intent.md` and say so in Reason:
  it restates the owner's words, so it is not a decision to ask about.
- **CONFIRM**: one to three small decisions remain. Ask each with a recommended answer that "yes"
  accepts. A missing `Verify:` row that the ticket's words do not settle is one of them: draft the row as
  the recommended answer; the accepted row goes into the Confirmed decisions comment. If the row logs in, check the login
  variables first: `references/verify-login.md`.
- **GRILL**: the ticket is important or its decisions run deep (auth or security, data migration
  or deletion, a public contract, money, an irreversible action, cross-module design, or the label
  `grill`): `pd-bot:pd-shape` with the owner.
- **BLOCKED**: too large (propose a split) or a dependency is missing (name it).

Size (**S** small and local, **M** several parts or a design choice, **L** cross-cutting or risky)
is a hint for effort and model choice. A bug fix goes through
`${CLAUDE_PLUGIN_ROOT}/skills/pd-diagnosing-bugs/SKILL.md` (Read it; it blocks the Skill tool).

## Output

```text
Intent: "<the owner's request, verbatim>"
Slug: <slug>
Verdict: READY | CONFIRM | GRILL | BLOCKED
Depth: S | M | L
Deps: <ticket numbers, or none>
Questions: <numbered, each with a recommended answer, or none>
Reason: <one or two sentences>
```

## Auto mode

With `Mode: auto` the caller cannot answer questions. Take each recommended answer and return it
in `decisions[]` (`{title, context, options, decision, why, consequences, how_to_reverse,
confidence, needs_review}`). A drafted `Verify:` row is a decision with `needs_review: true`;
append it to the ticket's confirmed text. When you are blocked or unsure, say so with
`needs_advisor: true` and the question.
