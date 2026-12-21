# Slice mode: one part of a prototype to a behavior table

Input: a prototype (a file path or a claude.ai artifact link) and a part name, such as "sidebar";
optionally a ticket id. The decision behind this mode: `docs/adr/0010-a-prototype-slice-goes-from-one-behavior-table-to-a-pr.md`
in the pd-bot harness repo.

## What done looks like

- The prototype is a file every later session reads without asking the owner for an artifact. When
  `.claude/pd-bot.json` has `prototype`, that tracked file is it: read it directly, copy nothing, and
  record its path and its commit SHA (`git log -1 --format=%H -- <path>`) in the brief, so a reviewer
  knows which version was the target. Without the key, `specs/<slug>/prototype.html` holds it: you,
  with the owner present, are the only session that may read an artifact with the artifact tools;
  save the HTML as it is.
- `specs/<slug>/brief.md` (`brief-template.md`) holds the part's goal, scope, a prototype-to-app
  mapping and the behavior table, and the owner said yes to the table.
- With a tracker recipe, the confirmed table is on the ticket as a comment. With no ticket and a
  recipe that has a `Create` line, ask the owner whether to create one; create it only after the
  table is confirmed, then post the table as a comment. Record the ticket id in the brief.

## The behavior table

Find the part's states, behaviors and navigation targets in the prototype: every click, input,
empty, loading and error state it shows, and every page it leads to. One row per observable
behavior:

| id | precondition | action | observable result |
|---|---|---|---|
| B1 | <state before, in the owner's words> | <what the user does> | <what the user sees, exact text or element> |

- A row must be able to fail: name the text, element or page, never "works" or "correctly".
- The owner's words, not code names; the glossary maps them.
- A behavior the prototype only implies (a rule, an error, permissions) becomes a row only after
  the owner settles it.

## What to ask

Only what the prototype cannot show (`prototype-topics.md`), and how the prototype maps to the real
app: which existing component, route, store or API each part uses, and what real data replaces the
mock. Look the code up first and ask only for the choice. Then show the draft table and ask the
owner to confirm it (`review-layout.md`: the rows go in the option preview). That yes is the
first of the owner's two checkpoints; the merge is the second.
