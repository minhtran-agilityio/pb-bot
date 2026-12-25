# Project file

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/project/README.md`).
Delete a section that has nothing to say.

## Commands

- One unit area: `<command>` (<rough time>)
- One e2e spec: `<command>`
- Lint and types: `<command>`
- Full check: `<command>` (<rough time>)
- Shared ground, where a change widens the targeted run: `<paths>`
- Needs: <tools, variables, access>
- Known failures: `<path>`
- CI runs the full check on a pull request: <yes, on which base branches | no | only part>

## Goes together

- <when X changes> → <Y changes too> (checked by <tool> | nothing checks it)

## Shared files

- `<path>`: <one writer or an order | numbers handed out before parallel work>

## Risky here

- `<path or topic>`: <what goes wrong>

## Review points

- <a rule no tool checks> (`<doc that says it>`)

## Where the kit and the project differ

- <the point>: <kit | project> holds (<who decided>, <date>)
