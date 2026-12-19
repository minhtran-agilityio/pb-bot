<p align="center">
  <img src="assets/pd-bot-hero.jpg" alt="A miniature papercraft workshop moving coding tasks through discovery, design, planning, execution, review, and shipping gates" width="100%">
</p>

<div align="center">

# pd-bot

**A ready-to-use toolkit of skills, agents, and hooks for the [Claude Code](https://claude.com/claude-code) CLI**

*Prompt-powered workflows that carry a change from ticket to reviewed pull request, run by a fleet of [Pod Bay](#requirements) sessions.*

</div>

---

Skills are Markdown prompt programs you summon with `/pd-bot:skill-name`. The harness is a Claude Code plugin, so every skill carries the `pd-bot:` prefix. They run a change from a ticket to a reviewed pull request, and a human merges it.

## How a change flows

```
ticket -> intake (verdict + size) -> shape when unclear -> build -> one independent review -> PR
```

- `/pd-bot:pd-intake` says whether a ticket is ready (READY, CONFIRM, GRILL or BLOCKED) and how big it is (S, M or L).
- An unclear or important ticket goes to `shape`, which settles the open decisions with the owner first.
- A bug fix starts from a failing repro test (`diagnosing-bugs` helps find the root cause).
- The worker chooses its own method: a plan, research, subagents, or none of these.
- Each round runs only the tests and e2e specs the change can affect; the full suite runs once per ticket, in CI or by the reviewer.
- A different session reviews the finished work once, against the owner's request, and runs the tests itself. Then the PR opens, and a human merges into main.

One principle drives it: **give the model the goal, the reasons and the completion criteria, not a procedure.** pd-bot keeps only real boundaries: owner approval for merges into main, a secrets scan, no force-push (ADR 0008).

See [plugins/pd-bot/skills/README.md](plugins/pd-bot/skills/README.md) for every skill, and the Hooks table in [CLAUDE.md](CLAUDE.md) for the hooks. `merge-guard.sh` lets a plain `gh pr merge <n>` into `feat/*` run. It asks the owner about every other merge, a push to main or master, and an MCP merge tool. In a subagent, where nobody can answer, it denies (ADR 0004).

## Run tickets with a fleet

`/pd-bot:pd-orchestrate <milestone | #n ... | free text> [base=<branch>] [local]` runs tickets with agents. The main session is the orchestrator. It reads the tickets, asks the owner the open questions once, then gives each ticket to its own Pod Bay session. Each session works in its own workspace (a clean clone), so no git worktree is needed.

| Role | Skill | What it does |
|---|---|---|
| Orchestrator | `pd-orchestrate` | Splits and routes the work, keeps the run notes, watches the machine's capacity, stops each session once its work is reported, pushes and opens the PRs |
| Worker | `pd-work` | Builds one ticket by its own method and reports what it ran |
| Reviewer | `pd-review` | A different session: runs the tests and judges the work against the request |
| Advisor | `pd-advise` | A strong-model session that researches a problem when the orchestrator is stuck |

For a milestone, the tickets go into one `feat/<slug>` branch, and the owner merges that branch into main. `/pd-bot:pd-tickets` turns a brief into tickets that `pd-orchestrate` can start with no new question.

## Installation

### Add to a project

```bash
claude plugin marketplace add minhtran-agilityio/pb-bot
claude plugin install pd-bot@pd-bot
```

Then, in the project, run `/pd-bot:pd-setup`. It scaffolds `specs/` and `docs/solutions/`, proposes a `## Run and test` section for your `CLAUDE.md` if it has none, merges the `permissions.deny` rules into `.claude/settings.json` (needs [jq](https://jqlang.github.io/jq/)), adds `specs/` to `.gitignore`, asks whether to keep the orchestrator role, and offers a token trim (unused plugins and connectors off). Every step is safe to run twice. A plugin cannot ship `permissions.deny`, which is why setup does it. Restart Claude Code after installing so it loads the skills, agents and hooks.

### Requirements

- Pod Bay (`podbay-dev`, with `tmux`): pd-bot runs only with Pod Bay.
- `git` and `gh` for pull requests, and the CLI or MCP of the project's ticket tracker (GitHub, Tazko or another; `/pd-bot:pd-setup` writes its recipe).
- `jq` for `/pd-bot:pd-setup`.

### Known limits

- Hooks fire in a live interactive session (seen 2026-12-11: the SessionStart rule and role text, and the merge guard asking before `gh pr merge` into main). Not verified: hooks in workflow subagents.
- Merge policy: a fleet run merges ticket PRs only into `feat/<slug>`; `merge-guard.sh` lets a plain `gh pr merge <n>` into `feat/*` run and asks the owner about every other base (ADR 0004). Setup offers no allow rule: to let the orchestrator merge into `feat/<slug>`, allow `gh pr merge` (for example `Bash(gh pr merge *)`; the guard still asks about other bases).

## Pod Board

`apps/pod-board/` is a menu bar app that shows every Pod Bay session by state (`Needs you`, `Working`, `Idle`) and notifies you when a session needs you or has finished. It only reads `podbay-dev`. It is not part of the plugin: build it yourself, see [apps/pod-board/README.md](apps/pod-board/README.md).

## Develop on this repo

The plugin source is `plugins/pd-bot/`. Load it straight from the checkout, with no copy step:

```bash
claude --plugin-dir plugins/pd-bot
```

Check it with `claude plugin validate plugins/pd-bot --strict` and `claude plugin validate . --strict`.

### Test

`bash scripts/run-tests.sh` runs what CI runs: syntax checks, the doc-truth, plugin-validate and markdown-link lints, and hermetic hook and script tests. The `pd-bot-ci` workflow runs it on ubuntu and macOS. `bash scripts/check-shellcheck.sh` runs shellcheck over the harness shell scripts; CI runs it with `REQUIRE_SHELLCHECK=1` and the shellcheck version pinned in `scripts/shellcheck-version`.

## Author

**Minh Tran** - [@minhtran-agilityio](https://github.com/minhtran-agilityio) - <minh.tran@asnet.com.vn>.

## License

MIT. See [LICENSE](LICENSE).
