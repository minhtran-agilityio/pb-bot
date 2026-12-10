# Design template

Write `specs/<slug>/design.md` (local scratch; same fields as
`${CLAUDE_PLUGIN_ROOT}/templates/specs/design.md`). When the design is also an ADR, return it as a
`decisions[]` entry with `stage: design`. Drop a field that has nothing to say.

```text
title: <the chosen design, as a decision>
ticket: <ticket>
stage: design
context: <goal; what exists that the change builds on, with file pointers; Pins: <short sha>, <YYYY-MM-DD>>
options: <two or three approaches, their trade-offs, which one was chosen>
decision: <components, data flow, interfaces, error behavior>
why: <the evidence that made this approach win>
consequences: <tests (commands, expected results) and non-goals>
how_to_reverse: <exact undo steps>
confidence: high | medium | low
needs_review: true | false
```
