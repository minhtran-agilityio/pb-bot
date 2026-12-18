# Repository Guidelines

`pd-bot` is a Claude Code plugin of skills, agents and hooks that carry a ticket to a reviewed pull request; it runs only with Pod Bay. `CLAUDE.md` holds the shared rules: commands, tests, boundaries, when to ask the owner, commits and releases. Read it before you change anything. Skills and handoffs are mapped in `plugins/pd-bot/skills/README.md`.

Conventions the code does not show:

- Bash only (ADR 0009), two-space indentation, quoted variables, `set -u`, macOS bash 3.2 compatible.
- Skill and directory names are lowercase kebab-case; every skill folder starts with `pd-`.
- Shell tests run in a throwaway git repo.
- Only `docs/adr/` is tracked under `docs/`; the rest of `docs/` and `specs/` is local, so do not link to it from tracked files.
- A pull request states the workflow impact, the tests run and the linked issue.
