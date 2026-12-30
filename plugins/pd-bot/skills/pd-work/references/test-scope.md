# Who runs which tests, and when

Every check this change can break runs, and nothing runs again without a reason: on one ticket worker and reviewer
each ran everything every round, and that cost hours.

| When | What | Who |
|---|---|---|
| Every round | Targeted run | the worker, then the reviewer on the same head |
| PR into `main` or a base that is not `feat/*`, once, last | Full check | CI, when its config runs the full suite on a PR into that base; else the reviewer, also for a part CI leaves out (say e2e) |
| PR into `feat/*` | No full check | targeted run, plus CI where it runs on that PR |
| The tip of `feat/*` that goes to `main`, once, last | Full check | CI on the feature PR; else the whole-feature reviewer, or, with a single ticket on the branch, that ticket's reviewer, when the orchestrator asks |
| PR into `main` with no reviewer, not covered by CI | Full check | the finishing session, on the head it pushes |

The full check is the full suite, full e2e included: no code reaches `main` without it. A fleet worker never runs it, CI
or no CI. The brief's `tests` line names who does; when it does not, the reviewer reads the CI config. If it is yours,
read `full-check.md`.

## Targeted run

From `git diff --name-only <base>...HEAD` (in a later round `<last checked SHA>..HEAD`): the `done_when` commands, the
tests of the changed modules, lint and types for the changed files, and the e2e specs that use what changed. Grep the e2e
folder for the route, component and API path: `playwright test --only-changed=<base>` misses a spec that reaches changed
server code over HTTP. Do not repeat a test when no file changed since it passed.

Widen it to all that depends on the change when it touches shared ground: dependencies, build, test or CI config, test
helpers or seed data, a schema or migration, shared layout, routing, auth or global styles, a module most code imports.

**A head that only merges the base in** gets the targeted list plus the tests of the files both sides changed; a full
check that already finished runs again only when the merge conflicted in code or tests. A merge without a conflict can
still undo the ticket (two people once changed one rule in opposite directions on one day): look for each of its
decisions, the `done_when` and the owner's answers, in the merged code.

**Failing on the base too.** A failure in the project's known-failures file is proven, except a `load-dependent` one,
which you run alone again. Prove a new one once, on the base, and send its test name, base SHA and failure line as
`known_base_failures`. A tool missing on this machine is no base failure: tell the orchestrator at once.

A foreground command stops at about 10 minutes: run a long suite in the background, then read its summary and failures.
