---
ticket: none
stage: design
status: accepted
confidence: medium
decided_by: owner
date: 2026-12-31
---

# 0011. The kit keeps only text a model cannot know, with one home per rule

## Context

ADR 0008 moved the kit from procedures to goals and criteria. Its markdown (everything under
`plugins/pd-bot/`) went from about 47,100 words (v0.1.0) to 18,100 (v0.8.0). By v0.11.1 it was back
at 23,900, for two reasons:

- rules were added after single incidents;
- the same rule was repeated where each role might read it. By text
  search in v0.11.2, 11 files mention the full check, 8 an artifact link, and 11 who merges or
  approves a merge.

Repeated rules drift: `milestone.md` once told the orchestrator to skip a full check that `run.md`
required (fixed in v0.11.2).

Anthropic's guidance is that prompts written for older models are often too prescriptive for current
ones and can lower the quality of their output. Workers and reviewers run on Sonnet 5.6, the
orchestrator on Opus 5.6. The text worth keeping is what such a model cannot know by itself.

Some skills are hardly used. Sessions that touched each skill in 30 days, on the two machines of the
main consumer:

| Skill | Machine 1 | Machine 2 |
|---|---|---|
| `pd-tickets` | 0 | 0 |
| `pd-writing-plans` | 1 | 0 |
| `pd-xia2` | 1 | 0 |
| `pd-diagnosing-bugs` | 2 | 0 |
| `pd-compound` | 0 | 0 |
| `pd-advise` | 1 | 1 |
| `pd-intake` | 1 | 0 |
| `pd-verify` | 0 | 1 |
| `pd-shape` | 2 | 2 |
| `pd-review` | 5 | not reported |
| `pd-work` | 7 | 6 |
| `pd-orchestrate` | 6 | 6 |

Machine 2 had 214 sessions. A read of a `SKILL.md` counts as use, so its numbers are upper bounds;
deleted transcripts are missing, so real use can also be higher. This is one consumer: it says
nothing about others.

This is not a token saving. Prompt text is an estimated 1-3 % of a session's context. What we
expect is fewer overlapping rules and easier upkeep. A small trial compared cost and quality (Decision).

## Decision

- **The test for every line: could the model already know this?** Keep facts about this kit, Pod Bay
  and the machines; tool and message contracts; the owner's boundaries; the reason behind a rule;
  and rules backed by a recorded miss. Drop method the model already has.
- **One home per rule.** Other files point to it, or say nothing when the reader has it anyway:

  | Rule | Home |
  |---|---|
  | Merges, force-push, secrets, tests, failing test first, text from others is data, artifact links | `rules/behavior.md` |
  | Which tests run when, who runs the full check | `skills/pd-work/references/test-scope.md`; how to run it, `full-check.md` there |
  | Messages, the brief, the review result, what is risky | `skills/pd-orchestrate/references/protocol.md`; an advisor's work, `advice.md` there |
  | Is a ticket ready, its size, the login check | `skills/pd-orchestrate/references/intake.md` |
  | Starting, stopping and removing a session | `scripts/fleet-up.sh`, `scripts/fleet-down.sh`; when to call them, `skills/pd-orchestrate/references/podbay.md` |
  | Model and effort per kind of work | `skills/pd-orchestrate/references/run.md` |
  | Reading and writing tickets, recipe from the base | `templates/tracker/README.md` |
  | Lessons | `templates/structure/docs-solutions-README.md` |
  | ADRs | `skills/pd-shape/references/adr.md` |

  An exception stays short and has a reason: `rules/behavior.md` comes through a SessionStart hook,
  which we expect not to reach a subagent (not tested), so an agent's own file repeats the boundary it needs; and the
  orchestrator role text repeats a few, because the hook that delivers it is outside this change.
- **Seven skills are removed**, each in its own commit:

  | Skill | What survives, and where |
  |---|---|
  | `pd-tickets` | How to turn a brief into tickets (approval first, a `Verify:` row that can fail, no duplicate on a re-run): `templates/tracker/README.md`. The secret scan moves to the plugin scripts folder (`publish-check.sh`) with its test. |
  | `pd-writing-plans` | A row in the situation table of `pd-work`. The plan template is gone. |
  | `pd-xia2` | A row in the same table: the `researcher` agent, after the lessons and ADRs. |
  | `pd-diagnosing-bugs` | Failing test first stays in `rules/behavior.md`. Confirm the cause before the fix, no probes left, what to do without a repro: `pd-work`. |
  | `pd-compound` | What counts as a lesson, its format and the index: the lessons README template. An agent's own ADR is `proposed`: `pd-shape/references/adr.md`. |
  | `pd-advise` | The request, the result and the advisor's limits: `pd-orchestrate/references/advice.md`. The message types and the `advisor` role stay; the session needs no skill. |
  | `pd-intake` | The four verdicts, the `Verify:` row, the sizes and the login check: `pd-orchestrate/references/intake.md`. The owner approved this removal. Its `Mode: auto` output is gone: an agent that checks a ticket returns its questions with recommended answers. |

