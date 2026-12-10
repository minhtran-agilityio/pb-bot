---
name: pd-diagnosing-bugs
description: Find and prove the root cause of a bug before fixing it, and land the fix with a test that failed first. Use when a bug fix is the work, from `/pd-bot:pd-diagnosing-bugs` or when intake routes a bug here.
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Grep, Glob, Agent, Bash
---

# Diagnosing Bugs

Goal: a fix for the actual cause, shown by a test that failed for the reported reason before the
fix and passes after it. A fix for a guessed cause tends to move the symptom, and without a test
that failed first nobody can tell whether the bug is gone. Replace each secret with `<REDACTED>`
in anything you show or write.

Work on a branch of your own (`fix/<slug>` from the base, unless you already are on one). Keep
notes in `specs/<slug>/diagnosis.md` (`references/diagnosis-template.md`); they are what a reviewer
and `pd-compound` read later.

## What has to be true before the fix

- **A feedback loop.** One fast, repeatable command that goes red on this bug, run without a pipe
  so its exit code shows. `references/phases.md` lists ways to build one. When a human must act,
  start from `${CLAUDE_SKILL_DIR}/scripts/hitl-loop.template.sh`. When no loop is possible, ask the
  owner and say what you tried.
- **A minimal repro.** Each remaining input element is needed to show the symptom the user
  described.
- **A confirmed cause.** Write a few ranked hypotheses, each with a prediction that tells it apart
  from the others, before you probe. Probe one variable at a time with a unique `[DEBUG-xxxx]` tag
  on each log. If every hypothesis falls, write new ones; after a second round with nothing, ask
  the owner. The cause is confirmed when probe evidence supports one hypothesis.

## Fix and clean up

Commit a test at the seam where the symptom is observable, red, then the fix that turns it green.
When no seam exists, say so with the reason (`Seam: none — <reason>`). Run the loop again, remove
every probe and `[DEBUG-` tag (untracked files too), and name the confirmed cause in the commit
message and your report, with the red and green commands and their exit codes.
