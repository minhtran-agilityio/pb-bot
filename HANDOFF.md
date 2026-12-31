# Handoff — pd-bot state (2026-12-22)

Read this first when you take over. `CLAUDE.md` holds the rules and layout; this file holds where
things stand.

## What pd-bot is

A Claude Code plugin that takes a ticket to a reviewed pull request: an intake step (ready? size?), `pd-shape` (settle
open decisions with the owner), `pd-work` (one worker owns the ticket), `pd-review` (a different session checks the diff
against the owner's words and runs the tests), `pd-finishing-a-development-branch` (push, open the PR; a human merges).
`pd-orchestrate` runs many tickets at once with Pod Bay sessions. Hooks block secrets in commits and ask before merges.

## State

- v0.12.0 is the latest release (2026-12-31). `CHANGELOG.md` has what each release changed.
- Design in force: goals and criteria instead of procedures (ADR 0008); bash only (ADR 0009); a
  prototype slice goes from one owner-confirmed behavior table to tests, one blind `pd-verify` run and
  the PR (ADR 0010; no slice has run through it yet); tickets through the project's tracker recipe.
- Also in force: ADR 0011 (only text a model cannot know, one home per rule, seven skills removed, two scripts that open
  and close a session). Three bugs ran on it and on v0.11.2: no clear loss of quality, no proven saving.
- Since v0.10.0 a fleet run uses one brief file per ticket, one report after the pass, and one
  full check: CI, or the reviewer when CI does not cover it.
- Not measured yet: whether that saves tokens and time. Gyre measures its next tickets with
  `fleet-usage.sh`; compare them with its earlier runs.

## How pd-bot compares (READMEs read 2026-12-10)

| Tool | Its strength | pd-bot |
|---|---|---|
| obra/superpowers | mandatory TDD, two-stage review | review by a separate session, not a subagent; bug fixes start with a red test |
| mattpocock/skills | grill-with-docs, wayfinder, small composable skills | same grill loop (`pd-shape`), plus an intake gate and a fleet |
| EveryInc compound-engineering | `docs/solutions/` lessons read by later plans | same store; workers write lessons before the review |
| github/spec-kit, BMAD | written specs, a constitution, fast lane vs full depth | plan depth now follows intake's S / M / L; far less ceremony, no Python/uv/Node setup |
| garrytan/gstack | browser QA, destructive-command guard | `pd-verify` runs an owner-confirmed behavior table in a real browser; merge guard and secrets scan |

Where pd-bot leads: review by an independent session with rules read from the base branch; a
fleet of workers with capacity checks and run notes that survive compaction; the only merge guard;
a READY / CONFIRM / GRILL / BLOCKED gate before work; "done" names what was and was not run.

## Open work

No workflow issue is open. #201 and #202 were fixed in #210; the
fleet-check, test-venv and wiki issues (#194, #151, #187, #149, #140–#148) and #17 were closed as not
planned. The apps (Pod Board, Shape Board) are gone; their code stays at tags `v0.9.4` and `v0.10.1`.

All eight ideas from the comparison are in, or were already there: `pd-shape` keeps a glossary and
names which scope items each decision blocks; review already covers spec and correctness;
a bug fix starts with a failing test (`rules/behavior.md`).

Left from the agent-SDLC audit of 2026-12-15 (items 1–3 shipped in v0.8.3), by leverage:

1. `fleet-reconcile.sh`: compare `podbay-dev ls` with the run notes and print the sessions to stop, tested against a
   fake `podbay-dev` on PATH. `fleet-down.sh` closes one session; nothing yet finds the ones to close
   (`pd-orchestrate/references/podbay.md`).
2. A `claude plugin eval` suite for the intake step (`pd-orchestrate/references/intake.md`: sample tickets with a known
   verdict and size), with the built-in no-plugin baseline. Each run costs model calls, and the owner has decided
   against an eval for ADR 0011.
3. A REVIEW.md PR (owner approval) that drops the row on deriving the project root from a script's
   own location: `check-hook-root-source.sh` now covers every shell file under `plugins/pd-bot/`.
4. A local bash 3.2 check: Linux machines miss bash 3.2 and BSD awk bugs, and CI no longer runs macOS.
   `docker run --rm -i bash:3.2` reproduces the bash ones; Debian's `original-awk` is the awk macOS
   ships (`nawk` on Ubuntu is mawk).

## Stale branches

`fix/172` (merged as #205) and `feat/fleet-runlog` (its run log was removed by #208) need no work.
