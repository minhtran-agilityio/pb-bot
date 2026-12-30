# Solutions Knowledge Base

Lessons: non-obvious patterns, bug fixes and failed approaches, one per file in `docs/solutions/<category>/<slug>.md`
(category = domain: db, auth, api, async, testing, infra, …). Decisions live in `docs/adr/`.

**Reading.** `INDEX.md` (one line per entry) and `critical-patterns.md` first, then at most 3 matching entries.

**Writing.**

- Only a learning that will recur: a bug with a confirmed cause and fix, a pattern, or a failed approach. Not a one-off
  fact, a preference already in `CLAUDE.md`, or what the code makes obvious. When nothing qualifies, write nothing.
- Search `docs/solutions/` and `docs/adr/` first. When a record covers the same learning, update it, add a
  `**Recurred:** <date>` line and promote it into `critical-patterns.md`. A new rule is the owner's decision: propose it
  in your report.
- Add or update its line in `INDEX.md`, and list each file you wrote in your report with why it will recur.

Every file begins with:

```yaml
---
problem_type: bug | knowledge | failure
module: <area of codebase>
tags: [<keyword>, <keyword>]
severity: critical | standard
applicable_when: <required; one sentence: when a future agent should apply this>
affects: [<file-path>, <file-path>]
supersedes: <slug-of-older-entry>   # optional
confidence: high | medium | low
confirmed_at: YYYY-MM-DD
---
```

| Type | Required sections |
|---|---|
| `bug` | Problem, Root Cause, Fix, Regression Test |
| `knowledge` | Applicable When, Pattern, How to Use |
| `failure` | Applicable When, Symptom, Wrong Approach, Why It Failed, Correct Approach, Guardrail (`existing:` or `proposed:`, with its path) |

Confidence decays: `high` is verified in the last 30 days, `medium` is older or inferred, `low` is over 3 months old or
uncertain (verify it before you act). On re-verification set `confirmed_at` to today.
