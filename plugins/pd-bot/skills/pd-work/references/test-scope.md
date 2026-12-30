# Test scope

The one home of which tests run when. Every check that can fail because of this change runs, and
nothing runs again for no reason: on one ticket a worker and a reviewer each ran everything every
round, and that cost hours.

## Targeted run, every round

From `git diff --name-only <base>...HEAD` (in a fix round, `<last checked SHA>..HEAD`), run:

- the unit and integration tests of the changed modules, and lint and type checks for the changed files;
- the e2e specs that use what changed: grep the e2e folder for the route, the component and the API
  path. `playwright test --only-changed=<base>` misses a spec that reaches changed server code over HTTP;
- the `done_when` commands.

Widen it to everything that depends on the change when it touches shared ground: dependencies or a
lockfile; build, test or CI config; test helpers, fixtures or seed data; a schema or migration; shared
layout, routing, auth or global styles; a module most of the code imports.

Put the list in the `review-request` with one reason per item, and the changed files you could not
match to a test: the reviewer checks the list instead of rebuilding it. Do not run a test a second time
when no file changed since it passed.

## Full check: once, last

The full suite, full e2e included, runs once, as the last step. No code reaches `main` without it, a
single ticket on a `feat/*` branch included. The worker never runs it. The brief's `tests` line names who
does; when it does not, the reviewer reads the CI config:

- **CI**, when its config runs the full suite on a pull request into this ticket's base branch. Nobody
  runs it locally.
- **The reviewer** otherwise, or for the part CI leaves out (say, e2e): when no finding is open and the
  targeted tests passed, on the head it is about to pass.
- **A ticket into `feat/*`** passes on its targeted tests. The full check runs once for the whole
  feature, on the tip that goes to `main`: by CI on the feature PR, else by the whole-feature reviewer
  (`pd-orchestrate/references/milestone.md`), or, when the branch holds a single ticket, by that ticket's
  own reviewer.
- **You**, when there is no reviewer, as when `pd-finishing-a-development-branch` is used alone, the PR goes
  into `main` and CI does not cover it: last, on the head you push. If it cannot run, the PR says so.

After a full check has finished, a later head runs only what the new commits touched and every test
that failed in it. The full check runs again only when a fix went beyond the findings or failures, a
merge of the base conflicted in code or tests (not only docs or the CHANGELOG), or, for a feature,
another ticket that changed code or tests landed after it. A `pass` names the SHA it ran on. Exit 75 (the
wait below ran out), a timeout or a stopped run is no run.

Run it as `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-heavy.sh -- <full command>` (with the real path), so
heavy runs on one machine take turns: two at once overload it, and tests then fail that pass alone.
`fleet-usage.sh` sees a heavy run only by that call or
by a `run-tests.sh`.

## A red full check

Rerun only the failed tests, each alone, on the same head. A failure that repeats is the change's, or
the base's (known failures decide). A test that passes alone is never silently green: name it in the
result with its evidence, and the orchestrator adds it to the known-failures file marked
`load-dependent`. A reviewer may `pass` with such tests only when each was run alone, passed and is
named. No test is skipped or loosened.

## A head that only merges the base in

Read the files that both sides changed, and run the targeted list plus the tests those files touch. A
merge without a conflict can still undo the ticket (two people once changed one rule in opposite
directions on one day): look for each of the ticket's decisions, the `done_when` and the owner's
answers, in the merged code. The `pass` names the new head and the SHA the full check ran on.

## Known failures on the base

The brief names the project's known-failures file; a failure listed there is proven, except a
`load-dependent` one, which you run alone again. Prove a new one once, on the base, and put the test
name, the base SHA and the failure line under `known_base_failures` in your `review-request` and your
report. A tool missing on this machine is not a base failure: tell the orchestrator at once.

A foreground command stops at about 10 minutes: run a long suite in the background and wait for its
exit notification. Read the summary and the failures in its log, not the whole log.
