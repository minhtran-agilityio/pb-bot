---
name: pd-finishing-a-development-branch
description: Verify a finished branch, push it, and open a pull request with a clear body. Opens the PR only; a human merges. Use when a branch is complete and ready for a pull request.
allowed-tools: Read, Write, Grep, Glob, Bash
---

# Finishing a Development Branch

Goal: a pushed branch and one open PR that a human can review and merge with confidence.

1. Find the branch, its base and the changes (`git diff --stat <base>...HEAD`). Ask the owner only
   if the base is unclear.
2. Verify: run the tests this branch can affect
   (`${CLAUDE_PLUGIN_ROOT}/skills/pd-work/references/test-scope.md`). Skip what already ran on this
   exact head SHA, such as a reviewer's pass, and say so. Leave the full suite to CI when CI runs
   it. A failing branch is not ready to push; fix it or report what fails.
3. Push without force: `git push -u origin <branch>`.
4. Open one PR against the base with `gh pr create`. A UI change needs before and after screenshots
   on the PR: `references/ui-evidence.md` (skip when the caller says a later step attaches them).
   A branch built from a behavior table needs that table's `pd-verify` result on this head; a FAIL
   row means the branch is not ready.
5. Link the PR on the ticket with the `Link PR` line of the project's tracker recipe
   (`.claude/pd-bot/tracker.md`), after showing the owner the text. Without a recipe, the PR
   body's ticket id is the link.
6. Return the URL. A human reviews and merges.

## PR body

- **Summary**: what changed, in two or three sentences.
- **Why**: the problem, and the ticket id (`Closes #n` when the tracker is GitHub).
- **Changes**: the behavior changes a reviewer should know, not a file list.
- **Decisions**: ADR links, or the decisions made on the way and how to reverse each. For a
  UI change, add the worker's design decision table (decision, other options, why), so the owner can
  correct a choice by its row; leave it out when there is none.
- **Testing**: the real commands run and their counts (for example `pytest: 42 passed`).
- **Behavior table** (when the brief has one): each row's id, precondition, action and observable
  result, with PASS or FAIL from the `pd-verify` run and its still (`references/ui-evidence.md`):
  the merge is judged against this table.
- **Risk**: what could break and how likely.
- **How to revert**: the exact command.
- **Notes**: follow-ups, limitations, open questions.

## Safety

Never merge, force-push, amend, `git clean` or discard work: the branch may hold work you did not
write, and the owner decides the merge. Stage named files, not `git add -A`.

## Auto mode

With `Mode: auto` the caller cannot answer: take the recommended option on any ambiguity and list
it under Decisions in the PR body. When tests keep failing, stop and report instead of pushing.
