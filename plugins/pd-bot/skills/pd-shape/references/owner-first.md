# The owner answers first

The owner should be able to explain and defend each big decision, and an answer given after seeing
a recommendation is mostly agreement. So for a big decision (hard to reverse: schema, public
contract, dependency, security, running cost, user-visible behavior; or low confidence; at most 3)
and for each choice between approaches, the owner answers first. Tell the owner in one line which
decisions you will ask this way; the owner's list wins.

1. Ask in plain text, one decision per message, with no options and no recommendation: "What would
   you choose for X, and why?" For a choice between approaches, ask for a 2-3 sentence sketch.
2. Give your recommendation (2-3 approaches with trade-offs for a how-decision) and say where it
   differs from the owner's answer.
3. Give the strongest argument against your own recommendation.
4. Ask for the final choice with `AskUserQuestion`: the owner's answer, your recommendation if it
   differs, and "more facts". No `(Recommended)` tag here: the owner has already heard your view.
5. For a chosen approach, write 2-3 assumptions that would make it wrong, each with a way to check.

Record each in the brief's `Decisions` section with `Owner first answer: <text | none>`; for a
ticket also in `specs/<slug>/decision.md` with the owner's first answer, your recommendation and the
counter-argument.
