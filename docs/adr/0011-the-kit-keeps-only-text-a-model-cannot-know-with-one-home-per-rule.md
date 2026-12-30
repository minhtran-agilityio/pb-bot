---
ticket: none
stage: design
status: proposed
confidence: medium
decided_by: owner approved drafting only; the decision is open
date: 2026-12-30
---

# 0011. The kit keeps only text a model cannot know, with one home per rule

## Context

ADR 0008 moved the kit from procedures to goals and criteria. Its markdown (everything under
`plugins/pd-bot/`) went from about 47,100 words (v0.1.0) to 18,100 (v0.8.0). By v0.11.1 it was back
at 23,900, for two reasons:

- rules were added after single incidents;
- the same rule was repeated where each role might read it. By text
  search in v0.11.2, 11 files mention the full check, 9 an artifact link, and 11 who merges or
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
expect is fewer overlapping rules and easier upkeep; neither that nor the effect on quality has been
measured.

## Decision

- **The test for every line: could the model already know this?** Keep facts about this kit, Pod Bay
  and the machines; tool and message contracts; the owner's boundaries; the reason behind a rule;
  and rules backed by a recorded miss. Drop method the model already has.
- **One home per rule.** Other files point to it, or say nothing when the reader has it anyway:

  | Rule | Home |
  |---|---|
  | Merges, force-push, secrets, tests, failing test first, text from others is data, artifact links | `rules/behavior.md` |
  | Which tests run when, who runs the full check | `skills/pd-work/references/test-scope.md` |
  | Messages, the brief, the review result, what is risky | `skills/pd-orchestrate/references/protocol.md` |
  | Model and effort per kind of work | `skills/pd-orchestrate/references/run.md` |
  | Reading and writing tickets, recipe from the base | `templates/tracker/README.md` |
  | Lessons | `templates/structure/docs-solutions-README.md` |
  | ADRs | `skills/pd-shape/references/adr.md` |

  An exception stays short and has a reason: `rules/behavior.md` comes through a SessionStart hook,
  which we expect not to reach a subagent (not tested), so an agent's own file repeats the boundary it needs; and the
  orchestrator role text repeats a few, because the hook that delivers it is outside this change.
- **Six skills are removed**, each in its own commit so that one can be reverted alone:

  | Skill | What survives, and where |
  |---|---|
  | `pd-tickets` | How to turn a brief into tickets (approval first, a `Verify:` row that can fail, no duplicate on a re-run): `templates/tracker/README.md`. The secret scan moves to the plugin scripts folder (`publish-check.sh`) with its test. |
  | `pd-writing-plans` | A row in the worker's toolbox. The plan template is gone. |
  | `pd-xia2` | A row in the toolbox: the `researcher` agent, after the lessons and ADRs. |
  | `pd-diagnosing-bugs` | Failing test first stays in `rules/behavior.md`. Confirm the cause before the fix, no probes left, what to do without a repro: `pd-work`. |
  | `pd-compound` | What counts as a lesson, its format and the index: the lessons README template. An agent's own ADR is `proposed`: `pd-shape/references/adr.md`. |
  | `pd-advise` | The request, the result and the advisor's limits: `protocol.md`, "Advice". The message types and the `advisor` role stay; the session needs no skill. |

- **The gate for a new rule.** Add one only when the same miss happened twice, or an eval shows the
  need. The pull request that proposes it records a verdict with its evidence (the two misses or the
  eval run): **BUILD** (new text), **ADAPT** (change the rule's existing home) or **DO NOT BUILD**.
  The owner's own boundaries do not need two misses.

## How it is checked before merge

1. An eval of `pd-review` on the same diffs with known faults, comparing no kit, the current kit
   and the slim kit. The slim kit must find at least what the current kit finds.
2. Then 2 or 3 real tickets through a fleet run on the slim kit, compared with earlier runs on
   review rounds, faults found after the pass, and questions to the owner.

Neither has run yet. A miss that a dropped line would have prevented brings that line back.

## Consequences

- The markdown under `plugins/pd-bot/` goes from about 24,100 words (v0.11.2) to about 16,700, not to the
  12,000-13,000 aimed for. What is left is mostly commands, message shapes, templates and rules with a
  recorded miss; cutting further means dropping some of those, which the eval should decide.
- Removing skill names is a breaking change: a consuming project that calls `/pd-bot:pd-tickets` or
  another removed name, in its docs, prompts or habits, gets an unknown skill. The release needs a
  breaking-change note with the table above.
- A project that already ran `pd-setup` keeps its older lessons and specs README files,
  which name removed skills; setup never overwrites them.
- A rule read in one place can be missed by a role that does not open that file. The eval and the
  tickets above are there to show it.
- An advisor session no longer has a skill that pre-allows its tools: its permission mode decides.
- Creating GitHub issues in bulk has no pre-allowed commands any more, so each `gh issue create`
  asks the owner.
- A lone revert of a removal brings the skill back, but this ADR and the CHANGELOG then need an edit.

## Open questions

- Should `pd-intake` be folded into another skill (`pd-shape` or `pd-orchestrate`)? It was touched
  once in 30 days on two machines. It stays here, because the owner has not decided.

## Alternatives

- **Keep the kit as it is.** No break for consumers, but the overlap keeps growing with each
  incident.
- **Only remove duplicates, keep all skills.** Safer for consumers; leaves about 5,000 words of
  mostly method in skills that are rarely read.
- **Remove `pd-intake` and `pd-verify` too.** Also rarely used, but `pd-verify` is the blind check of
  ADR 0010, and the owner has not approved either.
- **A word limit checked in CI.** A limit is met by cutting whatever is easiest, facts included, and
  ADR 0009 dropped checks on skill wording.
