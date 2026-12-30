# Brief template

`specs/<slug>/brief.md`, local scratch: each ticket made from it gets a copy of what it needs. Keep sections short; drop
an empty one, except `Out of scope` and, for a slice, `Behavior table`.

```markdown
# <feature name>

Source: <prototype path, ticket id or "owner text"> · Ticket: <id or none> · Date: <YYYY-MM-DD>
Slice: <part name, or none> · Prototype: <the `prototype` path of pd-bot.json and its commit SHA, else specs/<slug>/prototype.html>

## Glossary
- <term, where the code's name or a likely reading differs> -- <the owner's meaning>; code name: <identifier>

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
- <case or rule> -> <expected behavior>
- <what is stored, where it comes from, who can see or change it>

## Non-functional and priority
- <speed, security, devices; what comes first>

## Decisions
- <decision> -- why: <reason>. Owner first answer: <text | none>. Blocks: <scope items, or none>. ADR: <path | none>

## Assumptions that would break this
- <assumption> -- check: <how>
```
