# The full check, for the one who runs it

`test-scope.md` says who that is. A reviewer runs it when no finding is open and the targeted tests passed, on the head
it is about to pass:

`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-heavy.sh -- <full command>` (with the real path)

Heavy runs on one machine then take turns: two at once overload it, and tests fail that pass alone. `fleet-usage.sh`
counts a heavy run only by that call or by a `run-tests.sh`. Exit 75 (no turn came), a timeout or a stopped run is no run.

**Red.** Rerun only the failed tests, each alone, on the same head. One that fails again is the change's, or the base's
(the known-failures file decides). One that passes alone is never silently green: a `pass` must name each such test with
its evidence, and the orchestrator adds it to that file as `load-dependent`. No test is skipped or loosened.

**A later head** runs only what the new commits touched and every test that failed. The full check runs again only when:

- a fix went beyond the findings or failures;
- a merge of the base conflicted in code or tests (not only docs or the CHANGELOG);
- for a feature, another ticket that changed code or tests landed after it.

A `pass` names its head and the SHA the full check ran on.
