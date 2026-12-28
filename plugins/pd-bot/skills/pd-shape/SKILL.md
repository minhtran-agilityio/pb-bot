---
name: pd-shape
description: "Grill and brainstorm with the owner, in one loop, until both share one understanding of a prototype, a prototype slice, an idea or a ticket; then write a feature brief. Slice mode (a prototype plus one part, such as the sidebar) ends on an owner-confirmed behavior table. Use after the owner finalizes a prototype, to build one part of a prototype, for a GRILL ticket, or when the approach is not clear."
argument-hint: "<prototype file or artifact link [slice <part>] | ticket id | file path | free text>"
allowed-tools: Read(./**), Read(~/.claude/plugins/cache/*/pd-bot/**), Grep(./**), Glob(./**), Edit(./specs/**), Agent, AskUserQuestion
---

# Shape: one understanding before any code

A prototype or a ticket does not show its rules, data, edge cases or scope, and code built on a
guess has to be rebuilt. Find what is missing and settle it with the owner.
Act on nothing until the owner confirms the brief. The caller names `Mode: interactive` (default) or `Mode: auto`.

## Find the open decisions

Read what exists first: `docs/solutions/INDEX.md` (a solved problem can settle a decision), the
prototype or the ticket, and the code involved. Read a ticket with the project's tracker recipe
(`.claude/pd-bot/tracker.md`; contract in `${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`), or
ask the owner to paste it when the project has none. Look up facts yourself; ask the
owner only for decisions. For a prototype, `references/prototype-topics.md` lists what a prototype
cannot show. Order the decisions so each is asked after the ones it depends on. When the request
spans parts that share no files or data, shape them as separate designs. When it is too large for
one session, name which scope items each decision blocks, so `pd-tickets` can order the work.

Before you compare approaches, settle three things with the owner: the user's problem, apart from the
feature they asked for; which limits are real and which are only how it is done today; and the
smallest change that solves the problem. That change is one of the options. A slice skips this: its
prototype already settled it.

Keep a short glossary in the brief as terms come up: each domain word in the owner's meaning, and
the code's name for it when that differs. Workers and reviewers then use the owner's words, and
a misread term surfaces before code.

## Slice mode

The owner names a prototype (a file or an artifact link) and one part of it. The goal is one
behavior table, B1..Bn, that the owner confirms before any code, because the tests, the blind
browser check (`pd-bot:pd-verify`) and the PR all run from it and cannot drift from each other
(ADR 0010). If the table is wrong, everything after it is wrong and still green, so the owner's
confirmation must be a real read, not a stamp. How: `references/slice.md`.

## Ask

Question format: `references/questions.md`. For the few big decisions (hard to reverse, or low
confidence) and for each choice between approaches, the owner answers first, so the owner can
explain and defend the result: `references/owner-first.md`. A question still unanswered after two
rounds: record the recommended answer with `needs_review: true`.

When a decision meets all 3 conditions in `references/adr.md` (repo-wide, hard to reverse, real
options), ask: "Make this an ADR?" Each yes follows that file. Every other decision stays in the
brief. Git, a tracker write and `gh pr create` each show the owner a permission
prompt.
<!-- pd-bot:owner-approves git; tracker recipe comment and create; gh pr create -->

## Output

- `specs/<slug>/brief.md` from `references/brief-template.md` (local scratch). Ask:
  "Does this brief say what you mean?" Revise until the owner says yes; that yes ends the skill.
  In slice mode the question is about the behavior table, and the brief carries it.
- When the design is more than trivial, `specs/<slug>/design.md` from
  `${CLAUDE_PLUGIN_ROOT}/templates/specs/design.md` (drop a field that has nothing to say).
- For a ticket: post the decisions as one "Confirmed decisions" comment with the recipe's
  `Comment` line after showing the owner its text, and update `specs/<slug>/intent.md` and
  `decision.md`. Without a recipe, give the owner the text to paste.
- A prototype or idea goes on to `/pd-bot:pd-tickets specs/<slug>/brief.md` when the project's
  tickets are GitHub issues; a slice skips `pd-tickets` and intake and goes to a worker
  (`pd-bot:pd-work`) with the brief.

## Auto mode

`Mode: auto` (the caller cannot answer): `references/auto-mode.md`. A prototype or a slice needs an
owner: in auto mode, stop and say so.
