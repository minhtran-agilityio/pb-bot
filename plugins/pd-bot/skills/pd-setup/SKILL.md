---
name: pd-setup
description: "First-run setup for a project that installed the pd-bot plugin. Scaffolds specs and docs, drafts the project file or a Run and test section, merges the permissions.deny rules into project settings, names the merge guard, ignores specs/, asks about the Pod Bay orchestrator role, and writes the tracker recipe (.claude/pd-bot/tracker.md) that skills use to read and comment on tickets. Use when the plugin was just installed in a project."
disable-model-invocation: true
allowed-tools: Read, Write, Edit, Bash, AskUserQuestion
---

# Setup

Run once per project, after `claude plugin install pd-bot@pd-bot`, in the project root
(`${CLAUDE_PROJECT_DIR}`). Every step is safe to run twice. Say what each step did. Except for
the scaffold and the `.gitignore` line, show the owner each change and write it only after they agree
(AskUserQuestion); merge keys into a file that exists.

1. **Scaffold.** Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/init-structure.sh --root ${CLAUDE_PROJECT_DIR}`.
   It creates `specs/` and `docs/solutions/` README files, and never overwrites.
2. **Project file, Run and test.** Skip the file or section that exists. Draft
   `${CLAUDE_PROJECT_DIR}/.claude/pd-bot/project.md` (contract and template:
   `${CLAUDE_PLUGIN_ROOT}/templates/project/`) from the manifests, CLAUDE.md and docs. `## Run and test`
   in CLAUDE.md is the other place for the commands, when the owner prefers it. Either lists the commands
   for unit tests, a targeted run (one module, one e2e spec), lint, the full suite and full e2e, with
   rough times when known; whether CI runs the full suite on every PR; and which paths are shared ground
   (`${CLAUDE_PLUGIN_ROOT}/skills/pd-work/references/test-scope.md`). A project file that stays local
   (gitignored) goes into `localFiles` (step 9).
3. **Deny rules.** A plugin cannot ship `permissions.deny`. Run
   `bash ${CLAUDE_SKILL_DIR}/scripts/merge-deny.sh --dry-run ${CLAUDE_PROJECT_DIR}/.claude/settings.json`,
   show the diff, then run it without `--dry-run`. It adds `.env` read and edit, force-push, and push to
   main or master, and keeps every existing rule. It needs `jq` (exit 3 if missing) and refuses a file
   that is not valid JSON or has a wrong type (exit 2, file untouched).
4. **Merge guard (nothing to install).** Tell the owner: the plugin's `merge-guard.sh` hook asks about
   every merge whose base is not `feat/*`, and they can approve one named PR in its prompt. Setup writes no
   allow rule for `gh pr merge`, because no command-text rule can see the PR base; to let a run merge
   ticket PRs into `feat/<slug>`, the owner adds one to their own settings. Plugin hooks are not proven to
   fire for workflow agents, so the guard is a second line, not a reason to allow the merge.
5. **Ignore specs.** Add `specs/` to `${CLAUDE_PROJECT_DIR}/.gitignore` if no line already says it. Skip
   this if the project tracks files under `specs/`.
6. **Orchestrator role (Pod Bay only).** Skip when neither `podbay-dev` nor `podbay` is on `PATH`. The
   `session-role.sh` hook makes the Pod Bay session of the main workspace (`src`) the orchestrator, which
   delegates hands-on work; `src-NN` sessions get nothing. Ask: keep it (write nothing), or switch it off
   with `{"orchestrator": "off"}` in `${CLAUDE_PROJECT_DIR}/.claude/pd-bot.json`. `PD_BOT_ROLE=none`
   switches it off for one session.
7. **Token trim.** Run `bash ${CLAUDE_SKILL_DIR}/scripts/merge-trim.sh --dry-run ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-trim.json ${CLAUDE_PROJECT_DIR}/.claude/settings.json`,
   show the diff, then merge. Set a cap in `~/.claude/settings.json`, not here. With it, offer
   `--subagent-cache-1h` (on the same command; only on a yes to it): it writes
   `"subagentPromptCacheTtl": "1h"`, so a subagent that waits on a long run does not write its context again.
8. **Tracker recipe.** Skip when `${CLAUDE_PROJECT_DIR}/.claude/pd-bot/tracker.md` exists (contract:
   `${CLAUDE_PLUGIN_ROOT}/templates/tracker/README.md`). Ask where the project's tickets live: GitHub
   issues, Tazko, another tracker, or none. Copy `${CLAUDE_PLUGIN_ROOT}/templates/tracker/github.md` or
   `tazko.md` and fill in what the owner names (for Tazko the board and list). For another tracker, write
   the same lines with the owner's commands or MCP tools, after checking each with its `--help`; never one
   that prints a token. For none, write nothing: the owner pastes ticket text and the PR carries the id.
   Tell the owner that no skill pre-allows the tracker's commands: to read tickets without a prompt, they
   add an allow rule for the `Read` command; writes keep their prompt.
9. **Prototype and local files (optional).** Ask only when the project has a prototype or gitignored files
   every workspace needs. Two keys of `${CLAUDE_PROJECT_DIR}/.claude/pd-bot.json` (never a path that does
   not exist or is outside the repo):
   - `"prototype": "<repo-relative path>"`: a tracked prototype file that every skill reads directly, with
     no copy into `specs/` and no artifact tools; the brief records its path and commit SHA.
   - `"localFiles": ["CLAUDE.local.md", ".claude/ui-requests.md"]`: repo-relative gitignored files that the
     orchestrator copies into each new workspace with `scripts/fleet-local-files.sh`, which fails on a
     directory target.

Never touch content under `specs/` or `docs/`, a skill, agent or hook the project wrote itself, or
`.claude/settings.local.json`.

Finish with a short list of what changed, what was skipped, and what the owner still has to do.
