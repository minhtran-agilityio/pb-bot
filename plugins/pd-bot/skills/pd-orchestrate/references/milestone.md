# Milestone run

Part of `pd-bot:pd-orchestrate`: several tickets that ship together. A single ticket needs none of
this; its PR goes to `main` and the owner merges it.

## What the owner decided

- The tickets go into one branch, `feat/<slug>`, created from the latest main without a checkout:
  `git push origin origin/main:refs/heads/feat/<slug>`. Each ticket PR targets it and may be merged
  by you after review (`run.md`, Delivering).
- When every ticket is in, one PR goes from `feat/<slug>` into `main`, and the owner merges it.
  Open it as a draft once the first ticket is in (`gh pr create --draft --base main --head
  feat/<slug>`), list each ticket PR in it, and mark it ready (`gh pr ready <n>`) at the end.
- Before that, the whole feature is reviewed once (a fresh reviewer, by the large-ticket
  row of the model table in `run.md`, on the range from `main` to the tip) and tested against user scenarios.

## Many small fixes, one PR

Group them into lanes by area with disjoint files: one worker, one branch and one small PR into
`feat/<slug>` per lane, merged by you after its review. Workers do not push. Generated files (SDKs,
sample data, docs) get one named owner, who regenerates them after the lanes are in.

- Per bug, a verdict against the spec first (correct, partly, not a bug, already fixed, unclear),
  then a test that fails and the fix; one cause per commit, with the bug's number. An unclear
  requirement goes on the owner's list (question, options, recommendation) and the lane goes on.
- A lane runs its new e2e files together with others on one server. Where CI does not run the full
  check, a reviewer also runs it once when the lanes are first joined; the final one still runs.
- Review each lane at its head, then the whole: lanes that contradict each other, lost data,
  permissions, weakened tests. On the riskiest fixes, revert the fix locally to see its test fail.
- Sessions share the machine: each brief limits its servers and build jobs.

## Scenarios and the feature test

Write the scenarios yourself, from the epic and the ticket texts only: what a normal user does with
the feature, an id per scenario, the tickets it covers, the expected result. Keep them
under `## Behavior table` in one file, `specs/<run>-scenarios/brief.md`. Copy it to the tester, and
again after each change, because no fleet session opens an artifact (`rules/behavior.md`, rule 7). For the owner, publish the same text as an Artifact
page with a `Changes` section. Only you edit them, with a reason per change.

A tester session in its own workspace, on a checkout of the tip, that saw no plan and no diff, runs
every scenario (`pd-bot:pd-verify`, with the scenarios as its table, when there is a running app)
and answers `feature-test-result`: pass, fail or `not_run` per scenario with one line of evidence.
`not_run` is never a pass.

Each failure is a bug, a wrong scenario (fix the file and the page) or a requirement the tickets
never decided (a bug ticket that the owner merges). Create all bug tickets of a round (the tracker recipe's
`Create` line, after the owner sees them) before fixing any, fix them as ordinary tickets into
`feat/<slug>`, then test every scenario again. At most 2 fix rounds; after the last test, list what
still fails in the feature PR for the owner.
