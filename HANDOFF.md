# Handoff — pd-bot state (2026-12-10)

Read this first when you take over. `CLAUDE.md` holds the rules and layout; this file holds where
things stand.

## What pd-bot is

A Claude Code plugin that takes a ticket to a reviewed pull request: `pd-intake` (ready? size?),
`pd-shape` (settle open decisions with the owner), `pd-work` (one worker owns the ticket),
`pd-review` (a different session checks the diff against the owner's words and runs the tests),
`pd-finishing-a-development-branch` (push, open the PR; a human merges). `pd-orchestrate` runs many
tickets at once with Pod Bay sessions. Hooks block secrets in commits and ask before merges.

## State

- v0.7.0 (PR #208, ADR 0008): goals and criteria instead of procedures and checking scripts.
- This branch (ADR 0009): no Python or JS left; 15 dev-workflow skills; tests that only grep skill
  prose are gone; the suite is bash only.
- Skills kept: setup, intake, shape, xia2 (research), writing-plans, diagnosing-bugs, work, review,
  uat, verify, finishing-a-development-branch, tickets, orchestrate, advise, compound.

## How pd-bot compares (READMEs read 2026-12-10)

| Tool | Its strength | pd-bot |
|---|---|---|
| obra/superpowers | mandatory TDD, two-stage review | review by a separate session, not a subagent; bug fixes start with a red test |
| mattpocock/skills | grill-with-docs, wayfinder, small composable skills | same grill loop (`pd-shape`), plus an intake gate and a fleet |
| EveryInc compound-engineering | `docs/solutions/` lessons read by later plans | same store; workers now compound before the PR |
| github/spec-kit, BMAD | written specs, a constitution, fast lane vs full depth | plan depth now follows intake's S / M / L; far less ceremony, no Python/uv/Node setup |
| garrytan/gstack | browser QA, destructive-command guard | `pd-uat` / `pd-verify` in a real browser; merge guard and secrets scan |

Where pd-bot leads: review by an independent session with rules read from the base branch; a
fleet of workers with capacity checks and run notes that survive compaction; the only merge guard;
a READY / CONFIRM / GRILL / BLOCKED gate before work; "done" names what was and was not run.

## Open work

Workflow issues (apps/ is out of scope for the workflow goal):
- #201: F4 (secrets-scan) and F5 (merge-guard) are fixed in PR #210; F2, F3 and F6 are moot
  (stop-evidence and the py39 checker are gone); the run-time directory case is a stated limit of
  secrets-scan and the hook has a 30 s timeout. Nothing open: close #201 after the merge.
- #194, #151, #187 and the wiki epic #149 (#140–#148) concern removed or experimental tooling
  (fleet-check, wiki_gen.py): close or rescope them.

All eight ideas from the comparison are in, or were already there: `pd-shape` keeps a glossary and
names which scope items each decision blocks; review already covers spec and correctness;
`pd-diagnosing-bugs` already reproduces and minimizes.

## Stale branches

`fix/172` (merged as #205) and `feat/fleet-runlog` (its run log was removed by #208) need no work.
