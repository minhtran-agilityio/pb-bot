---
name: pd-decision-record
description: Record decisions a model makes on its own during an autonomous run, so the owner can see and reverse them. Agents return `decisions[]`; `write_adrs.py` lists them all in the PR and writes `docs/adr/NNNN-*.md` only for decisions with real impact and a real trade-off (`adr: true`). Use when work decides something without asking a human.
allowed-tools: Read, Write, Bash, Skill
---

# Decision Record

The owner did not see these decisions being made. Recording them lets the owner find, question
and reverse them; writing a file for every small choice would bury the ones that matter.

## Which kind

| Situation | Record as |
|---|---|
| Reversible and inside the ticket | `adr: false`, `needs_review: false` (PR table only) |
| Restates an owner-confirmed answer | `owner_confirmed: true` |
| Changes harness behavior, a data or config contract, or how users work, and had at least two viable options | `adr: true` (the only kind that gets a file) |
| Affects another ticket, a public contract, stored data, security or cost, or is costly to reverse | take the safer option; `needs_review: true` |
| Contradicts a confirmed answer, or is dangerous | do not do that part; `needs_review: true` |
| A scope note (title starts `Boundary: `) or a `UAT not run` event | `needs_review: true`, never a file |

## What an item holds

`ticket`, `stage`, `title` (the decision, not the topic), `context`, `options` (including the
rejected ones and why), `decision`, `why` (the evidence), `consequences`, `how_to_reverse` (exact
steps), `confidence` (`low` for a guess), `needs_review`, `adr`, and optionally `owner_confirmed`.
Each also goes in `specs/<slug>/decision.md`. Agents return items; they do not write ADR files.

## Writing them

`write_adrs.py` merges duplicates (the item with the highest `confidence` wins; `adr` wins over
`owner_confirmed`), writes a file only for an `adr: true` item with two real
options from an early stage (`intake`, `grilling`, `intent`, `research`, `design`, `plan`,
`plan-review`), skips one already recorded, and renders the PR table. A later or stageless
`adr: true` item gets no file and is forced to `needs_review`, because the code already depends on it.

1. Save the run's decisions as `{"run": "<slug>", "decisions": [...]}`, each with `decided_by`.
2. `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/write_adrs.py --input <file> [--dry-run] [--table-out <file>]`
   (exit 2: bad input).
3. Commit the new `docs/adr/` files to the PR branch.
4. `write_adrs.py --render-section <written.json>`; put its output and the table in the PR body as
   `## Decisions`. Each `needs_review` item goes under `## Needs your decision`.
