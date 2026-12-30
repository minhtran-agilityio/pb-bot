# Slice mode: one part of a prototype to a behavior table

Input: a prototype (a file path or a claude.ai artifact link) and a part name, such as "sidebar";
optionally a ticket id.

## What done looks like

- The prototype is a file every later session reads. When `.claude/pd-bot.json` has `prototype`, that
  tracked file is it: copy nothing, and record its path and commit SHA (`git log -1 --format=%H -- <path>`)
  in the brief. Without the key, save the HTML as it is to `specs/<slug>/prototype.html`: you, with the
  owner present, are the only session that may read an artifact with the artifact tools.
- `specs/<slug>/brief.md` (`brief-template.md`) holds the part's goal, scope, a prototype-to-app mapping
  and the behavior table, and the owner said yes to the table.
- With a tracker recipe, the confirmed table is on the ticket as a comment. With no ticket and a recipe
  that has a `Create` line, ask whether to create one, only after the table is confirmed. Record the
  ticket id in the brief.

## The behavior table

Find the part's states, behaviors and navigation targets in the prototype: every click, input, empty,
loading and error state it shows, and every page it leads to. One row per observable behavior:

- A row must be able to fail: name the text, element or page, never "works" or "correctly".
- The owner's words, not code names; the glossary maps them.
- A behavior the prototype only implies (a rule, an error, permissions) becomes a row only after the
  owner settles it.

## What to ask

Only what the prototype cannot show, and how it maps to the real app: which existing component, route,
store or API each part uses, and what real data replaces the mock. Look the code up first and ask only
for the choice. Then show the draft table (the rows go in the option preview, `questions.md`) and ask the
owner to confirm it. That yes is the first of the owner's two checkpoints; the merge is the second.
