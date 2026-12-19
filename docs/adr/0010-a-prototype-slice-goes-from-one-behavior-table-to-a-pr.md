---
ticket: none
stage: grilling
status: accepted
confidence: medium
decided_by: owner
date: 2026-12-19
---

# 0010. A prototype slice goes from one behavior table to a PR

## Context

The owner now works prototype-first: a product takes shape as a claude.ai artifact (flow, UI and
UX, user paths) before any code. Then the owner builds it one part at a time, such as the sidebar.

The kit's path for that today is long:

1. `pd-shape` reads the whole prototype and writes a brief.
2. `pd-tickets` turns the brief into GitHub issues.
3. `pd-intake` checks each issue again and drafts a `Verify:` row.
4. `pd-work` builds, `pd-review` reviews.
5. `pd-verify` checks the `Verify:` row and `pd-uat` writes its own blind scenarios from the issue.
6. `pd-finishing-a-development-branch` opens the PR.

For one part of a prototype, most of this repeats itself. The same behavior is written three
times, by three sessions: as acceptance criteria in the issue, as the `Verify:` row, and as the
UAT scenarios. Each copy can drift from the others. The owner answers questions at several points
instead of once.

What the owner wants to keep: an agent that understands the goal from the prototype, a grill on
the decisions that matter, tests written first, an independent and blind check in a real
browser, and a PR with evidence.

## Decision

- **A new entry: the slice.** The owner names a prototype and one part of it (for example
  "sidebar"). The agent reads the prototype, finds that part's states, behaviors and navigation
  targets, and drafts a behavior table. It asks the owner only about what the prototype cannot
  show (`pd-shape/references/prototype-topics.md`) and about how the prototype maps to the real
  app's components and data.
- **One behavior table is the contract.** Each row has an id (B1..Bn), a precondition, an action
  and an observable result, in the owner's words. The owner confirms the table before any code.
  That confirmation is the first of the owner's two checkpoints.
- **The table drives three things:**
  1. the worker writes at least one failing test per row before the code;
  2. the check in the browser runs each row as an assertion and saves a still;
  3. the PR body shows the table with PASS or FAIL per row and the stills.
- **One browser check, not two.** `pd-verify` and `pd-uat` become one skill that runs the table.
  It stays blind: a session other than the worker runs it, and it reads the table but not the
  plan or the diff. Blindness came from the scenarios being written by someone who had not seen
  the code; here the owner confirmed the table before the code existed.
- **Pass or fail comes from assertions.** A still is evidence for a person. A still of the
  prototype in the same state may sit next to it, as a reference, not as a pass criterion.
- **Playwright MCP runs the check.** Chrome DevTools MCP stays a debugging tool (console,
  network, performance, accessibility), not a second runner.
- **The prototype is saved in the project** as `specs/<slug>/prototype.html` (local scratch), so
  no session has to ask the owner for the shared artifact again.
- **Names.** The slice is a mode of `pd-shape`. The merged browser check keeps the name
  `pd-verify`; `pd-uat` is removed.
- **No GitHub issue.** The owner's tickets live in the company's tracker, not in GitHub. The
  confirmed table in `specs/<slug>/brief.md` is the source of truth while the work runs, and the
  PR body is its tracked copy.
- **The tracker is a project recipe, not a kit dependency.** The kit needs three
  things from a tracker: read a ticket, post a comment, and link a PR. A project describes how to
  do each in one short file, `.claude/pd-bot/tracker.md`: an MCP tool, a CLI command, or "the
  owner pastes the text". Skills say "read the ticket with the project's tracker recipe" instead
  of `gh issue view`. Without the file, the owner pastes the ticket text and the PR carries the
  ticket id. `pd-setup` writes the file; a GitHub recipe ships as the example.
- **First recipe: the Tazko CLI** (checked with `tazko --help` on 2026-12-19). Read:
  `tazko card view <card> --json`. Comment: `tazko card comment <card> <text>`. Link a PR: a
  comment with the PR URL, because `tazko card link` joins two cards, not a card and a URL. The
  recipe never runs `tazko auth token`: it prints a secret.
- **Either the owner or the agent creates the card.** A slice starts from a card the owner made,
  or from none. With none, the agent creates one after the owner confirms the table
  (`tazko card create --board <board> <title>`, then the table as a comment, because `create`
  takes a title and no body). Creating a card is a fourth, optional line of the recipe, which
  also names the board and list.
- **Skipped for a slice:** `pd-tickets`, a second `pd-intake`, a separate `Verify:` row and
  separately written UAT scenarios.
- **Kept:** an independent reviewer, tests first, the owner's merge (the second checkpoint), and
  every boundary of ADR 0008.

## Consequences

- The owner answers once, on a draft table, instead of on several open questions, and then once
  more at the merge.
- One source for behavior: tests, the browser check and the PR cannot drift from each other.
- If the table is wrong, everything after it is wrong and still green. The owner's confirmation
  is the guard; that step must not become a rubber stamp.
- The browser check needs a project that can start its app the same way every time
  (`verify.config.json`, `pd-verify/references/run-app.md`), set up once per project.
- Eleven plugin files name `gh issue` or a GitHub issue today (skills and the `researcher`
  agent); they move to the recipe. A skill cannot pre-allow a tool it does not know, so the
  project's own settings allow the tracker's tools.
- Callers of `pd-uat` change: `pd-review`, `pd-orchestrate/references/milestone.md`,
  `pd-intake/references/verify-login.md`, `skills/README.md`, and the notes in `HANDOFF.md`
  and `CHANGELOG.md`.
- Following ADR 0008, this flow is a hypothesis. A pilot on one slice (the sidebar) comes before
  the skills change, and it times each step.

## Alternatives

- **Keep the current path.** Works, but writes the behavior three times and asks the owner
  several times for one part of a prototype.
- **Keep `pd-uat` and `pd-verify` separate, both fed by the table.** Two skills that run the same
  rows in the same browser; the second adds cost and no independence.
- **Judge pass or fail from a visual diff against the prototype.** The prototype is a standalone
  HTML page, not the real app with its design system and data. Pixel differences are expected and
  say nothing about behavior.
- **Let the worker write the behavior table.** Faster, but the check would then test what was
  built, not what was asked.
