# Solutions Knowledge Base

Lessons: non-obvious patterns, bug fixes and failed approaches. Decisions live in `docs/adr/`, the
one store for them. Written by `/pd-bot:pd-compound`; read by `xia2`, `shape`, `compound` and whoever plans.

```
docs/solutions/
├── README.md              # this file
├── INDEX.md               # one line per entry
├── critical-patterns.md   # always-read high-value patterns
└── <category>/<slug>.md   # one lesson; category = domain (db, auth, api, async, testing, infra, …)
```

Pick the smallest set of categories that covers the domain.

## Front-Matter Schema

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

`INDEX.md`, `critical-patterns.md` and `README.md` are exempt. Before finishing, check by reading:
`INDEX.md` names every other solution file, and each has `applicable_when` and `confirmed_at`.

## Body Sections (by `problem_type`)

| Type | Required sections |
|---|---|
| `bug` | Problem, Root Cause, Fix, Regression Test |
| `knowledge` | Applicable When, Pattern, How to Use |
| `failure` | Applicable When, Symptom, Wrong Approach, Why It Failed, Correct Approach, Guardrail |

## Confidence Decay

- `high` — verified recently (<30 days)
- `medium` — 1+ month old, or inferred
- `low` — >3 months old or uncertain — treat as hypothesis; verify before acting

On re-verification, update `confirmed_at` to today and bump confidence.

## INDEX-First Lookup

Consumers read `INDEX.md` first, then at most 3 matching entries. `critical-patterns.md` is always read.
