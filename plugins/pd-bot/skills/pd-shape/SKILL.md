---
name: pd-shape
description: "Grill and brainstorm with the owner, in one loop, until both share one understanding of a prototype, a prototype slice, an idea or a ticket; then write a feature brief. Slice mode (a prototype plus one part, such as the sidebar) ends on an owner-confirmed behavior table. Use after the owner finalizes a prototype, to build one part of a prototype, for a GRILL ticket, or when the approach is not clear."
argument-hint: "<prototype file or artifact link [slice <part>] | ticket id | file path | free text>"
allowed-tools: Read(./**), Read(~/.claude/plugins/cache/*/pd-bot/**), Grep(./**), Glob(./**), Edit(./specs/**), Agent, AskUserQuestion
---

# Shape: one understanding before any code

A prototype or a ticket does not show its rules, data, edge cases or scope, and code built on a guess
has to be rebuilt. Find what is missing and settle it with the owner. Act on nothing until the owner
confirms the brief. The caller names `Mode: interactive` (default) or `Mode: auto`.

## Find the open decisions

Read what exists first: `docs/solutions/INDEX.md` (a solved problem can settle a decision), the
prototype or the ticket (with the project's tracker recipe, `.claude/pd-bot/tracker.md`; contract in
`${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`), and the code involved. Look up facts yourself; ask
the owner only for decisions, each after the ones it depends on. A prototype does not show who it is for
and what success is, business rules, errors and empty states, where data comes from and when it is
deleted, permissions, speed and devices, what is out of scope, or what comes first.

When the request spans parts that share no files or data, shape them as separate designs. When it is too
large for one session, name which scope items each decision blocks, so the work can be ordered.

Before you compare approaches:

- State the user's problem (not the feature asked for), which limits are real and which are habit, and
  the smallest change that solves it; that change is one of the approaches.
- State the belief that would make the asked-for solution right, and name another explanation of the
  problem that predicts different evidence.
- Find the smallest test that could change the decision, and match that effort to how hard the choice is
  to reverse.

Keep a short glossary in the brief: each domain word in the owner's meaning, and the code's name for it
when that differs, so a misread term surfaces before code.

## Slice mode

The owner names a prototype (a file or an artifact link) and one part of it. The goal is one behavior
table, B1..Bn, that the owner confirms before any code, because the tests, the blind browser check
(`pd-bot:pd-verify`) and the PR all run from it (ADR 0010). If the table is wrong, everything after it is
wrong and still green, so the confirmation must be a real read, not a stamp. How: `references/slice.md`.

## Ask

Question format: `references/questions.md`. For the few big decisions and for each choice between
approaches, the owner answers first: `references/owner-first.md`. A question still unanswered after two
rounds: record the recommended answer with `needs_review: true`.

When a decision meets all 3 conditions in `references/adr.md` (repo-wide, hard to reverse, real options),
ask: "Make this an ADR?" Each yes follows that file. Every other decision stays in the brief.
<!-- pd-bot:owner-approves git; tracker recipe comment and create; gh pr create -->

## Output

- `specs/<slug>/brief.md` from `references/brief-template.md` (local scratch). Ask: "Does this brief say
  what you mean?" Revise until the owner says yes; that yes ends the skill. In slice mode the question is
  about the behavior table.
- When the design is more than trivial, `specs/<slug>/design.md` from
  `${CLAUDE_PLUGIN_ROOT}/templates/specs/design.md`.
- For a ticket: post the decisions as one "Confirmed decisions" comment with the recipe's `Comment` line
  after showing the owner its text (without a recipe, give the owner the text to paste), and update
  `specs/<slug>/intent.md` and `decision.md`.
- A slice skips tickets and intake: a worker (`pd-bot:pd-work`) gets the brief.

A prototype or idea too large for one ticket becomes several: `${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`, "Tickets from a brief".

## Auto mode

A prototype or a slice needs an owner: stop and say so. Otherwise do not ask: return each recommended
answer in `decisions[]`, (`{title, context, options, decision, why, consequences, how_to_reverse, confidence, needs_review}`), and
`needs_advisor: true` with the question when you are blocked or unsure. Set
`needs_review: true` only for a question the owner left unanswered, unless the caller says otherwise. At
depth M and L write `design.md`; a design that is also an ADR goes in `decisions[]` with `stage: design`.
Write no ADR file and no comment unless the caller asks.
