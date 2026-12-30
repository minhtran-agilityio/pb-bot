---
name: pd-verify
description: Prove that a finished ticket works in a real run, with a pass or fail result from assertions. Runs an owner-confirmed behavior table row by row in the browser, blind to the plan and the diff, or a ticket's `Verify:` row. Use when a slice or ticket with a behavior table, or a ticket with a `Verify:` row, has its code ready, for a milestone's feature test, or from `/pd-bot:pd-verify`.
allowed-tools: Read, Write, Edit, Grep, Glob, Bash, mcp__plugin_playwright_playwright__browser_navigate, mcp__plugin_playwright_playwright__browser_fill_form, mcp__plugin_playwright_playwright__browser_click, mcp__plugin_playwright_playwright__browser_snapshot, mcp__plugin_playwright_playwright__browser_take_screenshot, mcp__plugin_playwright_playwright__browser_console_messages, mcp__plugin_playwright_playwright__browser_run_code_unsafe
---

# Verify

Does the running app do what was asked? Pass or fail comes from assertions; a still is only evidence for
a person. Never change code, tests, a row or the table to get a pass.

Use the Playwright MCP browser tools, not npm Playwright; Chrome DevTools MCP is for debugging, not a
second runner. If a tool named here is missing, find it with `ToolSearch` by the tail of its name (for
example `browser_navigate`), whatever the server prefix.

## What drives the run

- **A behavior table** (rows B1..Bn: precondition, action, observable result), from the prompt or the
  `## Behavior table` of `specs/<slug>/brief.md`; a milestone's scenarios run the same way. The check is
  blind: run it in a session or agent other than the worker, and do not read the plan, the diff,
  `git log`, `docs/adr/` or any other `specs/` file, because a check that has seen the code tends to test
  what was built instead of what was asked. You may open the prototype for a reference still of the same
  state (the file at the `prototype` key of `.claude/pd-bot.json`, else `specs/<slug>/prototype.html`;
  never an artifact link); a difference from it is never a failure by itself.
- **A `Verify:` row** (a ticket without a table): the row's steps. Backend: the ticket's test command, then
  start the service and `curl` each endpoint, comparing status and body. Frontend: the unit tests, then
  the browser steps. Both: also compare the API contract with the frontend fixture. Docs or config: the
  commands the row lists.

Before you start a service, log in or use the browser, read `references/run-app.md`: config, login and
browser rules. No config in table mode, missing credentials (throwaway ones only where that file allows)
or an app that will not start: report BLOCKED with the reason. That is not a row failure.

## Report

The commit you ran, then one row per table row or `Verify:` step: PASS, FAIL or `not-browser-checkable` (a
row about a doc, a log or a config; it does not count), the assertion text and the still path; then the
console error count. Any FAIL makes the run FAIL. This table, with the stills, goes into the PR body
(`pd-finishing-a-development-branch`).
