---
name: pd-verify
description: Prove that a finished ticket works in a real run, with a pass or fail result from assertions. Runs an owner-confirmed behavior table row by row in the browser, blind to the plan and the diff, or a ticket's `Verify:` row. Use when the code of such a slice or ticket is ready, or for a milestone's feature test.
allowed-tools: Read, Write, Edit, Grep, Glob, Bash, mcp__plugin_playwright_playwright__browser_navigate, mcp__plugin_playwright_playwright__browser_fill_form, mcp__plugin_playwright_playwright__browser_click, mcp__plugin_playwright_playwright__browser_snapshot, mcp__plugin_playwright_playwright__browser_take_screenshot, mcp__plugin_playwright_playwright__browser_console_messages, mcp__plugin_playwright_playwright__browser_run_code_unsafe
---

# Verify

Does the running app do what was asked? Pass or fail comes from assertions; a still is only evidence for a person. Never
change code, tests, a row or the table to get a pass, and never open a claude.ai artifact link.

Use the Playwright MCP browser tools, not npm Playwright or Chrome DevTools MCP (that one is for debugging). If a tool
named here is missing, find it with `ToolSearch` by the tail of its name (`browser_navigate`), whatever the prefix.

- **A behavior table** (rows B1..Bn: precondition, action, observable result), from the prompt or the `## Behavior table`
  of `specs/<slug>/brief.md`; a milestone's scenarios run the same way. The check is blind: run it in a session or agent
  other than the worker, and do not read the plan, the diff, `git log`, `docs/adr/` or any other `specs/` file, because a
  check that has seen the code tends to test what was built instead of what was asked. For a reference still of the same
  state you may open the prototype file (the `prototype` key of `.claude/pd-bot.json`, else
  `specs/<slug>/prototype.html`); a difference from it is never a failure by itself.
- **A `Verify:` row** (a ticket without a table): its steps. Backend: the ticket's test command, then start the service
  and `curl` each endpoint, comparing status and body. Frontend: the unit tests, then the browser steps. Both: also the
  API contract against the frontend fixture. Docs or config: the commands the row lists.

Before you start a service, log in or use the browser, read `references/run-app.md`. No config in table mode, missing
credentials or an app that will not start is BLOCKED with the reason, not a row failure.

## Report

The commit you ran, then per table row or `Verify:` step: PASS, FAIL or `not-browser-checkable` (about a doc, a log or a
config; it does not count), the assertion text and the still path; then the console error count. Any FAIL makes the run
FAIL. This table, with the stills, goes into the PR body.
