# Auto mode

For a caller that cannot answer (`Mode: auto`). A prototype or a slice needs an owner: stop and say so.

- Do not ask. Return each recommended answer in `decisions[]` (`{title, context, options, decision,
  why, consequences, how_to_reverse, confidence, needs_review}`).
- Set `needs_review: true` only for a question the owner left unanswered; otherwise follow the
  caller's rule.
- Depth M and L: write `specs/<slug>/design.md` from `references/design-template.md`.
- Write no ADR file and no comment unless the caller asks.
- When you are blocked or unsure, return `needs_advisor: true` with the question.
