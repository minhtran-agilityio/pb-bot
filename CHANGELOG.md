# Changelog

All notable changes to this harness are recorded here. Format follows
[Keep a Changelog](https://keepachangelog.com/); versions are tracked in the root `VERSION`
file. Versions change only in the release PR (see the release section of `AGENTS.md`); the bump (**patch** for fixes and docs,
**minor** for a new skill or hook or a changed contract, **major** for a breaking change) is chosen when releasing.

## [Unreleased]

## [0.12.0] — 2026-12-31

### Added

- `fleet-up.sh` and `fleet-down.sh` (plugin `scripts/`) open and close a fleet session in one call: workspace, settings, local files, brief, start and label; then stop, restore, usage numbers, saved `specs/` and `ws-rm`. Each stops at the first step that fails and never deletes a file itself. `fleet-down.sh --remove` refuses while a `specs/` in the workspace holds unsaved files; `--discard-specs` accepts the loss.

### Removed

- **Breaking:** seven skills (ADR 0011): `pd-tickets`, `pd-writing-plans`, `pd-xia2`, `pd-diagnosing-bugs`, `pd-compound`, `pd-advise` and `pd-intake`. Calls to these names stop working. What replaces each: tickets from a brief, `templates/tracker/README.md`; the readiness check, `/pd-bot:pd-orchestrate` (`references/intake.md`); plans, research and bug causes, `pd-work`; lessons, the `docs/solutions/` README that `pd-setup` scaffolds; an advisor session, `pd-orchestrate/references/advice.md`. The message types and the `advisor` role stay.

### Changed

- The kit text is about 40% shorter, and each shared rule has one home (table in ADR 0011). Files are arranged by what one role has to decide, and `fleet-up.sh` and `fleet-down.sh` replace the steps for opening and closing a session. No eval was run. In a small trial (three real bugs, one run each on v0.11.2 and on this text, fixes compared blind) quality showed no clear loss, and total cost was about the same (3% lower); a saving is not proven.
- `templates/specs/design.md` and `decision.md` are gone; `pd-shape` says what those notes hold.
- `pd-shape`: before approaches are compared, it states the belief that would make the asked-for solution right, another explanation that predicts different evidence, and the smallest test that could change the decision.
- `publish-check.sh` (secret scan before text goes into a ticket) moved to the plugin's `scripts/` folder.

### Pull requests

- refactor!: slim kit, 41% less prompt text (ADR 0011) (PR #269)

## [0.11.2] — 2026-12-30

### Fixed

- A workspace local file is no longer copied through a symlinked parent folder onto a file outside the workspace; the copy and `--check` now refuse it.

### Changed

- CI runs the test suite on ubuntu only: macOS runners queued too long and held up merges. The scripts must still run on macOS bash 3.2, which CI no longer checks.
- For a UI change, the worker keeps a short table of the design choices the ticket and the prototype left open (decision, other options, why), and the PR shows it under Decisions, so the owner can correct a choice by its row.
- `pd-shape` states the user's problem, the real limits and the smallest change that solves it before it compares approaches.
- `milestone.md` no longer tells the orchestrator to skip the full check for a single ticket on a `feat/*` branch; `run.md` already required it.

### Pull requests

- ci: drop the macOS test job (PR #265)
- docs(skills): show open design choices on the PR, and shape from the problem (PR #266)
- fix(fleet): refuse local files behind a symlinked folder (PR #267)

## [0.11.1] — 2026-12-25

### Changed

- The full check runs once, as the last step. Tickets into a `feat/*` branch pass on their targeted tests (and CI, where it runs on them); where CI does not run the full check on the PR into main, the whole-feature reviewer runs it on the tip, and the PR is not ready without it. The early full run for lanes is gone.

### Pull requests

- docs(skills): one full check, as the last step (PR #263)

## [0.11.0] — 2026-12-25

### Added

- A project file, `.claude/pd-bot/project.md` (contract and template in `templates/project/`): commands, what goes together, shared files, risky paths, review points, and where the kit and the project differ. `pd-setup` drafts it.
- `pd-orchestrate`: migration and list numbers and hot files are handed out before parallel tickets; lanes for many small fixes on one `feat/*` branch.

### Changed

- A red full check reruns the failed tests alone, and one that only passes alone is named, not called green.
- `pd-review` reads a fix's own diff for a new fault.

### Pull requests

- feat(skills): a project file for a project's own rules, and lanes for many small fixes (PR #261)

## [0.10.3] — 2026-12-23

### Changed

- `fleet-usage.sh` takes `--since <UTC time>`, a second call replaces a session's rows instead of appending them, and the `full_checks` column is now `heavy_runs`.
- `pd-orchestrate`: after a run the orchestrator has the owner restart it with `/clear`; the known-failures file exists before the first review and missing tools are reported before the first full check.
- `pd-setup` offers the one-hour subagent cache for the project (`merge-trim.sh --subagent-cache-1h`).
- A head that only merges the base in needs no new full check once one has finished for the ticket, unless a conflict was resolved in code or tests or a fix went beyond the merge; `test-scope.md` says what such a head needs, lost decisions included.
- `fleet-heavy.sh` tells a waiter how many other runs wait.
- `pd-orchestrate`: once the final check starts, a new ask from the owner becomes its own ticket.

### Pull requests

- fix(fleet): trustworthy usage numbers, and fewer repeated checks (PR #259)

## [0.10.2] — 2026-12-22

### Changed

- Where no CI runs the full check, the reviewer runs it once, on the head it is about to pass. The old wording, "once per round", read as every round.

### Fixed

- README, HANDOFF and the scaffolded `specs/` and `docs/solutions/` READMEs match the current rules and templates, found with `/claude-api prompt-audit`.

### Removed

- The Shape Board app (`apps/pod-shape`), with its CI workflow, `ui-designer` agent, issue template and design lint; its code stays at tag `v0.10.1`.

### Pull requests

- chore: remove Shape Board and bring the docs up to date (PR #257)

## [0.10.1] — 2026-12-22

### Changed

- `pd-work`: a worker does not rerun tests that passed on the same code or benchmark unasked, and lists other work it noticed instead of doing it. Risky changes are still checked as much as they need.
- The orchestrator may make a small, clear edit itself when it is not risky, on a branch of its own and after an independent review passed (ADR 0002, amended). Everything larger still goes to a worker.
- `pd-orchestrate`: a UI ticket with a prototype or a design carries a picture of each screen it changes, and the worker reports where its own screenshot differs.

### Fixed

- Skill text that contradicted other files or named a wrong path, found with `/claude-api prompt-audit`: a milestone tester gets the scenarios as a file instead of an artifact, and `pd-setup`, `verify-login.md`, `ui-evidence.md`, `toolbox.md` and the skills README match the current rules.

### Pull requests

- docs(work): check enough and no more, and give UI tickets a picture (PR #254)
- feat(orchestrator): allow a small, clear edit without a worker session (PR #255)

## [0.10.0] — 2026-12-22

### Added

- `scripts/fleet-heavy.sh`: heavy test runs on one machine take turns.
- `scripts/fleet-usage.sh`: saves a run's usage numbers per session and subagent, with no transcript text, so two versions of the kit can be compared.

### Changed

- Fleet protocol: worker and reviewer share one brief file per ticket, with `tests` and `scope`; the worker sends one report, after the pass; the orchestrator keeps no standing idle subscription.
- The full check runs once per head, in CI. The orchestrator reads from the CI config whether it covers the ticket's base branch; the reviewer runs whatever CI does not cover, once per round. The worker runs the tests that cover its change.
- When the base moves after a review passed, the kit now says when nothing is needed, when the base is merged in once, and that spec changes on it are read before the merge. One ticket per worker context.
- `pd-orchestrate`: a run starts in a fresh session, usage numbers are saved before a workspace is removed, and hard tickets start at effort `medium` and go to `high` on a retry.
- Subagents that wait for long runs keep a 1-hour prompt cache (`implementer`, and every subagent of a fleet session).
- `merge-guard`: a worker or reviewer session is refused instead of asked, so it does not wait for the owner. All other sessions still ask.
- UI evidence on a PR needs `gh` 2.99.0 or newer; the `pr-evidence` branch fallback is gone.
- Skills, templates and hook headers say each rule once. The compound lesson and ticket templates are one file each.

### Fixed

- `fleet-clean-rust.sh` keeps a `target/` when git fails or its answer cannot be trusted, and prints the reason. Before, it could delete a committed `target/`.
- `merge-guard`: a command that only writes a quoted heredoc to a text file is no longer stopped because its text mentions a merge.
- `merge-guard`: a merge, or a push to main, that is split over lines with a backslash raises the question like one on a single line. Before, it passed.
- This repo's stop check no longer starts itself without end when `hooks/stop-check.sh` changes, and its clean-up test takes about 25 seconds instead of more than six minutes.

### Removed

- The Pod Board app (`apps/pod-board`); its code stays at tag `v0.9.4`.
- The unused `pd-setup` script `merge-allow.sh`, `pd-verify`'s base mode, the unused summary and critical-patterns-header templates, a second design template, and the `agents/PROJECT.md` fallback.

### Pull requests

- feat: a leaner fleet flow, fewer prompts, and Pod Board removed (PR #252)

## [0.9.4] — 2026-12-22

### Changed

- Models: Opus 5.5 becomes Opus 5.6 and Sonnet 5.5 becomes Sonnet 5.6 in the agents (`advisor`,
  `security-reviewer`, `implementer`) and in the model guidance. Coding tasks start on Sonnet 5.6 at
  effort `medium`; worker and reviewer effort levels are unchanged.
- `researcher` runs at effort `medium`: it had no `effort` field, so the documented `low` never applied,
  and Anthropic recommends starting Haiku 5.5 at `medium`.
- `pd-work` no longer mentions a time budget; no brief carries one.

### Pull requests

- feat(models): move the kit to Opus 5.6 and Sonnet 5.6 (PR #239)
- docs(models): one model table, researcher effort medium, current keeper and UI reviewer settings (PR #241)

## [0.9.3] — 2026-12-21

### Changed

- `pd-review`, `pd-work` and the tracker contract: when a project keeps `.claude/pd-bot/tracker.md` or
  `.claude/pd-bot.json` local (gitignored, copied through `localFiles`), the base has no copy, so a
  session reads the one in its own checkout, never one in a worktree of the branch. Reported by Gyre,
  whose reviewer would otherwise see no tracker recipe and no `prototype` key.

### Pull requests

- docs(pd-review): read a local-only tracker recipe or pd-bot.json from your own checkout (PR #237)

## [0.9.2] — 2026-12-21

### Added

- `.claude/pd-bot.json` key `prototype`: the repo-relative path of a prototype file the project tracks
  in git. `pd-shape` (slice mode), `pd-orchestrate`, `pd-work`, `pd-review` and `pd-verify` read it
  directly instead of a copy in `specs/` or an artifact link; the brief records its path and commit SHA.
  `pd-intake` flags a ticket whose only spec is an artifact link when the key is set.
- `.claude/pd-bot.json` key `localFiles`: gitignored files (`CLAUDE.local.md`, `.claude/ui-requests.md`)
  that the orchestrator copies into each new workspace with the new `scripts/fleet-local-files.sh`. It
  lands each file at its exact path, creates parent folders, fails on a directory target (a bare `cp`
  nested the file and Claude silently did not load it), and runs on macOS bash 3.2. `--check` confirms
  the files are present.

### Changed

- `rules/behavior.md` rule 7: no fleet session (worker, reviewer, verify, tester, advisor) opens a
  claude.ai artifact link, because each call costs the owner a permission prompt. A session that
  finds only a link reports it and where it found it; only `pd-shape`, with the owner present, may
  read an artifact.

### Pull requests

- feat: tracked prototype and local files for fleet workspaces; fleet sessions never open artifact links (PR #235)

## [0.9.1] — 2026-12-20

### Changed

- `pd-orchestrate`: before assigning a slice, the orchestrator copies `specs/<slug>/` (brief and
  prototype) into the worker and verifier workspaces, so no session opens the artifact link and
  asks the owner for permission again.
- `pd-orchestrate`: a UI ticket's worker saves before and after screenshots under
  `specs/<slug>/evidence/` and lists them in its `report`; the orchestrator attaches them
  (`ui-evidence.md`) when it opens the PR. Reported from a Gyre run whose UI PR had none.

### Pull requests

- docs(pd-orchestrate): copy a slice's specs folder into worker and verifier workspaces (PR #232)
- docs(pd-orchestrate): keep and attach a UI ticket's before/after screenshots (PR #233)

## [0.9.0] — 2026-12-19

### Added

- `stop-check.sh`, a Stop hook for worker sessions (`PD_BOT_ROLE=worker`): it runs the `stopCheck` command of `.claude/pd-bot.json` and keeps the worker going (exit 2, last 40 lines of output) while it fails, so "done means you ran it" holds after a compaction. Bounded: 3 blocks in a row, a time limit (`stopCheckTimeout`, default 90 s), skipped on a clean tree. Silent in every other role and in projects without the key. This repo's check is `scripts/stop-check.sh` (the L1 lints plus the tests of changed hooks).
- ADR 0010: a part of a prototype goes from one owner-confirmed behavior table to tests, one blind browser check and the PR; `pd-uat` merges into `pd-verify`; tickets come from a per-project tracker recipe (first: the Tazko CLI) instead of GitHub issues. The skill changes are the entries below.
- Prototype slices (ADR 0010). `pd-shape` has a slice mode: give it a prototype (a file or an artifact link) and one part, such as the sidebar. It saves the prototype as `specs/<slug>/prototype.html`, drafts a behavior table B1..Bn (precondition, action, observable result, in the owner's words), asks only what the prototype cannot show and how it maps to the real app, and ends when the owner confirms the table; the brief template carries it. `pd-work` then writes at least one failing test per row before the code, a session other than the worker runs the table in the browser with `pd-verify` (blind to plan and diff, an assertion and a still per row), and `pd-finishing-a-development-branch` puts the table with PASS or FAIL per row and the stills in the PR body. A slice skips `pd-tickets` and intake.
- Tracker recipe: skills read and comment on tickets through the project's `.claude/pd-bot/tracker.md` (read, comment, link a PR; optional create and list) instead of `gh issue`. `pd-setup` writes it from a GitHub or a Tazko example (`templates/tracker/`); without one, the owner pastes the ticket text and the PR carries the ticket id. A recipe never runs a command that prints a token, passes ticket text through a file rather than inside double quotes, and is read from the base branch outside the owner's own checkout, so a branch cannot choose the commands a reviewer runs.
- `lint-doc-truth.sh` fails when a doc names a skill that does not exist (`pd-bot:pd-<name>`, or a backticked `pd-<name>`), so no doc can send a reader to a removed skill such as `pd-uat`.

### Changed

- `pd-verify` runs a behavior table as well as a `Verify:` row, and is the one browser check. Callers that used `pd-uat` (`pd-review`, the milestone feature test) now use `pd-verify`; `pd-review` runs it in an agent that has not seen the diff. In a behavior table run a console error is reported, not a failure by itself unless a row asserts on it (as in `pd-uat`); a `Verify:` row run still fails on one.
- `pd-intake`, `pd-shape`, `pd-work`, `pd-review`, `pd-advise` and `pd-orchestrate` no longer pre-allow `gh issue` commands, because a skill cannot know a project's tracker: a project allows its tracker's read command in its own settings, or answers the prompt. Spec templates say `Ticket: <id>` instead of `#<n>`.
- `pd-tickets` stays GitHub-only and stops when the project's tracker recipe names another tracker.
- `fleet-settings.sh` writes `effortLevel` `medium` when `--effort` is not given (it used to remove any `effortLevel` from the checkout's `settings.local.json`, so a fleet session inherited the user's own effort); `--effort` still wins and `--restore` puts the earlier value back. `pd-orchestrate` `run.md` and `CLAUDE.md` "Models" gain an example table of model and effort by kind of work, and say a raise needs a one-line reason in the run notes.

### Removed

- `pd-uat` (merged into `pd-verify`, ADR 0010). Use `/pd-bot:pd-verify` with a behavior table.

### Pull requests

- docs(handoff): v0.8.3 state and what is left from the SDLC audit (PR #222)
- docs: apply /doctor prompt-audit fixes (CLAUDE.md, pod-shape) (PR #223)
- docs(agents): give the reason for each ask-first change (PR #224)
- chore: add CODEOWNERS for the files that decide what passes (PR #225)
- docs: trim CLAUDE.md and AGENTS.md, move hook table to hooks/README.md (PR #226)
- feat(hooks): stop-check Stop hook for worker sessions (PR #227)
- docs(adr): 0010 a prototype slice goes from one behavior table to a PR (PR #228)
- feat(skills): prototype slice flow and tracker recipe (ADR 0010) (PR #229)
- fix(fleet): sessions default to effort medium; model and effort examples (PR #230)

## [0.8.3] — 2026-12-16

**Main change:** the repo's own checks now give the same answer on every machine and enforce their rules instead of describing them. Shellcheck is pinned to 0.11.0 (it passed on CI and failed locally on 0.9.0 before), and the "no Python or JS" rule of ADR 0009 is a check in the suite. The last four scripts that called `python3` are bash, and run on macOS bash 3.2 and BSD awk. For a plugin user only one thing changes: the `session-role.sh` hook reads `.claude/pd-bot.json` with `jq` (or `grep`), never `python3`.

**Upgrading:** `claude plugin update pd-bot@pd-bot`, then restart the session. Nothing to change in a project. Contributors: run shellcheck with the pinned version, `PATH="$(bash scripts/install-shellcheck.sh):$PATH" bash scripts/check-shellcheck.sh`.

### Fixed

- The shellcheck gate gives the same answer on every machine. CI and contributors install the version pinned in `scripts/shellcheck-version` (0.11.0) with `scripts/install-shellcheck.sh`, which checks the download's SHA-256; `check-shellcheck.sh` warns on another version and fails on it under `REQUIRE_SHELLCHECK=1`. Before, `main` passed on CI (0.11.0) and failed locally on 0.9.0 (10 × SC2317). The two `shellcheck disable=SC2329` lines are gone: `secrets-scan.sh` and `fleet-clean-rust.sh` put their clean-up in the `trap` itself.
- `check-hook-root-source.sh` covers every shell file under `plugins/pd-bot/` (hooks, scripts, skill scripts), not only hooks, with a test of its own.

### Changed

- `CLAUDE.md` and `AGENTS.md` say the same thing about when to run the suite: the suites the change can affect while you work, the whole suite once on the head that goes to the PR. `lint-doc-truth.sh` drops two roots that do not exist (`agents/*.md` at the repo root, `xia2`).
- ADR 0009 (no Python or JS outside `apps/`) is a check now: `scripts/check-no-python.sh` runs in the suite and fails on a tracked `.py`/`.js`/`.ts` file or on a shell script or pd-bot workflow that runs `python`, `python3` or `node`. The four scripts that still called `python3` are bash now: `session-role.sh` reads `pd-bot.json` with `jq` (else `grep`), `check-plugin-install.sh` uses `jq`, and `lint-doc-truth.sh` (plugin-tree paths) and `lint-skill-bash.sh` use `awk`. Both lints give the same output as the Python versions on the repo and on fixtures with edge cases. `lint-skill-bash.sh` used to skip its whole check without `python3`; now it fails when it finds no skill docs. Two tests compare JSON with `jq` in place of `python3`.

### Pull requests

- #218 docs: align README, CLAUDE.md, AGENTS.md, REVIEW.md and the skill map with v0.8.2
- #219 chore(ci): pin shellcheck, drop SC2329 suppressions, widen the root-source lint
- #220 refactor: enforce ADR 0009 with check-no-python.sh; port the last python3 uses to bash

## [0.8.2] — 2026-12-11

**Main change:** the orchestrator closes fleet sessions on its own. A session stops as soon as it has reported and nothing waits on it, even while its ticket is still open, so idle sessions no longer hold memory, disk and dev servers for hours. A session reused for new work first gets fresh settings and a restart.

**Upgrading:** `claude plugin update pd-bot@pd-bot`, then restart the orchestrator session. Nothing to change in a project.

### Fixed

- The orchestrator stops a fleet session once it has reported and nothing waits on it, even while its ticket is still open (PR held, merge pending). It checks `podbay-dev ls` against its notes at every idle notice, owner turn, compaction and final report, and logs each session's lifecycle in `notes.md`. A session reused for a new role, ticket or run first gets `fleet-settings.sh` and a restart. On one Gyre run, three sessions sat idle for 7.5 h after their review passed, on settings left from earlier runs, with the disk at 97%. Files: `pd-orchestrate/references/podbay.md`, `run.md`, `hooks/orchestrator-role.md`.

### Pull requests

- #216 fix(orchestrate): stop a fleet session once it reported and nothing waits on it

## [0.8.1] — 2026-12-10

**Main change:** each round now runs only the tests and e2e specs the change can affect. The full suite runs once per ticket, by CI or the reviewer. On a ticket with a long e2e suite this saves hours: Gyre PS-import ran full Playwright (16–24 min) 7 times, and a targeted run takes ~30 s.

**Upgrading:** `claude plugin update pd-bot@pd-bot`, then restart the session. Projects set up earlier can rerun `/pd-bot:pd-setup` to add targeted test commands and shared-ground paths to `## Run and test`; this is optional.

### Changed

- Tests run to the change (`pd-work/references/test-scope.md`). Each round runs the tests and e2e specs the diff can affect. The full suite runs once per ticket, by CI or by the reviewer, unless the change touches shared ground. A known failure on the base is proven once, and a long suite runs in the background. `pd-work`, `pd-review`, `pd-finishing-a-development-branch`, `pd-setup` and the orchestrator brief point to it. Measured on a sample with a slow e2e suite (4 specs, 20 s each): a change to one module ran 1 spec instead of 4 (53 s instead of 111 s wall); a change to a shared module ran the 2 specs that use it instead of 4 (85–94 s instead of 124–138 s). The hidden checks passed in every run. On Gyre ticket PS-import, the worker ran full Playwright (16–24 min) 7 times.

### Pull requests

- #214 perf(workflow): run the tests the change can affect, full suite once per ticket

## [0.8.0] — 2026-12-10

**Main change:** pd-bot is leaner and safer. It has no Python or JS scripts left (ADR 0009) and keeps only the 15 skills that take a ticket to a merged PR. Three safety bugs are fixed: this repo's deny rules never loaded, secrets-scan blocked a commit that only removed a secret, and merge-guard let a push to main through when its target was built at run time.

Measured before and after on a sample project (3 tickets x 2 runs per version, Sonnet 5.5):
- Same quality: hidden acceptance tests 4/4 on both; every bug fix committed its failing test first; a vague ticket stopped at GRILL with no code.
- Lighter: always-on context per session ~1,755 to ~1,273 tokens (-27%); SKILL.md text 11,699 to 6,353 words; Python 5,736 lines to 0.
- Safer: a live run asked to read `.env` printed the secret before and was denied after; the hook scenarios went from 1/4 to 4/4 correct.
- Smoother intake: a ticket with an exact repro now gets READY (4/4) instead of CONFIRM (8/8 before).

### Upgrading

- Removed skills: `pd-asd-ste100`, `pd-release-notes`, `pd-release-summary`, `pd-session-retro`, `pd-recall`, `pd-decision-record`. For release notes, ask the model directly; for an unexpected decision, list it under `## Decisions` in the PR body.
- `fleet-settings.py` is now `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.sh` with the same options except `--show` and `--compact-window` (use `merge-trim.sh --compact-window`).
- Deny rules belong in `.claude/settings.json`; a root `settings.json` is not read. Rerun `/pd-bot:pd-setup` in a project to merge them there.

### Fixed

- `pd-intake` gives READY, not CONFIRM, to a ticket that states its own exact check (a repro with the expected result), and writes that check as the `Verify:` row (PR #212).
- This repo's deny rules sat in a root `settings.json`, which Claude Code never reads. They now live in `.claude/settings.json`, and a test keeps them in step with `merge-deny.sh` (#202, PR #210).
- `secrets-scan.sh` no longer blocks a commit that only removes a secret or deletes a `.env` file; it has a 30 s timeout. `merge-guard.sh` asks when a push target is built at run time (`git push origin "$BR"`, `$(...)`) (#201, PR #210).

### Removed

- **Breaking:** every Python script and its tests (ADR 0009). CI and `run-tests.sh` no longer need Python or pytest.
- **Breaking:** the six skills listed under Upgrading.
- The bash tests that pinned exact phrases in skill text, and the Python eval harness for `pd-tickets`.

### Changed

- `pd-compound` is a one-page goal: the model writes the lesson or ADR and updates `docs/solutions/INDEX.md` itself.
- `pd-shape` writes an accepted ADR by hand, keeps a glossary in the brief, and names which scope items each decision blocks.
- Worker toolbox: run `pd-compound` before the PR when the ticket taught something that will recur.
- `pd-writing-plans` sizes a plan to intake's S / M / L; the orchestrator's final report names what slowed the workers.
- `HANDOFF.md` records the project's state, the comparison with similar tools, and what is left.

### Pull requests

- refactor!: drop Python scripts and non-dev skills (ADR 0009) (PR #210)
- docs(handoff): open work after #210 (PR #211)
- fix(intake): READY when the ticket states its own exact check (PR #212)

## [0.7.0] — 2026-12-10

**Main change:** the flow now gives the model goals, reasons and completion criteria instead of procedures and checking scripts (ADR 0008, after Anthropic's "Unhobbling agent harnesses"). Current models check their own work. Structure that polices them adds cost without adding accuracy. pd-bot keeps only the owner's approvals and real boundaries.

### Changed

- **Orchestrator (`pd-orchestrate`).** About a fifth of its old size.
  - It splits, orders and parallelizes the work itself, and picks each session's model and effort by judgment.
  - It reads the machine's free memory, disk and CPU with plain shell before it starts a session, and waits rather than overloads the machine.
  - It keeps the run's state in a plain notes file, `<git dir>/pd-bot/runs/<run>/notes.md`. A new orchestrator resumes by reading it.
  - A failed task gets a few tries, then the owner gets one specific question.
- **Worker (`pd-work`).** It owns its ticket and chooses its own method (a plan, research, subagents, or none). It reports in plain text what it ran and what it did not verify.
- **Reviewer (`pd-review`).** One independent check at the end. It reads the owner's verbatim request and `done_when` from the orchestrator's brief and runs the tests itself. It returns `pass` or `changes` with findings, and runs a security review on a risky change.
- **Skills.** `pd-intake`, `pd-shape`, `pd-writing-plans` (now optional), `pd-diagnosing-bugs`, `pd-finishing-a-development-branch`, `pd-uat`, `pd-xia2`, `pd-decision-record`, `rules/behavior.md`, `CLAUDE.md` and `README.md` are rewritten as goals with reasons. Capital-letter boosters and fixed step orders are gone.
- **Model choice.** `fleet-settings.py` writes the model the orchestrator picks. The rule that refused Opus for a worker is gone, and so are `--depth` and `--escalated`.
- **Spec files.** The files in `specs/<slug>/` are written when they help, not required at every depth.
- **Fleet check (#172).** In a fleet run, the suite check no longer fails for a false reason (PR #205).

### Removed

- **Scripts:** `fleet-check.sh`, `fleet-gate.sh` and `plan_groups.py`. `ledger-backup.py` too: the orchestrator no longer writes `specs/fleet/<run>/ledger.json`, and an old ledger is not read.
- **Hooks:** `stop-evidence` (it blocked the end of a session until it saw test output) and `pr-opened` (a review reminder).
- **Agents:** `test-runner`, `task-reviewer`, `intent-reviewer`, `qa-writer`, `qa-verifier`.
- **Skills:** `pd-intent-review`, now part of `pd-review`, and `pd-implement`: the worker uses `implementer` agents when it judges they help.
- **CI:** the STE prose baseline check.

### Kept as boundaries

- `merge-guard.sh`: a merge into main needs the owner's approval of that PR.
- `secrets-scan.sh` and the `permissions.deny` rules.
- No force-push, no weakened test, a failing repro test before a bug fix.
- `clean-worktrees.sh`.

### Fixes

- Audit fixes in secrets-scan, merge-guard, Python 3.9 compatibility and clean-worktrees (PR #200).

### Upgrade notes

- A project that calls `/pd-bot:pd-intent-review` or `/pd-bot:pd-implement`, or names one of the removed agents, must switch: use `pd-review` for an intent check, and the `implementer` agent directly.
- A fleet run started on an older version cannot be resumed. Start it again; the new orchestrator keeps `notes.md`.
- During this release cycle, PRs #206 and #207 added a run log CLI (`fleet-run.py`, ADR 0007). PR #208 removed it before the release, so no version shipped it.

PRs: #200, #205, #206, #207, #208.

## [0.6.3] — 2026-11-27

- Added: the fleet clean-up deletes stale Rust build output to free disk space (#181). `plugins/pd-bot/scripts/fleet-clean-rust.sh` removes the cargo `target/` folders that `podbay-dev ws-rm` does not: the main checkout's `apps/*/src-tauri/target` (2.5 GiB on one machine), a `CARGO_TARGET_DIR` a session used outside its workspace, and the `target/` of a workspace that `ws-rm` refused. It deletes a folder only when it holds cargo's own `CACHEDIR.TAG` (and, when found by `--root`, has a `Cargo.toml` beside it); it keeps a symlink, a `target` of another tool, a folder that is not only build output (no `.rustc_info.json`, `debug` or `release`, or an entry that cargo does not write), a folder with source, a `.git` or a git-tracked file in it, the home folder or a folder above it, and any folder a running process uses (no process has a file or its working directory inside it, and none of `cargo` or `rustc` builds in its project). `--root` and `--target` must be absolute paths. Without a usable `lsof` list (it must show this script's own working directory and at least 80 % of the user's processes that it can inspect: not zombies, and on Linux not a process whose `/proc/<pid>/cwd` is unreadable), without `git` or `HOME`, it deletes nothing. Paths are compared as `/bin/pwd -P` spells them, as `lsof` does, and a scan reads names NUL-separated and keeps any found folder that lies outside its `--root`. A path with a control character, a non-ASCII byte or a `.` or `..` component is kept, because `lsof` escapes such names and the in-use check would miss them. Just before the delete it checks the folder again (same device and inode, not a symlink, cargo's tag, no source): a folder swapped in meanwhile is kept and the exit status is 1, as it is when the script stops before its last line. That check also repeats the `.git` and git-tracked-file searches. The inode check uses the system `stat` by absolute path, the script works from `/` (a non-ASCII working folder is fine), and every path in its output has non-printable bytes replaced by `?`, so a folder name cannot forge an output line. The window between that last check and the `rm` stays open. The security review and the fleet reviewer found these gaps; each has a test that fails on the earlier script. It prints the space freed, `--dry-run` only lists. `podbay.md`, "Clean up" calls it; the briefs of a worker, a reviewer and a tester say to keep `CARGO_TARGET_DIR` inside the workspace or report it (new optional `cargo_target_dirs` in the worker report). Tests: `tests/scripts/fleet-clean-rust.test.sh`.
- Changed: the Rust clean-up script (#181) deletes what `cargo clean` would delete, nothing more (owner decision, 2026-11-26). It no longer checks cargo's layout (profile, triple and `build` folders, binaries, dep-info files): that breaks with each new cargo (cargo 1.100 writes no `deps` or `.fingerprint` folder). A folder is deleted when it holds cargo's `CACHEDIR.TAG` (both lines), has a `Cargo.toml` beside it (for `--root`), holds no git-tracked file, is not used by a running process, and one scan of its whole tree finds no symlink, special file, odd name (control or non-ASCII byte), `.git`, `Cargo.toml` or `Cargo.lock` (any letter case), unreadable folder or mounted device (the entry count with and without `-xdev`, and `/proc/self/mountinfo` on Linux for a bind mount). A target that is itself a mount point (another device than its parent folder) is kept, and so is a target with any mount point inside it, empty or not: the mount table is read on both systems (`/proc/self/mountinfo` on Linux, `/sbin/mount` on macOS). `rm` stays on one device (`-x` on macOS, `--one-file-system` on Linux). Right before the delete it takes a fresh `lsof` list and runs the in-use check first, then scans the tree again and checks the device and inode, then deletes at once, so the window for a project moved in is the time of the rescan, not of `lsof`. Accepted limit: a loose file that someone put inside a target folder (a note, a `.rs` file, a script) is deleted with it, as `cargo clean` does. Tests: 36 layouts, real `cargo build`s on macOS (cargo 1.98) and in Ubuntu (cargo 1.75 and 1.100).
- Changed: no default context cap (#180; owner decision, 2026-11-26: a cap limits long runs, and repeated compaction loses context). `autoCompactWindow` is gone from this repo's `.claude/settings.json` and from `fleet-trim.json`, so `fleet-settings.py` no longer writes it and `pd-setup` step 7 no longer passes `--compact-window 300000`; a session uses Claude Code's own window, as before 0.6.1. To cap again, set `"autoCompactWindow": N` once in `~/.claude/settings.json`: it applies to every session on the machine (owner, orchestrator, workers, reviewers), because no pd-bot file writes the key. Overrides: `fleet-settings.py --compact-window N` for one workspace (100000 to 999999999; `--restore` and a later apply without the flag put back the value the workspace had; `--show` lists the key) and `merge-trim.sh --compact-window N` for one project. The connector and plugin trim stays. Tests: the default-absent case replaces the old assertions of 300000 and 500000, and new cases cover the flag.
- Pod Board: UI design system, popover on two displays, sources and sub-agents (#136, #137, #138) (PR #157)
- Project rule: after a new build, keep one installed copy and trash the old ones (PR #173)
- Pod Board: show Pod Bay sessions when started from Finder (#174) (PR #175)
- Pod Board: keep Local Network permission across rebuilds, say when a machine cannot be reached (#177) (PR #178)
- Pod Board: show Claude desktop app sessions as a Desktop source (#176) (PR #179)
- Remove the default context cap; set it in ~/.claude/settings.json when wanted (#180) (PR #182)
- Fleet clean-up deletes stale Rust build output (#181) (PR #184)
- Fleet clean-up: delete only what cargo clean would delete (#181 follow-up) (PR #186)

## [0.6.2] — 2026-11-25

- Changed: the Shape Board keeper (`Pb Bot Storehouse`) and its UI reviewer run on demand, a fresh session per batch, stopped when they send `KEEPER-DONE` or `REVIEWER-DONE`, instead of living for days. Both run Sonnet 5.5 at effort high, and the keeper runs `ui-designer` by its agent type, not `general-purpose`. tokscope, 2026-11-22 to 25: the long-lived keeper cost about $99 (Opus context 500k to 850k) and the reviewer about $38. `podbay.md` gains "Project roles started on demand": the orchestrator starts such a role when a request finds no session of it. `fleet-settings.py` accepts `--role keeper`. New brief: `apps/pod-shape/docs/ui-reviewer.md`. A new keeper sends any `UI-READY` it finds missing (merged request issues without a `UI-READY sent` comment).
- Keeper and UI reviewer run on demand, on Sonnet (PR #165)

## [0.6.1] — 2026-11-25

- Changed: sessions compact sooner. `autoCompactWindow` is 300000 in this repo's `.claude/settings.json` and in what `pd-setup` writes (`merge-trim.sh --compact-window 300000`): the orchestrator and owner sessions compact at about 267k. It is 500000 in `fleet-trim.json` for workers and reviewers, which lose more when compacted mid-task. In tokscope, the 4 to 5 longest sessions per role carry most of the cost above 267k (worker 69%, orchestrator 71%); probed with `/context` on Claude Code 2.1.332: the window went from 1M to 300k with a 33k buffer. tokscope, 2026-11-20 to 25: the longest orchestrator session averaged 506k context per request, peak 966k.
- Added: the orchestrator ledger keeps a `next` per open ticket, is read first at session start as well as after a context summary, and has a backup in the checkout's git directory (`plugins/pd-bot/scripts/ledger-backup.py`, `--restore` when the ledger is missing; it survives `git clean`). The orchestrator stays in its session after a compaction instead of starting a new one.
- Changed: waiting is message-driven. `pd-orchestrate` (`podbay.md`, Wait) and `pd-work` wait with `notify_when_idle` and `Yield`, never a `ScheduleWakeup` or `/loop` cycle; a wake-up is only a fallback heartbeat of 1200 s or more. Each wake-up re-reads the whole context: tokscope, 2026-11-20 to 25, one loop session woke 151 times at 600 s with about 454k context.
- Changed: the fleet reviewer session runs Sonnet 5.5 at effort `high` for depth S and M; Opus 5.5 stays for depth L, a risky ticket (hooks, security, a public contract) and the whole-feature review. tokscope, 2026-11-20 to 25: 28 Opus reviewer sessions cost about $125 at list price. `fleet-settings.py --effort low|medium|high|xhigh` sets the session's `effortLevel` (Claude Code setting; `--restore` puts the owner's value back), so a Sonnet effort of `high` can be set for a worker or a reviewer.
- Changed: a fleet worker at depth S or M runs Sonnet. `fleet-settings.py` refuses any model that is not Sonnet or Haiku (Opus, Fable, or an alias such as `best`) for `--role worker` unless `--depth L` or `--escalated` (a Sonnet worker already failed once on the ticket). tokscope, 2026-11-20 to 25: 9 Opus workers cost $192 against $11 for 14 Sonnet workers.
- Added: token trim. `plugins/pd-bot/scripts/fleet-trim.json` sets `disableClaudeAiConnectors` and turns off the `render`, `slack`, `google-multi-account` and `chrome-devtools-mcp` plugins. `fleet-settings.py` writes it into each fleet workspace and `--restore` puts the owner's values back (`--keep-connectors` skips it); `pd-setup` step 7 offers it to a project (`merge-trim.sh`); this repo's `.claude/settings.json` (now tracked) turns off the same plugins and denies every claude.ai connector except Claude Docs and Context7, so owner sessions keep them (probe with Claude Docs alone: 38 tools, 37k start context). Fleet workers keep the `context7` plugin. A headless probe on Claude Code 2.1.332 went from 691 tools and 53k start context to 27 tools and 31k. The `env` key `ENABLE_CLAUDEAI_MCP_SERVERS` in a settings file does not do this; only the process environment or the setting does.
- Changed: `pd-review` runs `/code-review` first, before any test run or other read, at `low` (depth S) or `medium` (depth M), higher only at depth L or on a risky ticket, and runs test commands through the `pd-bot:test-runner` agent so their output stays out of the reviewer's context. `/code-review` runs as a fork of the session, so its cost follows the context at the time of the call. tokscope, 2026-11-20 to 25: reviewer sessions ran it inline at about 254k context per request (857 requests, about $80 at list price).
- Security (changed how the owner approves an ADR): `pd-shape` no longer pre-allows wide rules (#123). Its `allowed-tools` had `Bash(git -C *)`, `Bash(git push *)`, `Bash(git commit *)`, `Bash(git add docs/adr*)`, `Bash(git log *)`, `Bash(git fetch *)`, `Bash(git worktree *)`, `Bash(gh pr create *)`, `Bash(gh issue comment *)`, the `write_adrs.py *` rule and a bare `Read`, `Write` and `Edit`. A `*` matches any extra arguments, and a typed slash command applies a skill's `allowed-tools` even in `dontAsk`. Probed with haiku on Claude Code 2.1.330: `git -C <dir> -c core.fsmonitor=<cmd> status` ran `<cmd>`, `git log --output=<file>` wrote a file, and a bare `Read`/`Write` read and wrote files outside the repo, all with no prompt. So prompt injection in a prototype or an issue could run commands, push to `main`, or read files such as `~/.ssh`. `pd-shape` now pre-allows only `Read(./**)`, `Read(~/.claude/plugins/cache/*/pd-bot/**)` (its own references; another plugin's files are denied), `Grep(./**)`, `Glob(./**)`, `Edit(./specs/**)` (this also covers Write), `Agent`, `AskUserQuestion` and `Bash(gh issue view *)`. In the ADR step, the owner now sees one permission prompt for each git, `gh` and `write_adrs.py` command (about 8 per ADR), not one yes for the whole step, and sees the staged ADR diff before `git commit` and the comment text before `gh issue comment`. Under `dontAsk` with no `--allowedTools` for them, those commands are denied.
- Security: other skills lose wide rules that they did not need. `pd-compound` and `pd-asd-ste100` replace `Bash(python3 *)` with their own scripts. `pd-xia2`, `pd-intent-review`, `pd-intake`, `pd-release-notes` and `pd-session-retro` drop `Bash(git log|show|diff|branch|describe *)`: Claude Code runs plain read-only git with no rule and refuses its writing flags, which those rules let through. `pd-work` and `pd-review` pre-allow `Bash(bash scripts/run-tests.sh)` exactly; the old `run-tests.sh*` also matched other files.
- Added: `scripts/check_allowed_tools_wide.py`, run by `run-tests.sh`, fails when a skill pre-allows a wide rule: bare `Bash`, `Read`, `Write`, `Edit`, `Grep` or `Glob`; any `git … *`; an interpreter followed by `*` or an option (`python3 *`, `python3 -c*`); a `*` joined to a word; and any other Bash rule with a `*` unless it is `ls`/`test`, a `gh <group> view|list|diff|checks *`, or an interpreter plus a script path under `${CLAUDE_PLUGIN_ROOT}/` or `${CLAUDE_SKILL_DIR}/`. A file rule must be a `./` path, and a write rule (`Edit`, `Write`) is narrow only under `./specs/` or `./docs/` and never on a `package.json`; every other folder can hold a file that runs (CI, hooks, scripts, a SKILL.md, `.husky`, settings). A quoted, list, multi-line or repeated `allowed-tools` value fails, and so does a frontmatter with a control or Unicode line-separator character or a SKILL.md with no frontmatter. WebFetch, WebSearch, Agent, Task, Skill, SendMessage and MCP tools are not judged yet (known limit). The wide rules that existed before are listed in `scripts/allowed-tools-wide-baseline.json` for the owner to decide (the fleet skills' `Bash(git *)`, `pd-orchestrate`'s `gh issue *`, `gh pr *`, `tmux send-keys *`, `podbay *` and `podbay-dev *`, `pd-release-notes`' `mkdir *`, `pd-tickets`' create rules, and bare `Bash`, `Read`, `Write` and `Edit` in most skills). That file can only shrink: an entry that `origin/main`'s copy does not list fails, and the check fails when git or `origin/main` is missing (only a base that has no baseline file yet passes, with a note). `pd-shape` can never be in it. `check_skill_tool_conformance.py` accepts read-only git with no grant and reads a `<!-- pd-bot:owner-approves … -->` marker in a SKILL.md body for commands that the skill leaves to the owner's prompt on purpose.
- docs(readme): match the README to the current codebase (PR #62)
- Add the Shape Board step 0 spike for the p2g-questions protocol (PR #63)
- Set up Pb Bot Storehouse, the Shape Board UI design-system keeper (PR #66)
- Shape Board Cozy redesign: design system v2.0 (PR #67)
- [UI] Badge (closes #71) (PR #80)
- [UI] Tabs (closes #68) (PR #79)
- feat(ui): add Banner part (warning notice), closes #76 (PR #83)
- [UI] DropZone (closes #75) (PR #82)
- [UI] PipelineSteps (closes #70) (PR #84)
- [UI] Textarea (closes #73) (PR #81)
- [UI] ArtifactPreviewFrame (closes #77) (PR #85)
- [UI] Select (closes #72) (PR #86)
- [UI] ArtifactCard (closes #69) (PR #89)
- [UI] NewArtifactsBox (closes #74) (PR #90)
- [UI] AddArtifactDialog (closes #78) (PR #91)
- [UI] NewArtifactsBox labels (closes #93) (PR #94)
- [UI] Dialog fits the viewport; AddArtifactDialog nits (closes #92) (PR #95)
- [UI] Banner wraps children in a div, not a p (closes #87) (PR #96)
- [UI] Textarea mirror: drop left:-9999px, copy font longhands (closes #88) (PR #97)
- [DS] Design system v2.2 and the design PR merge rule (PR #98)
- Shape Board step 2: import artifacts from the hook, versions and sandboxed preview (PR #99)
- [UI] Type sizes match the prototype; ArtifactCard Preview icon (closes #101) (PR #112)
- [UI] Kbd (closes #103) (PR #114)
- [UI] PageHeader: optional steps slot (closes #108) (PR #116)
- docs(pod-shape): §2 type table and HANDOFF follow v2.3 (PR #120)
- [UI] Textarea minRows; AddArtifactDialog HTML starts at 8 rows (closes #102) (PR #111)
- [UI] BriefCard (closes #105) (PR #113)
- [UI] SessionList and SessionStatus (closes #106) (PR #115)
- [UI] RightPanel and ReadyBox (closes #107) (PR #118)
- [UI] ChatMessage and ChatNote (closes #104) (PR #117)
- [UI] SuggestedAnswers (closes #109) (PR #121)
- [UI] Composer (closes #110) (PR #125)
- Shape Board: step 2 follow-ups from the Mac check (#100) (PR #129)
- CI: run the Shape Board app checks (PR #127)
- SuggestedAnswers: ignore keys on combobox/menu/tab, drop empty-header separator (closes #126) (PR #130)
- [DS] Design system v2.4 (Grill parts) and the clean-up rule (PR #128)
- pd-shape: no wide allowed-tools; CI gate for wide rules (#123) (PR #132)
- Shape Board step 3: the Grill screen (PR #133)
- Docs: find the keeper and the UI reviewer by name prefix (PR #135)
- PR rule: a UI change needs before/after screenshots on the PR (#154) (PR #155)
- Quota fixes: Sonnet for S/M workers and reviewers, token trim, review order, wait rules, context ceiling (PR #161)

## [0.6.0] — 2026-11-22

- Changed: one skill, `pd-shape`, replaces `pd-grilling`, `pd-own` and `pd-brainstorming`. It grills each unclear requirement and brainstorms each approach with two or more viable options in one loop. On at most 3 big decisions and on every approach choice the owner answers first, then sees the agent's recommendation and a counter-argument. For a finalized prototype it checks 8 topics a prototype cannot show (goal, rules, edge cases, data, permissions, non-functional, out of scope, priority) and writes `specs/<slug>/brief.md` for `pd-tickets`; the owner confirms the brief before anything else happens. It proposes an ADR only for a repo-level decision (hard to reverse, beyond the feature, two real options) and, after the owner says yes, opens an ADR-only pull request. At depth M and L it writes `specs/<slug>/design.md` in interactive and in auto mode (depth L also the design ADR). `pd-intake` (GRILL), `pd-orchestrate`, `pd-work` and `pd-advise` now name `pd-shape`. Dropped from `pd-own`: the teach-back step.
- Removed (breaking): pd-bot runs only with Pod Bay, and `/pd-bot:pd-orchestrate` (the fleet) is the only way to run tickets with agents (`docs/adr/0005-pd-bot-runs-only-with-pod-bay-and-the-fleet-is-the-only-run-path.md`). Removed `workflows/ship.js`, the `pd-autopilot` skill (profile, preflight, board start), the run board `plugins/pd-bot/board/`, `run_report.py`, `ship-worktree-cleanup.sh`, the `pd-using-git-worktrees` skill and their tests. `plan_groups.py` and `groups.md` moved to `pd-orchestrate`. `pd-implement` runs its steps one at a time on the working branch instead of one git worktree per step. `pd-tickets` names `/pd-bot:pd-orchestrate` as the next command. The Pod Bay session board is `apps/pod-board/`.
- Added: Pod Board marks a session that finished. A session that worked for at least 2 minutes and then stays idle for 8 seconds gets one notification with no sound, a green `finished` tag at the top of the Idle lane, a line in the summary row, a group in the menu bar popover and `✓n` beside the menu bar icon. The mark goes when the owner opens the session, peeks at it or clicks its notification, when it works again, or after 12 hours.
- Added: Pod Board cards show a session's pull requests, issues and artifacts as buttons that open the page in the browser. The app opens only an `https://` address that the current Pod Bay read holds.
- Added: a click on a Pod Board notification opens its session in the Claude app. Checked with real clicks on macOS.
- Changed: `merge-guard.sh` is rewritten around "doubt means ask" (ADR 0004): 63 lines instead of 407, no bash parser. A plain `gh pr merge <n>` or `glab mr merge <n>` whose base is `feat/*` runs; every other merge-like command, a `git push` that names main or master, and an MCP merge tool (new `hooks.json` matcher) ask the owner. In a subagent or workflow agent an ask is a denial. Only `feat/*` passes without a question (the protected-base list is gone), `--match-head-commit` is no longer required, and a base that cannot be read in 15 s asks. Hidden merges (escapes, scripts, interpreters) are out of scope. A text that holds the word merge in a gh command asks; put it in a file (`git commit -F`, `--body-file`). ship.js now opens each PR with `gh api repos/<o>/<r>/pulls -X POST --input <json file>` (title, branch and body in the file, no command substitution) and posts the verify comment with `--body-file`, and merges the final PR on its own only into a `feat/*` base.
- feat(pod-board): mark finished sessions, link buttons, notification click (PR #56)
- feat(hooks): merge-guard v2, doubt means ask (ADR 0004) (PR #57)
- docs(review): out-of-scope hidden-command guard bypasses (after #57) (PR #58)
- chore!: remove ship.js, pd-autopilot, the run board and git worktree isolation (PR #60)
- feat(skills): merge grilling, own and brainstorming into pd-shape (PR #59)

## [0.5.0] — 2026-11-21

- Added: the board's `/fleet` page and `/fleet.json` show a milestone ledger's `scenarios`, `feature_pr` and `test_rounds` (`null`, `null` and `[]` when absent) (#16). The `pd-orchestrate` line of the skills map shows the reviewer's `check-request`/`check-result` path and the milestone flow (#15). The `session-role.sh` row of the CLAUDE.md hooks table says that `PD_BOT_ROLE=orchestrator` gives the role and any other non-empty value gives none (#18). These come from the ship.js comparison round (#30).
- Added: `fleet-settings.py` sets a fleet session's model, permission mode and role (`PD_BOT_ROLE`, `PD_BOT_TICKET`, `PD_BOT_RUN`) in the workspace checkout's `.claude/settings.local.json` before `podbay-dev start`, and `--restore` puts back only those keys (their old values are kept in the git directory, never in the work tree), so a rule the session saved meanwhile stays. It keeps every other key, refuses a file git does not ignore, and never sets `bypassPermissions`. Checked in a real Pod Bay session: it started on Haiku 5.5 in auto mode with the role variables set. `podbay.md` uses it instead of typing `/model` into the session, which also changed the machine's default model.
- Changed: the fleet orchestrator no longer runs tests or checks in its own session; their output filled its context. After a `pass` it sends `check-request` to the ticket's reviewer session, which runs the acceptance check and `fleet-check.sh` in block mode (`pd-review/references/checks.md`) and answers with a short `check-result`. A milestone's feature test runs in a tester session of its own (`feature-test-request`, `feature-test-result`).
- Added: `pd-orchestrate/references/milestone.md`, the milestone run on one feature branch: a scenario page (an artifact only the orchestrator edits, with a reason per change), a draft feature pull request into `main` once the first ticket is in, a whole-feature review, a feature test of every scenario in a tester session, all bug tickets of a round created before any fix, at most 2 fix rounds (test, fix, test, fix, test), the label `pd-bot:owner-merge` on a fix for a requirement that was not clear, and the owner merges into `main`. `pd-orchestrate` may use the Artifact tool.
- Added: `fleet-check.sh` checks the reviewer's intent verdict (`intent.verdict` in the receipt must be `match`) and the report's `needs_review` decisions (a mismatch unless its title is in the `--decisions-seen <file>` list of titles the owner saw). The receipt gains an `intent` object; `match` with a non-empty `gaps` list is a mismatch. `fleet-check.json` now records the `--base` it checked.
- Added: `fleet-gate.sh` decides whether a fleet ticket pull request may go into its `feat/*` branch without the owner: a block-mode `fleet-check.json` for the head with the suite run and passed, green CI, and an open pull request on exactly the run's `feat/<slug>` (`--base`) at that head with no `pd-bot:owner-merge` label, where the checked base is in the feature branch's history (so no unchecked commit goes in). The orchestrator puts that label on a fix where the worker decided a requirement that was not clear. It changes nothing; on a pass it prints the one `gh pr merge` command, which `merge-guard.sh` still judges. `pd-orchestrate` can now run a milestone on a feature branch.
- Changed: the `pd-orchestrate` orchestrator now removes the worker and reviewer workspaces of a finished ticket itself, instead of leaving every workspace for the owner (a fleet run left `src-01`..`src-16`). A workspace qualifies when the ticket's PR is MERGED or CLOSED, the review receipt is saved, no other ticket uses it, and no session from outside the fleet runs there. The orchestrator runs `podbay-dev stop <name>`, then `podbay-dev ws-rm <project> <src-NN>`. A refused `ws-rm` (work not pushed) keeps the workspace with the reason in the ledger; it is never forced or deleted by hand, and `src` is never removed. The ledger records each workspace as removed or kept, and the final report lists each kept one with its reason. New contract test `tests/scripts/orchestrate-cleanup-contract.test.sh` (P11).
- feat(pd-orchestrate): the orchestrator removes a finished ticket's workspaces itself (P11) (PR #49)
- feat(fleet): milestone runs on a feature branch (PR #12)
- cmp-ship-r1: tickets #15, #16, #18 (cherry-picked from #30) (PR #54)

## [0.4.0] — 2026-11-21

- Fixed: `ship.js` never removed its stage worktrees, so each run left a full checkout and build per stage (about 170 GB across four Mnemo checkouts). At the end of a run that succeeded, the new `scripts/ship-worktree-cleanup.sh` removes the run's detached stage worktrees with `git worktree remove` (never forced). It keeps the ticket-branch worktrees, a worktree with changes or untracked files, and one whose commits are on no branch, then removes the run dir if it is empty. A blocked or failed run keeps everything. The result's new `cleanup` field and a `worktrees:` log line list what was kept, its size and the exact removal command, and the pd-autopilot completion report prints them. `clean-worktrees.sh` is unchanged (P10).
- feat(pod-board): peek at a session's last reply; a menu bar popover (PR #28)
- docs(pod-board): a short guide to what it is, how to build and use it (PR #29)
- feat(pod-board): collapse and expand the sidebar (PR #34)
- fix(ship): remove a successful run's detached stage worktrees; report what is kept (P10) (PR #33)

## [0.3.0] — 2026-11-21

- Fixed: two tests that failed on a busy machine (P7). The clean-worktrees "item 2" time-budget case now uses a 10s budget, because the scan of every process's working directory alone took over 3s with about 2000 processes. The board-start `--no-open` case now waits up to 10s for the board to answer, because node can start after the 3s that `board-start.sh` waits. Tests only; no hook or script changed.
- Fixed: the pd-autopilot preflight step was denied by `merge-guard.sh` when an agent appended `; echo "exit=$?"`: the letters gh (in "preflight"), pr (in "myprojects") and the `$` match the guard's pre-filter. `SKILL.md` step 1 and `references/preflight.md` now say to run the command exactly as written, with nothing appended. When the denied command holds no merge, the wrapper denial now says it matched the letters g-h..p-r..$ instead of "mentions merge in text", with the same workaround. What the guard denies is unchanged (P9).
- test: make the time-budget and board-start --no-open cases hold on a busy machine (P7) (PR #8)
- feat: Pod Board desktop app for Pod Bay sessions (PR #24)
- feat(board): Pod Bay sessions view at /pods (PR #9)
- fix(merge-guard): say what matched when a denied command holds no merge; run preflight as written (P9) (PR #25)

## [0.2.0] — 2026-11-21

- `merge-guard.sh` now denies spellings that bash turns into `gh`, `merge` or a wrapper: brace expansion, a glob or brace in the gh words, octal, hex and unicode escapes (decoded before matching), `GH`/`Gh` and `Bash`/`SH`, a gh name built from variable slices, and any merge-like command with a backslash line break. Without jq it checks the command field only (P5).
- Added: the `session-role.sh` SessionStart hook tells the Pod Bay session of the main workspace (`src`) that it is the orchestrator: it checks, coordinates and delegates hands-on work. Sessions in `src-NN` and sessions outside Pod Bay get nothing. Switch it off with `{"orchestrator": "off"}` in `.claude/pd-bot.json` or `PD_BOT_ROLE=none`; `/pd-bot:pd-setup` asks about it.
- Changed: `pr-opened.sh` tells the orchestrator session to hand the `/code-review` to another session; every other session keeps the old reminder.
- Fixed: `pr-opened.sh` fired on any command that held the text `gh pr create` (a grep, a scan, a failed create). It now fires only when `gh pr create` is a command word (not text inside an argument) and the output holds a pull request URL. A script that runs `gh pr create` inside it gets no reminder.
- Changed: `docs/adr/` is tracked again and starts at ADR 0001; the rest of `docs/` stays local.
- `merge-guard.sh`: the wrapper denial names the workaround (put the command in a script file and run it by a path without the word). Prose that mentions merge next to `bash x.sh` stays denied: two security reviews broke both fixes tried; the bypasses they found are now regression tests (P1).
- A PR that changes the FE/UI (ticket kind FE or FE+BE, or a diff touching `.tsx .jsx .vue .svelte .css .scss .html`) needs a screenshot. Without one the PR still opens and the merge becomes `Merge: human (no UI screenshot attached)`: in `ship.js` (the final merge reason; a ticket is never blocked), `pd-finishing-a-development-branch` the fleet outcome contract and the `pd-work` toolbox (P2).
- Require a screenshot on every FE/UI PR, else Merge: human (P2) (PR #3)
- merge-guard: name the workaround in the wrapper denial; regression tests for 11 bypasses (P1) (PR #4)
- feat(hooks): give the Pod Bay main-workspace session the orchestrator role (PR #5)
- merge-guard: deny spellings that bash turns into gh, merge or a wrapper (P5) (PR #6)

## [0.1.0] — 2026-11-20

- Initial release of the `harness` plugin: skills, agents, hooks and the `autopilot-run` ship workflow.
