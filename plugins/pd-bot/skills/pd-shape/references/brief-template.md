# Brief template

`specs/<slug>/brief.md`, local scratch: `pd-tickets` copies what each ticket needs into the ticket;
for a slice, the worker, the browser check and the PR read the behavior table from here.
Keep sections short; drop an empty one, except `Out of scope`, and, for a slice, `Behavior table`.

```markdown
# <feature name>

Source: <prototype path, ticket id or "owner text"> · Ticket: <id or none> · Date: <YYYY-MM-DD>
Slice: <part name, or none> · Prototype: <the `prototype` path of pd-bot.json and its commit SHA, else specs/<slug>/prototype.html>

## Glossary
- <term> -- <meaning in the owner's words>; code name: <identifier, if different>

## Goal
<who uses it, which problem it solves, what success looks like>

## Scope
- <each thing this version does, as visible behavior>

## Out of scope
- <each thing this version does not do>

## Prototype to app
- <prototype element or mock data> -> <real component, route, store or API>

## Behavior table
Confirmed by the owner on <YYYY-MM-DD>. Tests, the browser check and the PR body use these ids.

| id | precondition | action | observable result |
|---|---|---|---|
| B1 | <state before> | <what the user does> | <what the user sees: exact text, element or page> |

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
