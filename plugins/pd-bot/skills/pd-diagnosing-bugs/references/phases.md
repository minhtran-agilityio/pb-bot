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

**Minimising**: delete one input element (or half of a large input) at a time and rerun; simplify
remaining values; drop config, flags and env vars one at a time; use one worker unless the bug
needs more. Stop when every remaining element is needed.

**Hypotheses**: rank by likelihood, then by probe cost; spread them across input, state,
environment, dependency version and timing; include one about a recent change (`git log` near the
symptom); make each pair predict something different, or no probe can tell them apart.

**Probes**: log one value at a boundary, add a temporary assertion for the invariant a hypothesis
says breaks, or change one variable. Tag every log with one `[DEBUG-` plus four hex characters and
`]` tag for the whole diagnosis. A probe that refutes its hypothesis is a result; record it.
