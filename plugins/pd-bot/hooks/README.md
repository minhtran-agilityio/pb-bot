# Hooks

Registered in `hooks.json`; all fail open, and `merge-guard.sh` asks the owner when in doubt (ADR 0004). They are
boundaries, not checks of the model's work. A plugin cannot ship `permissions.deny`: `/pd-bot:pd-setup` merges it (`.env`,
force-push, push to `main`/`master`) into a project's `.claude/settings.json`.

Each script's header holds the details. The harness repo lint (`scripts/lint-doc-truth.sh`) keeps this table and
`hooks.json` in step.

| Hook | Trigger | Action | Wired |
|---|---|---|---|
| `session-rules.sh` | SessionStart | Delivers `rules/behavior.md` as session context | ✅ |
| `session-role.sh` | SessionStart | In the Pod Bay session of the main workspace (`src`), adds `hooks/orchestrator-role.md`; silent in `src-NN`, in a nested `claude -p` and outside Pod Bay. `PD_BOT_ROLE` decides first (`orchestrator` gives the role, any other value none). Off with `{"orchestrator": "off"}` in `<repo>/.claude/pd-bot.json` | ✅ |
| `secrets-scan.sh` | PreToolUse (Bash) | On `git commit`, blocks a secret pattern or a staged `.env` file (except `.env.example`). It stops habitual commits, not hostile ones | ✅ |
| `merge-guard.sh` | PreToolUse (Bash, MCP merge tools) | A plain `gh pr merge <n>` / `glab mr merge <n>` into `feat/*` runs. Every other merge, a push that reaches main or master, and an MCP merge tool asks the owner; in a subagent and in a worker or reviewer session it is denied. `--auto` and `--admin` are denied | ✅ |
| `clean-worktrees.sh` | PostToolUse (Bash), SessionStart | After a merge and at session start, removes the worktree and branch of merged branches; skips protected names and worktrees a live process uses | ✅ |
| `stop-check.sh` | Stop | In a worker session, runs the `stopCheck` command of `<repo>/.claude/pd-bot.json` from the repo root (`stopCheckTimeout` seconds, default 90) and blocks the stop when it fails, at most 3 times in a row. Skips a clean tree with no unpushed commit; a timeout is no verdict | ✅ |
