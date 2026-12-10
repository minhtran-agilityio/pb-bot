---
name: pd-shape
description: "Grill and brainstorm with the owner, in one loop, until both share one understanding of a prototype, an idea or a ticket; then write a feature brief. Use after the owner finalizes a prototype, for a GRILL ticket, or when the approach is not clear."
argument-hint: "<prototype file | #issue | issue URL | file path | free text>"
allowed-tools: Read(./**), Read(~/.claude/plugins/cache/*/pd-bot/**), Grep(./**), Glob(./**), Edit(./specs/**), Agent, AskUserQuestion, Bash(gh issue view *)
---

# Shape: one understanding before any code

A prototype or a ticket does not show its rules, data, edge cases or scope, and code built on a
guess has to be rebuilt. Find what is missing and settle it with the owner.
Act on nothing until the owner confirms the brief. The caller names `Mode: interactive` (default) or `Mode: auto`.

## Find the open decisions

Read what exists first: `docs/solutions/INDEX.md` (a solved problem can settle a decision), the
prototype or `gh issue view <n> --comments`, and the code involved. Look up facts yourself; ask the
owner only for decisions. For a prototype, `references/prototype-topics.md` lists what a prototype
cannot show. Order the decisions so each is asked after the ones it depends on. When the request
spans parts that share no files or data, shape them as separate designs. When it is too large for
one session, name which scope items each decision blocks, so `pd-tickets` can order the work.

Keep a short glossary in the brief as terms come up: each domain word in the owner's meaning, and
the code's name for it when that differs. Workers and reviewers then use the owner's words, and
a misread term surfaces before code.

## Ask

Question format: `references/questions.md`. For the few big decisions (hard to reverse, or low
confidence) and for each choice between approaches, the owner answers first, so the owner can
explain and defend the result: `references/owner-first.md`. A question still unanswered after two
rounds: record the recommended answer with `needs_review: true`.

When a decision meets all 3 conditions in `references/adr.md` (repo-wide, hard to reverse, real
options), ask: "Make this an ADR?" Each yes follows that file. Every other decision stays in the
brief. Git, `gh issue comment` and `gh pr create` each show the owner a permission
prompt.
<!-- pd-bot:owner-approves git; gh issue comment; gh pr create -->

## Output

- `specs/<slug>/brief.md` from `references/brief-template.md` (local scratch). Ask:
  "Does this brief say what you mean?" Revise until the owner says yes; that yes ends the skill.
- When the design is more than trivial, `specs/<slug>/design.md` from
  `references/design-template.md`.
- For a ticket: post the decisions as one "Confirmed decisions" comment
  (`gh issue comment <n> --body-file <file>`) after showing the owner its text, and update
  `specs/<slug>/intent.md` and `decision.md`.
- A prototype or idea goes on to `/pd-bot:pd-tickets specs/<slug>/brief.md`.

## Auto mode

`Mode: auto` (the caller cannot answer): `references/auto-mode.md`. A prototype needs an owner: in
auto mode, stop and say so.
