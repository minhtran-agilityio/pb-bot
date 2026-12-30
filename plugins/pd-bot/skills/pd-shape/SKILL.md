---
name: pd-shape
description: "Grill and brainstorm with the owner, in one loop, until both share one understanding of a prototype, a prototype slice, an idea or a ticket; then write a feature brief. Slice mode (a prototype plus one part, such as the sidebar) ends on an owner-confirmed behavior table. Use after the owner finalizes a prototype, to build one part of a prototype, for a GRILL ticket, or when the approach is not clear."
argument-hint: "<prototype file or artifact link [slice <part>] | ticket id | file path | free text>"
allowed-tools: Read(./**), Read(~/.claude/plugins/cache/*/pd-bot/**), Grep(./**), Glob(./**), Edit(./specs/**), Agent, AskUserQuestion
---

# Shape: one understanding before any code

Code built on a guess has to be rebuilt: find what the prototype or the ticket leaves open and settle it with the owner.
Act on nothing until the owner confirms the brief. The caller names `Mode: interactive` (default) or `Mode: auto`. For
one part of a prototype, read `references/slice.md`.

## Find the open decisions

Read what exists first: `docs/solutions/INDEX.md` (a solved problem can settle a decision), the prototype or the ticket
(tracker recipe, `.claude/pd-bot/tracker.md`), and the code involved. Look up facts yourself; ask the owner only for
decisions, each after the ones it depends on. A prototype does not show users and success, business rules, errors and
empty states, where data comes from and when it is deleted, permissions, speed and devices, what is out of scope, or
what comes first.

Parts that share no files or data are separate designs. When the request is too large for one session, name which scope
items each decision blocks; several tickets come from it as `${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`,
"Tickets from a brief", says.

Before you compare approaches, state:

- the user's problem (not the feature asked for), which limits are real and which are habit, and the smallest change
  that solves it, which is one of the approaches;
- the belief that would make the asked-for solution right, and another explanation that predicts different evidence;
- the smallest test that could change the decision, with effort to match how hard the choice is to reverse.

## Ask

The owner reads each question in a small terminal tab.

- One decision per question, about 25 words, `header` the ticket number or slug plus a word (`#397 scope`). Not how to
  implement or test: that is the worker's call.
- 2 to 4 options, your recommendation first, labeled `(Recommended)` and worded so "yes" accepts it; at most 4 questions
  per call, the most blocking first. Without `AskUserQuestion`: numbered text, one option per line.
- `AskUserQuestion` renders no line breaks or table in `question` and hides text printed just before it. Evidence goes
  in the `preview` of the option that accepts it (single-select only): one item per line, at most 55 characters, with
  exact names, numbers and paths. A "confirm all" question names the count, has every item in the preview and offers "I
  will adjust".
- Unanswered after two rounds: record the recommended answer with `needs_review: true`.

**The owner answers first** on at most 3 big decisions (hard to reverse: schema, public contract, dependency, security,
running cost, user-visible behavior; or low confidence) and on each choice between approaches, because an answer given
after a recommendation is mostly agreement. Say in one line which ones; the owner's list wins. For each:

1. Ask in plain text, one per message, with no options or recommendation: "What would you choose for X, and why?" (for an
   approach, a 2-3 sentence sketch).
2. Give your recommendation (2-3 approaches with trade-offs), where it differs, and the strongest argument against it.
3. Ask for the final choice: the owner's answer, yours if it differs, "more facts". No `(Recommended)` tag here.
4. For a chosen approach, write 2-3 assumptions that would make it wrong, each with a way to check.

When a decision meets the 3 conditions in `references/adr.md`, ask "Make this an ADR?" and on yes follow that file. Every
other one stays in the brief.
<!-- pd-bot:owner-approves git; tracker recipe comment and create; gh pr create -->

## Output

- `specs/<slug>/brief.md` from `references/brief-template.md`. Ask "Does this brief say what you mean?" (for a slice,
  about the behavior table) and revise until the owner says yes; that yes ends the skill.
- For a design that is more than trivial, `specs/<slug>/design.md`: context with file pointers, the options and why each
  lost, the decision (components, data flow, interfaces, errors), its evidence, tests, non-goals, how to reverse.
- For a ticket: one "Confirmed decisions" comment (recipe, `Comment`) after the owner saw its text, or the text to paste
  when there is no recipe; `specs/<slug>/intent.md` updated; and one `### D<n>` entry per decision in `decision.md`,
  with the fields below, the owner's first answer and the counter-argument.

## Auto mode

A prototype or a slice needs an owner: stop and say so. Otherwise do not ask: return each recommended answer in
`decisions[]` (`{title, context, options, decision, why, consequences, how_to_reverse, confidence, needs_review}`), and
`needs_advisor: true` with the question when you are blocked or unsure. Set `needs_review: true` only for a question the
owner left unanswered, unless the caller says otherwise. At size M and L write `design.md`; a design that is also an ADR
goes in `decisions[]` with `stage: design`. Write no ADR file and no comment unless the caller asks.