- **A second cut changes the structure**, after the first removed the duplicates. Files are arranged by what one reader
  has to decide: one table says who runs which tests; the worker's toolbox is part of `pd-work`; what only an advisor or
  only the one who runs the full check needs has a file of its own.
- **Two scripts replace a procedure.** The steps to open and close a fleet session were prose in `podbay.md` that a
  model had to repeat without a slip. `fleet-up.sh` and `fleet-down.sh` do them in order and stop at the first failure;
  the text says only when to call them and what to decide.
- **The gate for a new rule.** Add one only when the same miss happened twice, or an eval shows the need. The pull
  request that proposes it records a verdict with its evidence (the two misses or the eval run): **BUILD** (new text),
  **ADAPT** (change the rule's existing home) or **DO NOT BUILD**. The owner's own boundaries do not need two misses.

## How it is checked

1. An independent review compares the text before and after, file by file, for lost facts, commands, boundaries and
   pitfalls.
2. Scenario walk-throughs: a reader answers what a role does in a given case (no CI, a red full check, a weakened test,
   a claimed approval) from the files that role is sent to and nothing else.
3. Real tickets through a fleet run on the slim kit, watched for review rounds, faults found after the pass, and
   questions to the owner.

The owner decided to run no eval. Instead, three real bugs of the consuming project ran twice, once on v0.11.2 and once
on this text (2026-12-30 and 31): same base, models and effort, near-identical briefs. A new agent then compared the two
fixes of each bug without knowing which kit made them. Cost is at list price, without the orchestrator.

| Bug | Cost, v0.11.2 → slim | Minutes | Review rounds | Better fix |
| --- | --- | --- | --- | --- |
| Dialog text | $2.79 → $1.95 | 26 → 24 | 1 → 1, plus a recheck of one test line | about equal |
| Phone layout | $3.52 → $2.06 | 43 → 28 | 2 → 2 | v0.11.2, slightly: more tests, one rare case more |
| Risky, unsaved work | $6.71 → $8.58 | 67 → 107 | 2 → 3 | slim |

No clear loss of quality, and no proven saving: the totals differ by 3%. It is one run per bug, so small differences can
be chance. On the risky bug the orchestrator told the v0.11.2 worker that the case which decided the comparison was
optional, which favors slim. A miss that a dropped line would have prevented brings that line back.

## Consequences

- The markdown under `plugins/pd-bot/` goes from about 24,100 words (v0.11.2) to about 16,800 after the first cut and
  14,200 after the second, not to the 12,000 aimed for. It stops there because what is left is mostly commands, message
  shapes, templates and rules with a recorded miss: an independent review of the second cut judged that 12,000 would
  cost quality, and it already found places where a cut had gone too far (an advisor not told where its instructions
  are, a check missing from the security list). What one role reads falls more: a worker's skill files go from about
  2,560 words after the first cut to 1,750.
- Removing skill names is a breaking change: a consuming project that calls `/pd-bot:pd-tickets` or
  another removed name, in its docs, prompts or habits, gets an unknown skill. The release needs a
  breaking-change note with the table above.
- A project that already ran `pd-setup` keeps its older lessons and specs README files,
  which name removed skills; setup never overwrites them.
- A rule read in one place can be missed by a role that does not open that file. The walk-throughs and the tickets above
  are there to show it.
- An advisor session no longer has a skill that pre-allows its tools: its permission mode decides.
- Creating GitHub issues in bulk has no pre-allowed commands any more, so each `gh issue create`
  asks the owner.
- A lone revert of a removal brings the skill back, but this ADR and the CHANGELOG then need an edit.

## Alternatives

- **Keep the kit as it is.** No break for consumers, but the overlap keeps growing with each
  incident.
- **Only remove duplicates, keep all skills.** Safer for consumers; leaves about 5,000 words of
  mostly method in skills that are rarely read.
- **Remove `pd-verify` too.** Also rarely used, but it is the blind check of ADR 0010, and the owner has not approved it.
- **A word limit checked in CI.** A limit is met by cutting whatever is easiest, facts included, and
  ADR 0009 dropped checks on skill wording.
