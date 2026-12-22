# Auto mode

For a caller that cannot answer (`Mode: auto`).

- Do not ask. Return each recommended answer in `decisions[]` (`{title, context, options, decision,
  why, consequences, how_to_reverse, confidence, needs_review}`).
- Set `needs_review: true` only for a question the owner left unanswered; otherwise follow the
  caller's rule.
- Depth M and L: write `specs/<slug>/design.md` from `${CLAUDE_PLUGIN_ROOT}/templates/specs/design.md`; a design
  that is also an ADR goes in `decisions[]` with `stage: design`.
- Write no ADR file and no comment unless the caller asks.
- When you are blocked or unsure, return `needs_advisor: true` with the question.
