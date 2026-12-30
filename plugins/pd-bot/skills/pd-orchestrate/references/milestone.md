# Milestone run

Part of `pd-bot:pd-orchestrate`: several tickets that ship together. A single ticket whose PR
goes to `main` needs none of this: the owner merges it. A single ticket on a `feat/*` branch still needs
the full check below before that branch goes to `main`.

## What the owner decided

- The tickets go into one branch, `feat/<slug>`, created from the latest main without a checkout:
  `git push origin origin/main:refs/heads/feat/<slug>`. Each ticket PR targets it and may be merged
  by you after review (`run.md`, Delivering).
- When every ticket is in, one PR goes from `feat/<slug>` into `main`, and the owner merges it.
  Open it as a draft once the first ticket is in (`gh pr create --draft --base main --head
  feat/<slug>`), list each ticket PR in it, and mark it ready (`gh pr ready <n>`) at the end.
- Before that, the whole feature is reviewed once (a fresh reviewer, by the large-ticket
  row of the model table in `run.md`, on the range from `main` to the tip) and tested against user scenarios.
- Where CI does not run the full check on a PR into `main`, that reviewer runs it once, last of all, on
  the tip that goes to `main`. No ticket PR gets one of its own. You ask for it when the review, the
  scenarios and their fixes are merged; until then the reviewer holds it (say so in its brief).
- Mark the feature PR ready only when the full check covers its tip. A red run is fixed by a ticket into
  `feat/<slug>`; the same reviewer then runs the failed tests and what the fix touched on the new tip.
  The full check runs again only when a fix went beyond the failures, another ticket that changed
  code or tests landed after it, or a merge of `main` conflicted in code or tests: no code reaches `main`
  without it.

## Many small fixes, one PR

Group them into lanes by area with disjoint files. A lane is one ticket (brief, worker, reviewer,
small PR into `feat/<slug>` that you merge), and a long one gets a fresh worker between bugs.
Workers do not push. Generated files (SDKs, sample data, docs) are a last lane of their own, after
the others are in. Each lane brief carries these rules and names what it leaves to that lane:

- Per bug, a verdict against the spec first (correct, partly, not a bug, already fixed, unclear),
  then a test that fails and the fix; one cause per commit, with the bug's number. An unclear
  requirement goes on the owner's list (question, options, recommendation) and the lane goes on.
- Run new e2e files on one server with a few that share their data, not all. Limit servers and builds.
- The reviewer reverts the riskiest fixes locally to see their tests fail.

The whole-feature review also looks for lanes that contradict each other, lost data, permissions and
weakened tests.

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
