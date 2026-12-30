# Milestone run

Several tickets that ship together. A single ticket on a `feat/*` branch needs only the PR and the full check of steps 2
and 4.

1. **Branch.** The tickets go into `feat/<slug>`, made from the latest main without a checkout:
   `git push origin origin/main:refs/heads/feat/<slug>`. You merge each ticket PR into it after review (`run.md`,
   Delivering).
2. **Feature PR.** One PR goes from `feat/<slug>` into `main`, and the owner merges it. Open it as a draft once the
   first ticket is in (`gh pr create --draft --base main --head feat/<slug>`) and list each ticket PR in it.
3. **Whole-feature review and feature test**, once every ticket is in. A fresh reviewer (the large-ticket row of the
   model table) reads the range from `main` to the tip, also for tickets that contradict each other, lost data,
   permissions and weakened tests.
4. **Full check**, last, on the tip that goes to `main` (`pd-work/references/test-scope.md`). Where that reviewer runs
   it, its brief says to hold it until you ask, when the fixes from step 3 are merged. A red run is fixed by a ticket
   into `feat/<slug>`. Mark the PR ready (`gh pr ready <n>`) only when the full check covers its tip.

## Many small fixes

Group them into lanes by area with disjoint files. A lane is one ticket (brief, worker, reviewer, small PR into
`feat/<slug>`); a long one gets a fresh worker between bugs. Generated files (SDKs, sample data, docs) are a last lane,
after the others are in. Each lane brief says:

- What it leaves to that last lane.
- Per bug, a verdict against the spec first (correct, partly, not a bug, already fixed, unclear), then a failing test
  and the fix; one cause per commit, with the bug's number. An unclear requirement goes on the owner's list, with
  options and a recommendation, and the lane goes on.
- Run new e2e files on one server with a few that share their data, not all; limit servers and builds.
- The reviewer reverts the riskiest fixes locally to see their tests fail.

## Feature test

Write the scenarios yourself, from the epic and the ticket texts only: what a normal user does, an id, the tickets it
covers, the expected result. They live under `## Behavior table` in `specs/<run>-scenarios/brief.md`, which the tester
gets again after each change, and for the owner on an Artifact page with a `Changes` section. Only you edit them, with a
reason per change.

A tester session in its own workspace, on a checkout of the tip, that saw no plan and no diff, runs every scenario
(with `pd-bot:pd-verify` when there is a running app) and answers `feature-test-result`: pass, fail or `not_run` per
scenario with one line of evidence. `not_run` is never a pass.

Each failure is a bug, a wrong scenario (fix the file and the page) or a requirement the tickets never decided (a bug
ticket that the owner merges). Create all bug tickets of a round (recipe, `Create`, after the owner sees them) before
fixing any, fix them as ordinary tickets into `feat/<slug>`, then test every scenario again. At most 2 fix rounds; what
still fails after the last test goes in the feature PR for the owner.
