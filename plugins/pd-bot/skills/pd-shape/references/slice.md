# Slice mode: one part of a prototype to a behavior table

From a prototype (a file or a claude.ai artifact link) and a part name, such as "sidebar", to one behavior table,
B1..Bn, that the owner confirms before any code. The tests, the blind browser check (`pd-bot:pd-verify`) and the PR all
run from it (ADR 0010): if it is wrong, all of them are wrong and still green, so the confirmation must be a real read,
not a stamp.

**The prototype becomes a file.** When `.claude/pd-bot.json` has `prototype`, that tracked file is it: copy nothing, and
record its path and commit SHA (`git log -1 --format=%H -- <path>`) in the brief. Without the key, save the HTML as it is
to `specs/<slug>/prototype.html`: with the owner present, you are the only session that may read an artifact.

**The table** covers every click, input, empty, loading and error state the part shows, and every page it leads to, one
row per observable behavior:

- A row must be able to fail: name the text, element or page, never "works" or "correctly".
- The owner's words, not code names; the glossary maps them.
- A behavior the prototype only implies (a rule, an error, permissions) becomes a row only after the owner settles it.

**Ask** only what the prototype cannot show, and how it maps to the real app: which component, route, store or API each
part uses, and what real data replaces the mock. Look the code up first and ask only for the choice. Then show the draft
table in the option preview and ask the owner to confirm it.

**After the yes**, the table goes on the ticket as a comment when there is a tracker recipe. With no ticket and a recipe
that has a `Create` line, ask whether to create one, and record its id in the brief. A slice skips tickets and intake: a
worker (`pd-bot:pd-work`) gets the brief.
