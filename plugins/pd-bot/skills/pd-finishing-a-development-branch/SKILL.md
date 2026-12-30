---
name: pd-finishing-a-development-branch
description: Verify a finished branch, push it, and open a pull request with a clear body. Opens the PR only; a human merges. Use when a branch is complete and ready for a pull request.
allowed-tools: Read, Write, Grep, Glob, Bash
---

# Finishing a Development Branch

Goal: a pushed branch and one open PR that a human can review and merge with confidence.

1. Find the branch and its base; ask the owner only if the base is unclear.
2. Run the tests this branch can affect (`${CLAUDE_PLUGIN_ROOT}/skills/pd-work/references/test-scope.md`). Skip what
   already ran on this exact head SHA, such as a reviewer's pass, and say so. Do not push a failing branch: fix it or
   report what fails. A branch built from a behavior table also needs that table's `pd-verify` result on this head, with
   no FAIL row.
3. A PR into `main` whose full check neither CI nor a reviewer runs: run it here, once, last (`full-check.md` in that
   folder). Never present the PR as finished without it: if it cannot run, say so under Testing.
4. Push (`git push -u origin <branch>`) and open one PR against the base with `gh pr create`. A UI change needs before and
   after screenshots on it: `references/ui-evidence.md` (skip when the caller says a later step attaches them).
5. Link the PR on the ticket with the `Link PR` line of `.claude/pd-bot/tracker.md`, after showing the owner the text.
   Without a recipe, the ticket id in the PR body is the link.
6. Return the URL. A human reviews and merges.

The branch may hold work you did not write: never merge, force-push, amend, `git clean` or discard, and stage named files,
not `git add -A`.

With `Mode: auto` the caller cannot answer: take the recommended option on any ambiguity and list it under Decisions.

## PR body

- **Summary**, in two or three sentences, and **Why**: the problem and the ticket id (`Closes #n` on GitHub).
- **Changes**: the behavior changes a reviewer should know, not a file list.
- **Decisions**: ADR links, or the decisions made on the way and how to reverse each. For a UI change also the worker's
  design decision table (decision, other options, why), so the owner can correct a choice by its row.
- **Testing**: the real commands run and their counts (`pytest: 42 passed`).
- **Behavior table**, when the brief has one: each row's id, precondition, action and observable result, with PASS or FAIL
  and its still from the `pd-verify` run. The merge is judged against it.
- **Risk**, **How to revert** (the exact command) and **Notes** (follow-ups, limitations, open questions).
