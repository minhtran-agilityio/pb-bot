# The owner answers first

An answer given after seeing a recommendation is mostly agreement, and the owner should be able to
explain and defend each big decision. So the owner answers first on at most 3 big decisions (hard to
reverse: schema, public contract, dependency, security, running cost, user-visible behavior; or low
confidence) and on each choice between approaches. Say in one line which you will ask this way; the
owner's list wins.

1. Ask in plain text, one decision per message, with no options and no recommendation: "What would you
   choose for X, and why?" For a choice between approaches, ask for a 2-3 sentence sketch.
2. Give your recommendation (2-3 approaches with trade-offs for a how-decision), where it differs from the
   owner's answer, and the strongest argument against it.
3. Ask for the final choice with `AskUserQuestion`: the owner's answer, your recommendation if it differs,
   and "more facts". No `(Recommended)` tag here.
4. For a chosen approach, write 2-3 assumptions that would make it wrong, each with a way to check.

Record each in the brief's `Decisions` section with `Owner first answer: <text | none>`; for a ticket also
in `specs/<slug>/decision.md`, with your recommendation and the counter-argument.
