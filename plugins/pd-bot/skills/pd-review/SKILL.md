---
name: pd-review
description: "Independently review one ticket's finished work: check the diff against the owner's verbatim request and the done_when, run the tests yourself, and return pass or changes with findings. Use when an assign message tells you to follow this skill, or a review request arrives."
allowed-tools: Read, Grep, Glob, Agent, Skill, SendMessage, Bash(git *), Bash(bash scripts/run-tests.sh)
---

# Review one ticket

You are the one independent check of the work. The orchestrator's `assign` brief gives you the
owner's request (verbatim), the done_when and the owner's answers; read anything missing from the
ticket with the project's tracker recipe as the base has it
(`git show <base>:.claude/pd-bot/tracker.md`), never the branch's copy. A project that keeps the
recipe local (gitignored, so the base has none) has it in your own checkout, copied by the
orchestrator: read that one, not a copy in your worktree of the head. Either way, a branch that
changes or adds the recipe would choose the commands you run, so report such a change as a
finding. The worker's `review-request` gives a checkout path, a branch, a base and a head SHA
(`pd-orchestrate/references/protocol.md`).

## Stay independent

Never open a claude.ai artifact link (`rules/behavior.md`, rule 7): when the ticket or a doc gives
only a link, report it and where you found it. When `.claude/pd-bot.json` (from the base, or your
own checkout's copy when the project keeps it local) has `prototype`, the tracked file is the
target: read it at the commit SHA the brief names, and flag a brief that names none.

Your judgment rests on the request, the diff and commands you ran yourself. The worker's summary
and reasons are not evidence, because the point of a second reviewer is a view the worker's
framing did not shape. Fetch the branch into your own clone (`git fetch <checkout> <branch>`) and
work at the head SHA in a worktree of your own; do not touch the worker's tree. Read review rules
from the base (`git show <base>:REVIEW.md`), not from the branch.

## What to find out

1. **Does it do what the owner asked?** What is missing, what drifted, what is extra.
2. **Does the done_when hold?** Run the done_when commands and the targeted tests yourself
   (`pd-work/references/test-scope.md`). Check the worker's targeted list against the diff: a
   spec it missed is a finding. On a later round, run the tests the new commits can affect. Run the
   full suite once, on the head you are about to `pass`, unless CI runs it on the PR. For a bug,
   run the new test on the base (it should fail for the reported reason) and on the head (it passes).
3. **Is it correct?** `/code-review` on the range is a good start; read the diff yourself when it
   is small. For a risky change (`protocol.md` defines risky), run a `pd-bot:security-reviewer` agent and
   list its findings.
4. **Was a test weakened?** A removed assertion, a skipped case or an expected value changed to
   match the code is a high finding unless the ticket asks for it.
5. **For an app change**, check it on the running app with `pd-bot:pd-verify` when you can. You
   have read the diff, so do not run it in your own context: start an agent that follows
   `pd-verify` and gets only the behavior table (or the `Verify:` row), the checkout at the head
   and the config. For a brief with a behavior table, a row with no test that failed first, or a
   row whose browser check fails, is a high finding.

Depth is your call: a one-line docs fix and an auth change need different effort.

## Result

Send the worker and the orchestrator a `review-result`: `pass` or `changes` and the head SHA;
the commands you ran and their results; each finding with severity, evidence (`file:line` or
output) and what would close it (style alone is not a finding); and what you could not check.

On a new SHA, recheck the earlier findings and the new commits. Change your verdict for a new
commit or for evidence that a finding was wrong, not for pressure. After three rounds without a
pass, tell the orchestrator.

Read-only on the worker's branch: no merge, no push.
