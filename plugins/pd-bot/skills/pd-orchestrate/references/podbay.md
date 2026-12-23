# Pod Bay for the orchestrator

Pod Bay runs Claude sessions in tmux, each in a checkout of a workspace: `src` (yours), or `src-NN`,
a workspace of clean clones. The CLI is `podbay-dev` (sometimes `podbay`); it prints JSON on success
and a line starting `podbay:` on failure. On a usage error the CLI changed: run it with `--help`.

## Names

`podbay-dev ls` gives each session a `title` (for `SendMessage` and for the owner), a `name` (for
`detail`, `stop`, `queue add`) and a `uuid` (for `describe` and `start --resume`). It also shows
`status`, `asks` (a dialog waits for a human), `dir` and `links`.

## Commands

| Need | Command |
|---|---|
| Sessions here (`--all`: every machine) | `podbay-dev ls` |
| Workspaces and checkouts | `podbay-dev checkouts` |
| New workspace; prints `"ws": "src-NN"` | `podbay-dev ws-new <project>` |
| Start a session | `podbay-dev start <project> <repo> --ws <src-NN> --trust` |
| Resume a stopped one | `podbay-dev start <project> <repo> --ws <src-NN> --resume latest` |
| Label it for the owner | `podbay-dev describe <uuid> '<text>'` |
| Its screen and last reply | `podbay-dev detail <name> --lines 30` |
| Type into it when idle (slash commands) | `podbay-dev queue add <name> '<text>'` |
| Update a checkout | `podbay-dev pull <project> <repo> --ws <src-NN>` |
| Stop (conversation kept) | `podbay-dev stop <name>` |
| Delete a workspace; refuses unpushed work | `podbay-dev ws-rm <project> <src-NN>` |
| Token use | `podbay-dev usage` |

`<project>` and `<repo>` are fields of `checkouts`. `--trust` lets the checkout's hooks run; use it
for the owner's own repository. Leave to the owner: `podbay-dev rm` (never with `--force`), `clone`,
and anything about the network, login, service or updates. A run stays on one machine: idle notices
work only there.

## Starting a session

One session per workspace, so no two share a working tree. Before `start`, set the session's model,
mode and role in its checkout:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.sh --checkout <checkout> \
  --role worker|reviewer|tester|advisor|keeper --model <model id> --mode auto|acceptEdits \
  --ticket <id> --run <run> [--effort low|medium|high|xhigh (default medium)]
```

It writes `.claude/settings.local.json` (keeping other keys; `--restore` puts it back), sets
`PD_BOT_ROLE` and `subagentPromptCacheTtl` (`1h`, for the session's own subagents), and trims unused plugins and connectors (`--keep-connectors` when the ticket needs
one). Use your own permission mode: a session in another mode holds your messages for approval. If
the script refuses because git does not ignore that file, ask the owner to add it to `.gitignore`.
After `start`, check the model and mode on `detail`, `describe` the session, and send the `assign`.

The session-role hook gives the orchestrator role only to the session in `src`. `PD_BOT_ROLE`
overrides it; set it per session, never in a shell profile.

## A fresh orchestrator

Pod Bay allows one session per workspace and this one holds `src`, so the owner restarts it: note
their request verbatim, then ask them to type `/clear` here and paste the line you give them, such as
`/pd-bot:pd-orchestrate <request>; earlier notes: <notes path>`.

## Waiting

A session's message wakes you: do other work or yield until then. Keep no standing idle subscription
(14 of 15 notices carried nothing new), no `/loop`, short wake-up or polling of `ls` or `detail`:
each re-reads your whole context. Only when a session is overdue (silent far longer than its work
takes), look at `detail`. A permission prompt or an `AskUserQuestion` dialog there is for the owner:
tell them, do not answer it. If it is still working, subscribe once (`SendMessage` with
`notify_when_idle: true` and no text). If it is idle, ask once for the report or the blocker.

A project may define roles started on demand, each in a doc of its own; start one fresh per batch of
requests, as its doc says, and stop it at its done message.

## Reusing a session

A new role, ticket or run needs matching settings, which a session reads only at start. Run
`fleet-settings.sh` with the new values, stop the session, `start --resume latest`, then send the
`assign`. The model table applies here too. When the old context does not help, start a fresh
session.

## Clean up

An idle session holds memory, disk, any dev server or browser it started, and a line on the owner's
board (on one Gyre run, three sat idle for 7.5 hours while the disk reached 97%).

Stop a session when it has reported and nothing is assigned to it or waits on it: a worker after its
`report`, a reviewer after its last `review-result`, an advisor after its `advise-result`. A ticket
waiting for its PR, merge or the owner's push does not keep its sessions; if it reopens,
`start --resume latest` brings the conversation back. To stop: `podbay-dev stop <name>`, then
`fleet-settings.sh --checkout <checkout> --restore`, then a `stopped` line in your notes.

At every report and owner turn, after a compaction and before the final report, compare
`podbay-dev ls` with your notes and stop what is done. Status `shell` usually means Claude exited:
confirm with `detail`, then stop it too. By the end of the run, no session you started still runs.

Remove a workspace yourself once every ticket that used it has a PR that is MERGED or CLOSED, its
review result is saved, and no session outside this run uses it. An advisor workspace stays while a
worker may still need a file from it. First save the worker's gitignored `specs/` folder into
`specs/fleet/<run>/<ticket>/` in your checkout (`ws-rm` does not protect ignored files), then
`podbay-dev stop` its session, then save its usage numbers, because its transcripts go with the
workspace:
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-usage.sh --since <run start> <checkout> <git dir>/pd-bot/runs/<run>/usage`.
Then `podbay-dev ws-rm`. When `ws-rm` refuses (often after a squash merge), keep the workspace and
note why, with the PR link. Never `--force`, never delete files by hand, never remove `src`.

Rust build output can outlive `ws-rm`: after the removals, run
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh --root <your checkout> [--root <workspace>]... [--target <dir>]...`
(`--dry-run` first): `--root` for your checkout and each kept workspace that `ws-rm` refused and no
open ticket uses; `--target` for each `CARGO_TARGET_DIR` outside a workspace that a session
reported. It deletes only cargo-tagged build folders not in use. Put its `freed` line in the report.
