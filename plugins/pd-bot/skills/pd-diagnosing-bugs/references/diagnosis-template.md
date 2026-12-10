# Diagnosis template

Copy to `specs/<slug>/diagnosis.md`. Replace each secret with `<REDACTED>`.

```markdown
# <slug> — Diagnosis

Loop: <the command> — red output:
<the redacted output of one real run, no pipe>

Repro: <the minimised input; name the elements you deleted>

Hypotheses:
- H1: <cause> — prediction: <what a probe shows when H1 is true>
- H2: <cause> — prediction: <...>

Probes:
- DEBUG-xxxx <probe> — tests: H<n> — result: <observed> — <supports | refutes>
<!-- Write the tag without brackets so the cleanup search does not match this file. -->

Confirmed: H<n>, with the probe that supports it

Seam: <where the red test goes> — catches: <the symptom>; misses: <what it cannot see>
<!-- With no valid seam: Seam: none — <reason> -->
```
