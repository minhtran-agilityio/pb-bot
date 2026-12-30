# Solutions Knowledge Base

Lessons: non-obvious patterns, bug fixes and failed approaches. Decisions live in `docs/adr/`, the
one store for them.

```
docs/solutions/
├── README.md              # this file
├── INDEX.md               # one line per entry
├── critical-patterns.md   # always-read high-value patterns
└── <category>/<slug>.md   # one lesson; category = domain (db, auth, api, async, testing, infra, …)
```

## Reading

Read `INDEX.md` and `critical-patterns.md` first, then at most 3 matching entries.

## Writing

- **What counts**: only a learning that will recur: a bug with a confirmed cause and fix, a pattern, or a
  failed approach. Not a one-off fact, a preference already in `CLAUDE.md`, or what the code makes obvious.
  When nothing qualifies, write nothing.
- **Search first** in `docs/solutions/` and `docs/adr/`. When a record covers the same learning, update it, add
  a `**Recurred:** <date>` line and promote it into `critical-patterns.md`. A new rule is the owner's decision:
  propose it in your report.
- **Then** add or update its line in `INDEX.md`, which names every solution file, and list each file you wrote
  in your report with why it will recur.

Every solution file begins with:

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

Confidence decays: `high` is verified in the last 30 days, `medium` is older or inferred, `low` is over 3 months
old or uncertain (a hypothesis: verify it before you act). On re-verification set `confirmed_at` to today.
