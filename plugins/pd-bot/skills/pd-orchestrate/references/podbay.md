# Pod Bay for the orchestrator

Pod Bay runs Claude sessions in tmux, each in a checkout of a workspace: `src` (yours), or
`src-NN`, a workspace of clean clones. The CLI is `podbay-dev` (sometimes `podbay`); a command
prints JSON on success and a line starting `podbay:` on failure. When a command here gives a usage
error, the CLI changed: run it with `--help`.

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
for the owner's own repository. Leave to the owner: `podbay-dev rm` (never with `--force`),
`clone`, and anything about the network, login, service or updates. A run stays on one machine:
idle notices only work between sessions of the same machine.

## Starting a session

One session per workspace, so no two share a working tree. Before `start`, set the session's
model, mode and role in its checkout:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.sh --checkout <checkout> \
  --role worker|reviewer|tester|advisor|keeper --model <model id> --mode auto|acceptEdits \
  --ticket <id> --run <run> [--effort low|medium|high|xhigh (default medium)]
```

It writes `.claude/settings.local.json` (keeping other keys; `--restore` puts it back), sets
`PD_BOT_ROLE`, and trims unused plugins and connectors (`--keep-connectors` when the ticket needs
one). Use your own permission mode: a session in another mode holds your messages for approval. The
script refuses when git does not ignore that file; then ask the owner to add it to
`.gitignore`. After `start`, check the model and mode on `detail`, `describe` the session, and send
the brief with `notify_when_idle: true`.

The session-role hook gives the orchestrator role only to the session in `src`, from the tmux
options Pod Bay sets (`tmux show-options -t '<name>'`). `PD_BOT_ROLE` overrides it; set it per
session, never in a shell profile.

## Waiting

Each `notify_when_idle` send brings one idle notice. Do other work or yield until then. Do not
poll `ls` or `detail`, and do not wait with `/loop` or short wake-ups: each wake-up re-reads your
whole context. Look at `detail` only when a session is silent far longer than expected. A
permission prompt or an `AskUserQuestion` dialog there is for the owner: tell them, do not answer
it. An idle session with no report gets one message asking for the report or the blocker.

A project may define roles started on demand (pb-bot: `apps/pod-shape/docs/storehouse-keeper.md`
and `ui-reviewer.md`); start one fresh per batch of requests, as its doc says, and stop it when it
sends its done message.

## Reusing a session

A new role, ticket or run for a running session needs its settings to match first: the hooks, the
model and the run read them at start. Run `fleet-settings.sh` with the new values, then stop the
session and `start --resume latest`, then send the brief. The model rules for workers and
reviewers apply to a reused session too. When the old context does not help, start a fresh session
instead.

## Clean up

An idle session still holds memory, a clone on disk, any dev server or browser it started, and a
line on the owner's board. On one Gyre run, three sessions sat idle for 7.5 hours after their review
passed while the disk reached 97%, and the owner had to ask for them to be closed.

Stop a session when it has reported and nothing is assigned to it or waits on it: a worker after
its review passed, a reviewer after its last `review-result`, an advisor after its `advise-result`.
This goes by assignment, not by ticket. A ticket still waiting for its PR, its merge or the owner's
push does not keep its sessions; if the ticket reopens, `start --resume latest` brings the session
back with its conversation. To stop: `podbay-dev stop <name>`, then
`fleet-settings.sh --checkout <checkout> --restore`, then a `stopped` line in your notes.

Check at every idle notice, at every owner turn, after a compaction and before the final report:
compare `podbay-dev ls` with the session lines in your notes and stop each session that is done.
Status `shell` usually means Claude exited and only the tmux shell is left; confirm with
`detail`, then note it, stop the session and restore its settings. By the end of the run, no session you started still runs.

Remove a workspace yourself once every ticket that used it has a PR that is MERGED or CLOSED, its
review result is saved, and no session outside this run uses it. An advisor workspace stays while a
worker may still need a file from it. First save the worker's gitignored `specs/` folder into
`specs/fleet/<run>/<ticket>/` in your checkout (`ws-rm` does not protect ignored files), then
`podbay-dev stop` its session, then `podbay-dev ws-rm`. When `ws-rm` refuses, keep the workspace
and note why; after a squash merge it often refuses, so list it with the PR link as proof. Never
`--force`, never delete files by hand, never remove `src`.

Rust build output can outlive `ws-rm`. After the removals and before your final report, run
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh --root <your checkout> [--root <workspace>]... [--target <dir>]...`
(`--dry-run` first): `--root` for your checkout and for each kept workspace that `ws-rm` refused and
no open ticket uses; `--target` for each `CARGO_TARGET_DIR` outside a workspace that a session
reported. It deletes only cargo-tagged build folders not in use. Put its `freed` line in the report.
