# Handoff — pd-bot state (2026-12-16)

Read this first when you take over. `CLAUDE.md` holds the rules and layout; this file holds where
things stand.

## What pd-bot is

A Claude Code plugin that takes a ticket to a reviewed pull request: `pd-intake` (ready? size?),
`pd-shape` (settle open decisions with the owner), `pd-work` (one worker owns the ticket),
`pd-review` (a different session checks the diff against the owner's words and runs the tests),
`pd-finishing-a-development-branch` (push, open the PR; a human merges). `pd-orchestrate` runs many
tickets at once with Pod Bay sessions. Hooks block secrets in commits and ask before merges.

## State

- v0.8.3 is the latest release (2026-12-16).
- v0.7.0 (PR #208, ADR 0008): goals and criteria instead of procedures and checking scripts.
- v0.8.0 (PR #210, ADR 0009): no Python or JS left; 15 dev-workflow skills; tests that only grep skill
  prose are gone; the suite is bash only.
- v0.8.1 (PR #214): tests run to the change, full suite once per ticket.
- v0.8.2 (PR #216): the orchestrator stops each fleet session once it has reported and nothing waits
  on it, and restarts a reused session with fresh settings.
- v0.8.3 (PR #219, #220): shellcheck is pinned to 0.11.0 (`scripts/shellcheck-version`; install
  with `scripts/install-shellcheck.sh`); `scripts/check-no-python.sh` enforces ADR 0009 in the suite;
  the last `python3` uses are bash and run on macOS bash 3.2 and BSD awk.
- Skills kept: setup, intake, shape, xia2 (research), writing-plans, diagnosing-bugs, work, review,
  verify, finishing-a-development-branch, tickets, orchestrate, advise, compound (`uat` merged into
  `verify` by ADR 0010).
- Unreleased (ADR 0010): a prototype slice goes from one owner-confirmed behavior table
  (`pd-shape` slice mode) to a failing test per row, one blind `pd-verify` run and a PR that shows
  the table; tickets come from the project's tracker recipe (`.claude/pd-bot/tracker.md`, GitHub
  and Tazko examples). The ADR's pilot was skipped on purpose; no slice has run through it yet.
- Test scope (`pd-work/references/test-scope.md`) (v0.8.1): each round runs only the tests the diff can affect;
  the full suite runs once per ticket (CI or the reviewer). Gyre ticket PS-import ran full Playwright
  7 times per worker (~2 h 15 min); a targeted run takes ~30 s.

## How pd-bot compares (READMEs read 2026-12-10)

| Tool | Its strength | pd-bot |
|---|---|---|
| obra/superpowers | mandatory TDD, two-stage review | review by a separate session, not a subagent; bug fixes start with a red test |
| mattpocock/skills | grill-with-docs, wayfinder, small composable skills | same grill loop (`pd-shape`), plus an intake gate and a fleet |
| EveryInc compound-engineering | `docs/solutions/` lessons read by later plans | same store; workers now compound before the PR |
| github/spec-kit, BMAD | written specs, a constitution, fast lane vs full depth | plan depth now follows intake's S / M / L; far less ceremony, no Python/uv/Node setup |
| garrytan/gstack | browser QA, destructive-command guard | `pd-verify` runs an owner-confirmed behavior table in a real browser; merge guard and secrets scan |

Where pd-bot leads: review by an independent session with rules read from the base branch; a
fleet of workers with capacity checks and run notes that survive compaction; the only merge guard;
a READY / CONFIRM / GRILL / BLOCKED gate before work; "done" names what was and was not run.

## Open work

No workflow issue is open. #201 and #202 were fixed in #210; the
fleet-check, test-venv and wiki issues (#194, #151, #187, #149, #140–#148) and #17 were closed as not
planned. The other open issues concern `apps/` (Shape Board; Pod Board was removed), outside the workflow.

All eight ideas from the comparison are in, or were already there: `pd-shape` keeps a glossary and
names which scope items each decision blocks; review already covers spec and correctness;
`pd-diagnosing-bugs` already reproduces and minimizes.

Left from the agent-SDLC audit of 2026-12-15 (items 1–3 shipped in v0.8.3), by leverage:

1. `fleet-reconcile.sh`: compare `podbay-dev ls` with the run notes and print the sessions to stop,
   tested against a fake `podbay-dev` on PATH. It would replace the prose that v0.8.2 added for
   session clean-up (`pd-orchestrate/references/podbay.md`).
2. A `claude plugin eval` suite for `pd-intake` (sample tickets with a known verdict and size), with
   the built-in no-plugin baseline. Each run costs model calls.
3. A REVIEW.md PR (owner approval) that drops the row on deriving the project root from a script's
   own location: `check-hook-root-source.sh` now covers every shell file under `plugins/pd-bot/`.
4. A local bash 3.2 check: Linux machines miss bash 3.2 and BSD awk bugs until macOS CI runs.
   `docker run --rm -i bash:3.2` reproduces the bash ones; Debian's `original-awk` is the awk macOS
   ships (`nawk` on Ubuntu is mawk).
5. `tests/scripts/fleet-clean-rust.test.sh` takes about 180 s of the suite's serial time; the likely
   cause, one system-wide `lsof` per case, is not measured.

## Stale branches

`fix/172` (merged as #205) and `feat/fleet-runlog` (its run log was removed by #208) need no work.
