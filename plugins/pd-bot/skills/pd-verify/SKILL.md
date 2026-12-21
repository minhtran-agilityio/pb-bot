---
name: pd-verify
description: Prove that a finished ticket works in a real run, with a pass or fail result from assertions. Runs an owner-confirmed behavior table row by row in the browser, blind to the plan and the diff, or a ticket's `Verify:` row. Use when a slice or ticket with a behavior table, or a ticket with a `Verify:` row, has its code ready, for a milestone's feature test, or from `/pd-bot:pd-verify`.
allowed-tools: Read, Write, Edit, Grep, Glob, Bash, mcp__plugin_playwright_playwright__browser_navigate, mcp__plugin_playwright_playwright__browser_fill_form, mcp__plugin_playwright_playwright__browser_click, mcp__plugin_playwright_playwright__browser_snapshot, mcp__plugin_playwright_playwright__browser_take_screenshot, mcp__plugin_playwright_playwright__browser_console_messages, mcp__plugin_playwright_playwright__browser_run_code_unsafe
---

# Verify

Does the running app do what was asked? Pass or fail comes from assertions, never a screenshot: a
still is evidence for a person.

Use the Playwright MCP browser tools, not npm Playwright; Chrome DevTools MCP is for debugging, not
a second runner. If a tool named here is missing, find it with `ToolSearch` by the tail of its name
(for example `browser_navigate`), whatever the server prefix. If an argument is refused, fix the
call from the error.

## What drives the run

- **A behavior table** (rows B1..Bn: precondition, action, observable result), from the prompt or
  the `## Behavior table` of `specs/<slug>/brief.md`. A milestone's scenarios run the same way. The
  owner confirmed the table before the code existed, so the check stays blind: run it in a session
  or agent other than the worker, and do not read the plan, the diff, `git log`, `docs/adr/` or
  any other `specs/` file. A check that has seen the code tends to test what was built instead of
  what was asked. You may open the prototype for a reference still of the same
  state (the file at the `prototype` key of `.claude/pd-bot.json` when set, else
  `specs/<slug>/prototype.html`; never an artifact link, `rules/behavior.md` rule 7); a difference from it is never a failure by itself. Use an existing config only (the
  prompt's path, else `verify.config.json` at the repo root); do not infer, write or commit one.
- **A `Verify:` row** (a ticket without a table): the row's steps, by ticket type:

| Type | Work |
|---|---|
| BE | Run the ticket test command. Start the service. `curl` each endpoint, compare status and body. |
| FE | Run the unit tests. Then the browser steps. |
| FE+BE | Run the BE work. Compare the API contract with the FE fixture. Then the browser steps. |
| Docs or config | Run the lint and done-when commands the `Verify:` row lists. |

## Run the app

Before Start config, Login or Browser steps, read `references/run-app.md`. It holds the config, login and browser rules. Tickets that start no service and call no HTTP skip it.

No config (table mode), missing credentials (throwaway ones only where `references/config.md`
allows) or an app that will not start: report BLOCKED with the reason. That is not a row failure.

## Base mode

`Mode: base` checks that the steps fail on the base commit, in a worktree without ticket code:

1. Read `verify.config.json` from the implement worktree path in the prompt. Never write or commit it.
2. Run Start config (step 5, with the `PORT` and `env` export), Login and Browser steps from `references/run-app.md` as usual. Commit nothing.
3. The steps are expected to FAIL. Report the real result, do not judge it.
4. Do not retry. The workflow decides what the result means.

## Report

The commit you ran, then a table: one row per table row or `Verify:` step, with PASS, FAIL or
`not-browser-checkable` (a row about a doc, a log or a config; it does not count), the assertion
text and the still path; then the console error count. Any FAIL makes the run FAIL. Console errors
fail a `Verify:` row run; in a behavior table run they are reported, not a failure by themselves
unless a row asserts on them (`references/run-app.md`). This table, with the stills, goes into the
PR body (`pd-finishing-a-development-branch`). Never change code, tests, a row or the table to get
a pass.
