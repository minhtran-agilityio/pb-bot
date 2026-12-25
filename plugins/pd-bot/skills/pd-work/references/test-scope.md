# Test scope

Used by `pd-work`, `pd-review` and `pd-finishing-a-development-branch`. Goal: every check that
can fail because of this change runs, and nothing else runs again for no reason: on one ticket a
worker and a reviewer each ran everything every round, and that cost hours (Gyre PS-import, 2026-12).

## Targeted run, every round

Start from what changed: `git diff --name-only <base>...HEAD` for the whole ticket, or
`<last checked SHA>..HEAD` for a fix round. Run:

- the unit and integration tests of the changed modules or packages (`cargo test -p <crate>`,
  `vitest run --changed <base>`, `jest --findRelatedTests <files>`, `go test ./<pkg>/...`,
  `pytest <test paths>`), and the lint and type checks for the changed files;
- the e2e specs that use what changed: a screen, a route, an endpoint, a job. Find them with grep:
  the route, the component and the API path in the e2e folder. `playwright test --only-changed=<base>`
  finds only specs that changed or import a changed file. It misses a spec that reaches changed
  server code over HTTP, so name those specs yourself.
- the `done_when` commands.

Widen the list to everything that depends on the change when it touches shared ground (dependencies
or a lockfile; build, test or CI config; test helpers, fixtures or seed data; a schema or a
migration; shared layout, routing, auth or global styles; a module most of the code imports).

Write the list down with one reason for each item, such as `e2e/import.spec.ts: drives /import,
which this change rewrites`, and put it in the `review-request`: the reviewer checks it instead of
rebuilding it. Say which changed files you could not match to a test.

## Full check, one runner per head

The brief's `tests` line names who runs the full suite, full e2e included. The worker never does.
When the brief does not say, the reviewer reads the CI config: does it run the full suite on a pull
request into this ticket's base branch?

- It does: CI is the runner, and nobody runs it locally.
- It does not, or only in part (say, no e2e): the reviewer runs what is missing, once, as its last
  step: no finding is open, the targeted tests passed, and this is the head it is about to pass.
  A ticket into a `feat/*` branch passes on its targeted tests; the full check then runs once for the
  whole feature, on the tip that goes to main: by CI on the feature PR, else by the whole-feature
  reviewer (`pd-orchestrate/references/milestone.md`). Only a run that
  reached the end counts: exit 75, a timeout or a stopped run is no run. After one, a fix round runs
  what the fix touched and every test that failed in it, and the full check again when the fix went
  beyond the findings. A `pass` names the SHA that the full check ran on.

Run it as `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-heavy.sh -- <full command>` (with the real path), so
heavy runs on one machine take turns: two at once overload it, and tests then fail that pass alone. Exit 75 means the
wait ran out and nothing ran. `fleet-usage.sh` sees a heavy run only by that call or by a
`run-tests.sh`.

## A red full check

Rerun only the failed tests, each alone, on the same head. A failure that repeats is the change's, or
the base's (known failures decide). A test that passes alone is never silently green: report it with
its evidence, and the orchestrator adds it to the known-failures file marked `load-dependent`. No test is skipped or loosened. A reviewer may `pass` with such tests only when
each was run alone, passed, and is named in the result.

## A head that only merges the base in

Worker and reviewer alike: a ticket into a `feat/*` branch needs no full check here, whatever follows
below. For any other, once a full check has finished on an earlier head of this ticket, it needs no new
one; when none has, this head needs it.

- Read the files that both sides changed, and run the targeted list plus the tests those files touch.
- A merge without a conflict can still undo the ticket: two people once changed one rule in opposite
  directions on one day. Look for each of the ticket's decisions (`done_when`, the owner's answers) in the
  merged text and code, not only for conflict marks.
- The `pass` names the new head and the earlier SHA that the full check ran on.

A conflict resolved in code or tests, or a fix that changes behavior beyond the merge, needs the full
check again; a conflict only in docs or the CHANGELOG does not. Where CI runs it, CI does so either way.

## Known failures on the base

Look first in the project's known-failures file, which the brief names: a base failure listed there is
proven, so nobody proves it again (a `load-dependent` entry proves nothing: run it alone again). Prove a new one once: run it on the base, and put the test name,
the base SHA and the failure line under `known_base_failures` in your `review-request`, so the
reviewer does not prove it again, and in your report, so the orchestrator adds it to the file. Never skip, delete or loosen such a test to get green. A tool missing on this machine is not a base
failure: tell the orchestrator at once.

## Long runs

A foreground command stops at about 10 minutes. Start a long suite in the background and wait for
its exit notification, not a sleep loop. Read the summary and the failures in its log, not the whole
log.
