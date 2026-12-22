# Hooks

All hooks are registered in `hooks.json` and fail open; `merge-guard.sh` asks the owner when in doubt (ADR 0004). They are boundaries, not checks of the model's work. The plugin cannot ship `permissions.deny`: the repo's `.claude/settings.json` carries it (`.env`, force-push, push to `main`/`master`; Claude Code reads no settings file at the repo root), and `/pd-bot:pd-setup` merges it into a consuming project.

The harness repo lint (`scripts/lint-doc-truth.sh`) keeps this table and `hooks.json` in step: every row exists, a wired row is registered, and every hook script has a row.

| Hook | Trigger | Action | Wired |
|---|---|---|---|
| `session-rules.sh` | SessionStart (`startup`, `clear`, `compact`) | Delivers `rules/behavior.md` as session context; a resumed or forked session already holds it in its restored transcript | ✅ |
| `session-role.sh` | SessionStart | In the Pod Bay session of the main workspace (`src`), adds the orchestrator role text (`hooks/orchestrator-role.md`); silent in `src-NN`, in a nested `claude -p` and outside Pod Bay. `PD_BOT_ROLE` decides first (`orchestrator` gives the role, any other value none; `fleet-settings.sh` sets it). Off with `{"orchestrator": "off"}` in `<repo>/.claude/pd-bot.json` | ✅ |
| `secrets-scan.sh` | PreToolUse (Bash) | On `git commit`, scans what the commit will hold and blocks a secret pattern or a staged `.env` file (except `.env.example`). It stops habitual commits, not hostile ones (ADR 0004) | ✅ |
| `merge-guard.sh` | PreToolUse (Bash, MCP merge tools) | A plain `gh pr merge <n>` / `glab mr merge <n>` into `feat/*` runs; every other merge, a push that reaches main or master, and an MCP merge tool asks the owner; in a subagent it denies; `--auto` and `--admin` are denied | ✅ |
| `clean-worktrees.sh` | PostToolUse (Bash), SessionStart | After a merge and at session start, removes the worktree and branch of merged branches; skips protected names and worktrees a live process uses | ✅ |
| `stop-check.sh` | Stop | In a worker session (`PD_BOT_ROLE=worker`), runs the `stopCheck` command of `<repo>/.claude/pd-bot.json` (`bash -c`, from the repo root; `stopCheckTimeout` seconds, default 90) and blocks the stop (exit 2) with the last 40 lines of output when it fails. Skips a clean tree with no unpushed commit; after 3 blocks in a row it lets the session stop; a timeout is no verdict. Silent in every other role and without the key | ✅ |
