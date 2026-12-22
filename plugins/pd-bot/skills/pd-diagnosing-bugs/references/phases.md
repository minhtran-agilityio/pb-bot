# Diagnosing bugs — techniques

Part of `pd-diagnosing-bugs`. Menus, not checklists.

**Feedback loops**, roughly in order of preference: an existing or new failing test; a command
with fixed input; one HTTP request to a local service; a replay of a captured input or log; a
throwaway harness outside the source tree; a headless browser script; a repeat loop for an
intermittent failure (the failure rate is the red signal); `git bisect run` from a known-good
commit; a differential run against a known-good version; and, only when a human must act,
`hitl-loop.template.sh` from this skill's `scripts` folder. Make the loop deterministic before you
trust it: fix seeds and the clock, drop network calls the bug does not need, and run it three times
for the same result.

**Narrowing**: minimise by halves or one element, config flag or env var at a time, with one worker unless the bug
needs more; rank hypotheses by likelihood, then probe cost, and spread them across input,
state, environment, dependency version and timing, with one about a recent change. One `[DEBUG-` plus
four hex and `]` tag serves the whole diagnosis; record a probe that refutes its hypothesis.
