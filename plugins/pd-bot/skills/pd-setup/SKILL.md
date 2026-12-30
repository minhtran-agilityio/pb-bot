---
name: pd-setup
description: "First-run setup for a project that installed the pd-bot plugin: scaffolds specs and docs, drafts the project file, merges the permissions.deny rules, asks about the orchestrator role and writes the tracker recipe. Use when the plugin was just installed in a project."
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Bash, AskUserQuestion
---

# Setup

Run once per project, after `claude plugin install pd-bot@pd-bot`, in the project root (`${CLAUDE_PROJECT_DIR}`; paths
below are relative to it). Every step is safe to run twice. Except for the scaffold and the `.gitignore` line, show the
owner each change and write it only after they agree (AskUserQuestion); merge keys into a file that exists.

1. **Scaffold.** `bash ${CLAUDE_PLUGIN_ROOT}/scripts/init-structure.sh --root ${CLAUDE_PROJECT_DIR}` creates the `specs/`
   and `docs/solutions/` README files and never overwrites.
2. **Project file.** Unless it exists, draft `.claude/pd-bot/project.md` (contract and template:
   `${CLAUDE_PLUGIN_ROOT}/templates/project/`) from the manifests, CLAUDE.md and docs. When the owner prefers CLAUDE.md,
   its `## Run and test` section holds the commands instead: unit tests, a targeted run (one module, one e2e spec),
   lint, the full suite and full e2e, with rough times; whether CI runs the full suite on every PR; which paths are
   shared ground.
3. **Deny rules.**
   `bash ${CLAUDE_SKILL_DIR}/scripts/merge-deny.sh --dry-run ${CLAUDE_PROJECT_DIR}/.claude/settings.json`,
   show the diff, then run it without `--dry-run`. It adds `.env` read and
   edit, force-push, and push to main or master, and keeps every existing rule. Exit 3: `jq` is missing. Exit 2: the
   file is not valid JSON or has a wrong type, and is untouched.
4. **Merge guard (nothing to install).** Tell the owner: the `merge-guard.sh` hook asks about every merge whose base is
   not `feat/*`, and they approve one named PR in its prompt. Setup writes no allow rule for `gh pr merge`, because no
   command-text rule can see the PR base; to let a run merge ticket PRs into `feat/<slug>`, the owner adds one to their
   own settings. Plugin hooks are not proven to fire for workflow agents, so the guard is a second line, not a reason to
   allow the merge.
5. **Ignore specs.** Add `specs/` to `.gitignore`, unless a line says it or the project tracks files under `specs/`.
6. **Orchestrator role.** Only when `podbay-dev` or `podbay` is on `PATH`: the session of the main workspace (`src`) is
   the orchestrator and delegates hands-on work. Ask whether to keep that (write nothing) or switch it off
   (`{"orchestrator": "off"}` in `.claude/pd-bot.json`; `PD_BOT_ROLE=none` does it for one session).
7. **Token trim.**
   `bash ${CLAUDE_SKILL_DIR}/scripts/merge-trim.sh --dry-run ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-trim.json ${CLAUDE_PROJECT_DIR}/.claude/settings.json`,
   show the diff, then merge. A cap belongs in `~/.claude/settings.json`, not here. Offer `--subagent-cache-1h` on the
   same command: it writes `"subagentPromptCacheTtl": "1h"`, so a subagent that waits on a long run does not write its
   context again.
8. **Tracker recipe.** Unless `.claude/pd-bot/tracker.md` exists, ask where the tickets live. GitHub issues or Tazko:
   copy `github.md` or `tazko.md` from `${CLAUDE_PLUGIN_ROOT}/templates/tracker/` (contract: its `README.md`) and fill
   in what the owner names (for Tazko the board and list). Another tracker: the same lines with the owner's commands or
   MCP tools, each checked with its `--help`, never one that prints a token. None: write nothing. Tell the owner that no
   skill pre-allows the tracker's commands: an allow rule for the `Read` command stops its prompt; writes keep theirs.
9. **Prototype and local files.** Only when the project has a prototype or gitignored files every workspace needs, two
   keys of `.claude/pd-bot.json` (never a path that does not exist or is outside the repo):
   - `"prototype": "<repo-relative path>"`: a tracked prototype file that every skill reads directly.
   - `"localFiles": ["CLAUDE.local.md", ".claude/ui-requests.md"]`: gitignored files that the orchestrator copies into
     each new workspace, a gitignored project file or tracker recipe included.

Never touch content under `specs/` or `docs/`, a skill, agent or hook the project wrote itself, or
`.claude/settings.local.json`. Finish with what changed, what was skipped, and what the owner still has to do.
