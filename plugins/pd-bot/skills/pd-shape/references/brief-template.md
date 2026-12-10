# Brief template

`specs/<slug>/brief.md`, local scratch: `pd-tickets` copies what each ticket needs into the ticket.
Keep sections short; drop an empty one, except `Out of scope`.

```markdown
# <feature name>

Source: <prototype path, issue or "owner text"> · Date: <YYYY-MM-DD>

## Glossary
- <term> -- <meaning in the owner's words>; code name: <identifier, if different>

## Goal
<who uses it, which problem it solves, what success looks like>

## Scope
- <each thing this version does, as visible behavior>

## Out of scope
- <each thing this version does not do>

## Rules, edge cases, data and permissions
- <business rule, limit or calculation>
- <case> -> <expected behavior>
- <what is stored, where it comes from, who can see or change it>

## Non-functional and priority
- <speed, security, devices; what comes first>

## Decisions
- <decision> -- why: <reason>. Owner first answer: <text | none>. Blocks: <scope items, or none>

## Assumptions that would break this
- <assumption> -- check: <how>

## ADRs
- <docs/adr/NNNN-*.md, or none>
```
