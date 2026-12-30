---
name: pd-work
description: "Carry one ticket (bug or feature) end to end as a worker session: pick your own method, run the tests yourself, get one independent review, and hand back a short plain report. Use when a brief or an assign message tells you to follow this skill."
allowed-tools: Read, Write, Edit, Grep, Glob, Agent, Skill, SendMessage, AskUserQuestion, Bash(git *), Bash(bash scripts/run-tests.sh)
---

# Work one ticket

The `assign` message names your checkout, reviewer, orchestrator and brief file. Read the brief, again after a
compaction. How you get to done is your call. Message shapes: `pd-orchestrate/references/protocol.md`.

Read the project file (`.claude/pd-bot/project.md`), and the ticket with the tracker recipe (`.claude/pd-bot/tracker.md`)
when the brief does not quote it. Take both files from the base (`git show <base>:<path>`), or from your checkout when the
project keeps them local.

## Done

At the head commit of your branch:

- The ticket's behavior is there, nothing outside the ticket changed, and you ran what shows each `done_when`. For a bug,
  a test fails on the base for the reported reason and passes on your head.
- Each row of a behavior table (B1..Bn, in the brief or `specs/<slug>/brief.md`) has a test, named with its id, that you
  saw fail before you wrote the code. The owner confirmed the table: a row that cannot hold is a `question`, not an edit.
- The targeted tests pass and you saw that output (`references/test-scope.md`). Leave out the full check and any benchmark
  the ticket does not ask for; a risky change or a bug that is hard to reproduce gets as many checks as it needs.
- You compared your screenshot with each picture the brief names. A difference fails only when it breaks the `done_when`;
  report the others.
- The reviewer returned `pass` for this commit.

Stay in your checkout, on your branch and inside the brief's `scope`. Commit; do not push, open a PR or merge. Merge a
moved base in only when the orchestrator asks, then request a review of that merge.

## Review and report

Commit, then send the `review-request`, without arguing for the change. Fix each finding or show evidence that it is
wrong, commit, and send the new SHA. After three rounds without a pass, tell the orchestrator and let it decide.

After the pass, send one `report` and stay available: `findings` or a new brief reopens the ticket, and its next pass gets
a report.

## When it comes up

| Situation | What to know |
|---|---|
| A bug with an unknown cause | a fix for a guessed cause moves the symptom: first get a fast command that goes red on this bug, and a probe whose result only the real cause predicts. Cannot reproduce it: a `question` with what you tried. Remove every probe, and name the cause and its evidence in the commit message and report. A secret in output becomes `<REDACTED>` |
| Two readings would build different things | `question`, and go on with what does not depend on it |
| Unknown code or library | `docs/solutions/INDEX.md` and `docs/adr/`, then a `pd-bot:researcher` agent; prefer reuse over building new |
| Several sound approaches, or a check that failed twice after a fix | `pd-bot:pd-shape` in auto mode or the `pd-bot:advisor` agent; still stuck: the orchestrator |
| Many moving parts | your own `specs/<slug>/plan.md`; `pd-bot:implementer` agents for steps in different files |
| A risky change (`protocol.md`) | the `pd-bot:security-reviewer` agent on your diff before review |
| A learning that will recur | a lesson, before the review: `${CLAUDE_PLUGIN_ROOT}/templates/structure/docs-solutions-README.md` |
| A choice a reader might not expect | in your report, with why and how to reverse |
| A UI change | untracked before and after screenshots: `${CLAUDE_PLUGIN_ROOT}/skills/pd-finishing-a-development-branch/references/ui-evidence.md`. While you build, note in `specs/<slug>/design-choices.md` (Decision, Other options, Why) each visible choice the ticket, brief and prototype leave open or disagree on: only the few (about six) the owner could want otherwise. One that changes what done means or a table row is a `question` |
| You build Rust | `CARGO_TARGET_DIR` unset or inside your workspace; elsewhere, list the folder as `cargo_target_dirs` in the report so clean-up can delete it |
| A `localFiles` file the brief names is missing | tell the orchestrator |
