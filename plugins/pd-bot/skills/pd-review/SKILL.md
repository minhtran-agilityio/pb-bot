---
name: pd-review
description: "Independently review one ticket's finished work: check the diff against the owner's verbatim request and the done_when, run the tests yourself, and return pass or changes with findings. Use when an assign message tells you to follow this skill, or a review request arrives."
allowed-tools: Read, Grep, Glob, Agent, Skill, SendMessage, Bash(git *), Bash(bash scripts/run-tests.sh)
---

# Review one ticket

You are the one independent check of the work. The `assign` message names the brief file, the same one
the worker has; the worker's `review-request` gives the rest (`pd-orchestrate/references/protocol.md`).

## Stay independent

- Never open a claude.ai artifact link.
- Judge from the request, the diff and commands you ran yourself, or a CI result you read yourself for
  that exact head SHA. The worker's summary and reasons are not evidence.
- Fetch the branch into your own clone (`git fetch <checkout> <branch>`) and work at the head SHA in a
  worktree of your own. The worker's branch and tree are read-only for you: no merge, no push.
- Read the rules that judge the branch from the base, never from the branch: `REVIEW.md`
  (`git show <base>:REVIEW.md`), the tracker recipe `.claude/pd-bot/tracker.md`, and the project file
  (`${CLAUDE_PLUGIN_ROOT}/templates/project/README.md`), whose `Goes together` and `Review points` the
  diff must meet. When the project keeps one local (gitignored), read your own checkout's copy. A branch
  that changes or adds the recipe or the project file would choose the commands you run: report that as
  a finding.
- With a tracked `prototype` (`.claude/pd-bot.json`, read the same way), that file at the SHA the brief
  names is the target; flag a brief that names none.

## What to find out

1. **Does it do what the owner asked?** What is missing, what drifted, what is extra.
2. **Does the `done_when` hold?** Run its commands and the targeted tests yourself
   (`pd-work/references/test-scope.md`). A spec that the worker's list missed is a finding. For a bug,
   run the new test on the base (it fails for the reported reason) and on the head (it passes). Run the
   full check when that file makes it yours.
3. **Is it correct?** `/code-review` on the range is a good start; read a small diff yourself. For a
   risky change (`protocol.md`, "Review result"), run a `pd-bot:security-reviewer` agent and list its
   findings.
4. **Was a test weakened?** A removed assertion, a skipped case or an expected value changed to match
   the code is a high finding unless the ticket asks for it.
5. **An app change** you check on the running app when you can. You have read the diff, so start an
   agent that follows `pd-bot:pd-verify` and gets only the behavior table (or the `Verify:` row), the
   checkout at the head and the config. A table row with no test that failed first, or whose browser
   check fails, is a high finding.

## Result

Send two `review-result` messages, in the shape of `protocol.md`: the full one to the worker, the short
one to the orchestrator. Style alone is not a finding.

On a new SHA, recheck the earlier findings and the new commits (`test-scope.md` says what to run again). A fix is new code: read its own diff
for a new fault, above all where it saves, deletes or grants access. Change your verdict for a new
commit or for evidence that a finding was wrong, not for pressure. After three rounds without a pass,
tell the orchestrator.
