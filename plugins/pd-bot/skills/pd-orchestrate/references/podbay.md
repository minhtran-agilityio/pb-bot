# Pod Bay for the orchestrator

Pod Bay runs Claude sessions, each in a checkout of a workspace: `src` (yours) or `src-NN`, clean clones. The CLI is
`podbay-dev` (sometimes `podbay`; more in `--help`): JSON on success, a line starting `podbay:` on failure. A run stays on
one machine: idle notices work only there.

- `podbay-dev ls` (`--all`: every machine): per session a `title` (for `SendMessage` and the owner), a `name` (for the
  commands here), `status`, `asks` (a dialog waits for a human), `dir`.
- `podbay-dev checkouts`: the workspaces, with each `<project>` and `<repo>`.
- `podbay-dev detail <name> --lines 30`: its screen and last reply.
- `podbay-dev queue add <name> '<text>'`: type into it when idle (slash commands).
- `podbay-dev stop <name>`: stop it; the conversation is kept.

Leave to the owner: `podbay-dev rm` (never with `--force`), `clone`, and anything about the network, login, service or
updates.

## Start a session

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-up.sh --project <p> --repo <r> --run <run> --ticket <id> \
  --role worker|reviewer|tester|advisor|keeper --model <model id> --mode auto|acceptEdits [--effort <e>] \
  [--keep-connectors] [--copy specs/<path>]... [--ws <src-NN> [--resume]] [--label <text>]
```

It makes a workspace, copies the project's `localFiles` and each `--copy`, starts the session and prints one JSON line.
Check on `detail` that model and mode took, then send the `assign`. Exit 2: nothing was created. Exit 1: a step failed,
and stderr names it and what exists; fix it and go on with `--ws`, not with a second workspace. When the session already
runs, `--ws` alone is refused: finish by hand (`podbay-dev ls`, `podbay-dev describe <uuid> '<label>'`), or stop it and
add `--resume`.

- `--mode`: your own permission mode. A session in another one holds your messages for approval.
- `--keep-connectors`: only when the ticket needs one; otherwise unused plugins and connectors are off.
- `--copy`: the brief with its pictures, and what a slice needs (`run.md`). Never a bare `cp` for local files: it once
  nested a file in a directory at the target path, and Claude silently did not load it.
- `--resume`: a stopped session, with its conversation. A session reads its settings only at start: to reuse one for a new
  role, ticket or run, stop it, then resume it with the new values. Start fresh when its old context does not help.

One session per workspace, so no two share a working tree. The checkout's hooks run, so use only the owner's own
repository. When git does not ignore `.claude/settings.local.json`, ask the owner to add it to `.gitignore`. `PD_BOT_ROLE`
carries the role: never set it in a shell profile. A role that the project defines for on-demand use, in a doc of its own,
gets a fresh session per batch of requests, stopped at its done message.

**A fresh orchestrator.** This session holds `src`, so the owner restarts it: note their request verbatim, then ask them
to type `/clear` here and paste the line you give them, such as
`/pd-bot:pd-orchestrate <request>; earlier notes: <notes path>`.

## Waiting

A message wakes you: do other work or yield. No standing idle subscription, `/loop`, short wake-up or polling: each
re-reads your whole context. Only when a session is silent far longer than its work takes, look at `detail`. A
permission prompt or question dialog there is the owner's: tell them, do not answer it. Still working: subscribe once
(`SendMessage` with `notify_when_idle: true` and no text). Idle: ask once for the report or the blocker.

## Clean up

An idle session holds memory, disk and any server it started. Stop a session when it has reported and nothing is
assigned to it or waits on it: a worker after its `report`, a reviewer after its last `review-result`, an advisor after
its `advise-result`. A ticket that waits for its PR, a merge or the owner does not keep its sessions; if it reopens,
resume them.

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-down.sh --name <session> --checkout <path> \
  [--run-dir <git dir>/pd-bot/runs/<run> --since <run start, UTC>] [--save-specs specs/fleet/<run>/<ticket>] \
  [--remove --project <p> --ws <src-NN> [--discard-specs]]
```

Then note it as `stopped`. At every report and owner turn, after a compaction and before the final report, compare
`podbay-dev ls` with your notes and stop what is done, also a session with status `shell` (usually Claude exited: confirm
with `detail`). By the end of the run no session you started still runs.

`--remove` deletes the workspace: only once every ticket that used it has a PR that is MERGED or CLOSED, its review
result is saved, and no session outside this run uses it. Usage and specs go with it, so save both in the same call;
leave the usage pair out for a session with no transcript, which fails that step. A note that changed since an earlier
save fails `--save-specs`: give a new folder. Exit 2: `specs/` holds files and you named neither `--save-specs` nor
`--discard-specs` (only for specs nobody needs or already saved), or another checkout of the workspace holds some: save
each in a call without `--remove`, then remove with `--discard-specs`. An advisor workspace stays while a worker may need a file from it. Exit
1 (a step failed) and exit 3 (`ws-rm` refused, often after a squash merge) keep the workspace: note why, with the PR
link. Never `--force`, never delete files by hand, never remove `src`.

Rust build output can outlive the workspace. After the removals, run
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh --root <your checkout> [--root <workspace>]... [--target <dir>]...`
(`--dry-run` first): `--root` also for each kept workspace that `ws-rm` refused and no open ticket uses, `--target` for
each `CARGO_TARGET_DIR` outside a workspace that a session reported. It deletes only cargo-tagged build folders not in
use.
