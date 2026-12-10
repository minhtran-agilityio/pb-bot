# Test scope

Used by `pd-work`, `pd-review` and `pd-finishing-a-development-branch`. Goal: every check that
can fail because of this change runs, and nothing else runs again for no reason. A full e2e suite
can take 20 minutes, a targeted one 30 seconds. On one ticket, a worker and a reviewer each ran
everything every round, and that cost hours (Gyre PS-import, 2026-12).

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

Write the list down with one reason for each item, such as `e2e/import.spec.ts: drives /import,
which this change rewrites`. Then the next session can check the list instead of rebuilding it.

## Full run, once per ticket

The full suite, full e2e included, runs once, on the head that goes to the PR:

- If CI runs it on the PR (`CLAUDE.md`, `## Run and test`, or the CI config), CI is that run.
  Nobody runs it locally.
- Otherwise the reviewer runs it on the head it is about to `pass`.

Run the full suite earlier only when the change touches shared ground, or when you cannot say
which tests cover a changed file. Shared ground means:
- dependencies or a lockfile;
- build, test or CI config;
- test helpers, fixtures or seed data;
- a schema or a migration;
- shared layout, routing, auth or global styles;
- a module most of the code imports.

Merging a moved base is not a reason for a full run. Run the targeted list again, plus the tests
of the files that conflicted or that the base changed under you.

## Known failures on the base

A test that fails on the base without this change is proven once: run it on the base, record the
test name, the base SHA and the failure line, and add it to your report under `known_base_failures`. Later rounds and the reviewer
cite that record and do not prove it again. Never skip, delete or loosen such a test to get green.

## Long runs

A foreground command stops at about 10 minutes. Start a long suite in the background and wait for
its exit notification, not a sleep loop. Keep the log file, and read its summary and its failures,
not the whole log.

## Report

For each command, give its scope (targeted or full), its result and how long it took. Say which run
was the full one (CI or the reviewer), and what was not run and why.
