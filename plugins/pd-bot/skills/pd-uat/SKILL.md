---
name: pd-uat
description: Check the running app against the owner's request, blind to the plan, the diff and the Verify row. Use after a ticket is built, or from `/pd-bot:pd-uat N`, for FE, BE and FE+BE tickets.
allowed-tools: Read, Grep, Glob, Bash, mcp__plugin_playwright_playwright__browser_navigate, mcp__plugin_playwright_playwright__browser_fill_form, mcp__plugin_playwright_playwright__browser_click, mcp__plugin_playwright_playwright__browser_snapshot, mcp__plugin_playwright_playwright__browser_take_screenshot, mcp__plugin_playwright_playwright__browser_console_messages, mcp__plugin_playwright_playwright__browser_run_code_unsafe
---

# UAT

Does the running app do what the owner asked? The owner's words are the only source, because a
check that has read the plan or the diff tends to test what was built instead of what was asked.
Pass or fail comes from assertions, not screenshots.

## Input

The issue body and its `Confirmed decisions` comment. When the prompt supplies the request text,
use that; only a standalone `/pd-bot:pd-uat N` runs `gh issue view`, and then you ignore any
`Verify:` text yourself. Do not read `git log`, diffs, `docs/adr/`, `specs/` or a plan.

## Scenarios

Number the acceptance bullets AC1..ACn. Write 3 to 8 scenarios: each AC at least once, then up to
3 negative or extra ones. An AC no browser can check (a doc, a log, a config) gets a
`not-browser-checkable` row and does not count toward pass or fail.

## Run the app

The recipe is the path the prompt gives (`The recipe file is <path>`), else
`${CLAUDE_PLUGIN_ROOT}/skills/pd-verify/references/run-app.md`. A plain Read does not resolve
`${CLAUDE_PLUGIN_ROOT}`: when it is unset, the plugin directory is two folders above this
SKILL.md. Follow its Start config, Login and Browser steps with the Playwright MCP tools (find a
missing one with `ToolSearch` by the tail of its name), with these differences:

- Use an existing config only (the prompt's path, a `Config:` line in Confirmed decisions, else
  `verify.config.json` at the repo root); do not infer, write or commit one.
- No config, missing credentials (throwaway ones only where `config.md` allows) or an app that
  will not start: report BLOCKED with the reason. That is not an AC failure.
- Use the config's port, and stop the app when done.

## Report

A table: scenario, covers, PASS or FAIL, assertion, still path; then the console error count
(reported, not a failure by itself). `passed_ac` is true only when every browser-checkable AC
passed; failed negative or extra rows go into `non_ac_failures`. Do not change code, tests or config.
