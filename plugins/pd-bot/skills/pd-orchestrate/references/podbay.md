# Pod Bay for the orchestrator

Pod Bay runs Claude sessions in tmux, each in a checkout of a workspace: `src`, or a parallel
workspace `src-NN` of clean clones. This is the whole CLI as of `podbay-dev 0.1.22` (checked with
`--help` on every subcommand, 2026-11-19). The binary may also be named `podbay`. If a command here
fails with a usage error, the CLI changed: run it with `--help` and go on.

A command prints JSON when it succeeds and one line that starts with `podbay:` when it fails (a
wrong session name gives `no agent session named ...`). Every command takes `--on <machine>` to run on another machine of the
network; without it the command runs here.

## Three names of one session

`podbay-dev ls` gives each session three identifiers. Use the right one:

| Field in `ls` | Example | Use it for |
|---|---|---|
| `title` | `Pb Bot #UA-04` | `SendMessage` (`to`), and when you name a session to the owner |
| `name` | `claude-pb-bot-04` | `detail`, `stop`, `queue add`, and the tmux target `=<name>:` |
| `uuid` | `b1d2918a-…` | `describe`, and `start --resume <uuid>` |

Other `ls` fields: `status` (`busy` or `idle`), `asks` (true: a dialog waits for a human),
`waiting_for`, `dir` (the checkout path), `changes`, `links` (pull requests, issues, artifacts),
`description`, `attach` (the tmux command for a human).

## Which session is the orchestrator

A SessionStart hook of the plugin (the session-role hook) gives the orchestrator role text to one session: the Pod Bay
session of the main workspace (`src`). It reads the tmux options that Pod Bay sets on each session
it starts:

| tmux option | Example | Meaning |
|---|---|---|
| `@tn_kind` | `claude` | Pod Bay started this session |
| `@tn_context` | `pb-bot/pb-bot`, or `pb-bot/pb-bot@04` | `<project>/<repo>` in `src`; the suffix `@NN` means workspace `src-NN` |
| `@claude_dir` | the checkout path | must be the session's project directory |

Sessions in `src-NN` get no role from the hook: your brief gives a worker, a reviewer or an advisor
its role. Pod Bay does not document these options. When they change, the hook is silent; check with
`tmux show-options -t '<name>'`. The owner switches the role off with `{"orchestrator": "off"}` in
the repository's `.claude/pd-bot.json`, or with `PD_BOT_ROLE=none` for one session;
`PD_BOT_ROLE=orchestrator` gives the role to a session that Pod Bay did not start. `PD_BOT_ROLE`
wins over the repository's off switch, so set it for one session and never in a shell profile.

## Commands you use

| Need | Command |
|---|---|
| Sessions on this machine (`--all`: every machine) | `podbay-dev ls` |
| Checkouts and workspaces: `ws`, `path`, `branch`, `dirty`, `ahead`, `behind`, `has_conversation` | `podbay-dev checkouts` |
| A new workspace of clean clones; prints `"ws": "src-NN"` | `podbay-dev ws-new <project>` |
| A session in a checkout; prints its `title`, `name`, `uuid` | `podbay-dev start <project> <repo> --ws <src-NN> --trust` |
| Bring a stopped session back with its conversation | `podbay-dev start <project> <repo> --ws <src-NN> --resume latest` (or `--resume <uuid>`) |
| Say what a session is for; shows in `ls`; empty text clears it | `podbay-dev describe <uuid> '<text>'` |
| Last prompt, last reply and the screen of a session | `podbay-dev detail <name> --lines 30` |
| Type a message into a session when it is next idle | `podbay-dev queue add <name> '<text>'` |
| What is queued; remove, change or reorder one | `podbay-dev queue ls`, `queue rm <id>`, `queue edit <id> '<text>'`, `queue move <id> up` or `down` |
| Send a queued message even while a human is attached; requeue one of unknown outcome | `podbay-dev queue now <id>`, `podbay-dev queue retry <id>` |
| Update a checkout from its remote | `podbay-dev pull <project> <repo> --ws <src-NN>`: fast-forwards when no session runs there, asks an idle session to pull, refuses under a busy one |
| Stop a session; its conversation is kept | `podbay-dev stop <name>` |
| Delete a workspace; it refuses when work is not pushed. Only as Clean up says | `podbay-dev ws-rm <project> <src-NN>` |
| Tokens used: `last_5h`, `last_24h`, `last_7d`, `by_model` | `podbay-dev usage` |
| The machines of the network and whether each is online | `podbay-dev machines` |

`<project>` and `<repo>` are the `project` and `repo` fields of `checkouts` (for example `pb-bot`
and `pb-bot`). `--root` is `projects` by default; pass `--root rfp` only for a checkout
whose `root` field says so. `--trust` lets the checkout's hooks and settings run; use it for
workspaces of the owner's own repository.

`SendMessage` is the normal way to talk to a session: it reaches the agent as a message and can
notify you when the session is idle. `queue add` types text into the session as if a human did; use
it for a slash command, or when a session does not accept cross-session messages.

## Commands you run only when the owner asks

| Command | Why it is the owner's |
|---|---|
| `ws-rm` of a workspace that Clean up does not cover | deletes a workspace the run did not finish with |
| `podbay-dev rm <project> <repo> --ws <src-NN>` | deletes one checkout; never add `--force`, which deletes work that is not pushed |
| `podbay-dev clone <gh \| glab \| url> <owner/repo or URL> <project>` (`--name`), `podbay-dev forges`, `podbay-dev repos <forge> [owner] --search <text>` | brings a new repository onto the machine |
| `podbay-dev login`, `logout`, `passwd`, `remove <machine>`, `setup`, `service install \| uninstall \| start \| stop \| status`, `update`, `traffic` | the network, its password and the machine's service: never part of a run |

## Start a session for a role

1. Pick a workspace whose checkout has no session (`ls` shows no session with that `dir`), or make
   one. One ticket per workspace; a reviewer or an advisor gets its own workspace too, so no
   session shares a working tree with another.
2. Before you start it, set its model, its permission mode and its role in the checkout:
   `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.py --checkout <checkout> --role worker|reviewer|tester|advisor|keeper --model <model id> --mode <your mode> --ticket <id> --run <run> --depth <S|M|L> [--effort low|medium|high|xhigh]`.
   A worker runs Sonnet: the script refuses an Opus or Fable model for `--role worker` unless
   `--depth L`, or `--escalated` after a Sonnet worker already failed once on that ticket. For a
   harder S or M ticket, raise the Sonnet worker's effort to `high` (`--effort high`) instead.
   `--effort` sets the session's `effortLevel`; leave it out to keep the model's default.
   It also writes the token trim of `scripts/fleet-trim.json` (no claude.ai connectors, unused
   plugins off: about 20k fewer tokens on every request). Pass `--keep-connectors` only when the
   ticket needs a claude.ai connector. It sets no context cap, so the owner's `autoCompactWindow` in
   `~/.claude/settings.json` applies. Pass `--compact-window N` only to override it for this workspace.
   `--restore` undoes it.
   It writes them into the checkout's `.claude/settings.local.json`, keeps every other key, and
   saves the file as it was. Claude Code reads that file when the session starts, so the session
   runs on that model and in that mode with no keystrokes, and its hooks see `PD_BOT_ROLE`. Use
   your own permission mode (`auto` or `acceptEdits`): a session in another mode holds your
   messages until its user approves them, and a session that prompts for each test command stops
   at every prompt. When your mode is neither, ask the owner which of the two to use before the
   run starts. The script refuses
   when git does not ignore that file in the checkout: ask the owner to add it to `.gitignore`.
   It never sets `bypassPermissions`.
3. Start the session and keep its `title`, `name` and `uuid`.
4. Read its status line with `detail` and confirm the model name and the mode. When they differ,
   stop it and check the file before you go on.
5. `describe` the session with its role and ticket, so the owner sees it in the Pod Bay app.
6. Send the brief with `SendMessage` to the `title` and `notify_when_idle: true`. Record the
   session with `fleet-run.py started --reservation <id> --session <name>`.

## Wait

- One idle notice arrives for each `notify_when_idle` send. Do other work until then; if there is
  none, yield. Never loop on `ls` or `detail`.
- Never wait with a `ScheduleWakeup` or `/loop` cycle: each wake-up re-reads your whole context
  (tokscope, 2026-11-20 to 25: a loop session woke 151 times at 600 s with about 454k context).
  Use a wake-up only as a fallback heartbeat, 1200 s or more, when no message or idle notice will
  wake you.
- Look at a session with `detail` only when it is silent past its budget, or an idle notice came
  with no message from it. `ls` shows `asks: true` when a dialog waits.
- What you may see, and what it means:

| Screen | Meaning | Do |
|---|---|---|
| a permission prompt | the session waits for a human | tell the owner which session and which command; do not answer the prompt for them |
| an `AskUserQuestion` dialog | the session asks the owner | tell the owner; it is their answer |
| "held for approval" on your send | permission modes differ | restart the session in your mode, or ask the owner |
| an idle prompt, no report | the agent stopped early | send one message that asks for the report or the blocker |
| a usage-limit line | the account is out of quota | stop assigning; tell the owner when it resets |

## Project roles started on demand

A project may name a standing role that runs only while it has work, for example a keeper of shared
parts and its independent reviewer (pb-bot: `apps/pod-shape/docs/storehouse-keeper.md` and
`ui-reviewer.md`). Such a role's doc gives its session name, model and brief. An idle session costs
nothing, but a session that lives for days re-reads a large context on every message, so these roles
start fresh for each batch of work:

- When a session sends you a request for that role and `ListAgents` shows no session of it, start
  one as in "Start a session for a role" (`--role keeper` for a keeper, `--role reviewer` for its
  reviewer, with the model and effort its doc names), give it the name its doc names, and forward
  the request word for word.
- When the role sends you its done message (the doc names it), stop the session and put its
  checkout's settings back, as in "Clean up".

## Other machines

`ls --all`, `checkouts --all` and `--on <machine>` reach other machines, and `detail` works there
when that machine shares details. A run stays on one machine all the same: idle notices and
delivery confirmation for messages exist only between sessions of the same machine.

## Clean up

Stop each session as soon as its work is finished, without waiting for the end of the run, then
put its checkout's settings back:
`python3 ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-settings.py --checkout <checkout> --restore`.
Do it again before you start another role in the same workspace.
- a ticket's worker and reviewer when the ticket becomes `done`, `blocked` or `skipped` (not
  earlier: a failed acceptance check reopens it);
- a Fable advisor session when you have checked its `advise-result` and have no question left;
- any other session you started when it has reported and nothing waits on it.

`podbay-dev start ... --resume latest` brings a stopped session back with its conversation if a
ticket reopens; run the settings script for it again first. At the end of the run no session you started is still running.

Remove the workspaces of finished tickets yourself; the owner does not have to ask. Each run leaves
a full checkout per worker, reviewer and advisor, and nobody else removes them. Do it whenever a
ticket's pull request becomes MERGED or CLOSED, during the run or after it: check the open PRs
before your final report, and again when the owner says a PR was merged or closed. A worker or
reviewer workspace qualifies only when all of these hold:
- every ticket in the run log that used the workspace (`log --task <t>`) has a pull request that is MERGED or CLOSED
  (`gh pr view <n> --repo <repo> --json state`); an open PR keeps the workspace, because a review
  comment can still reopen the ticket;
- the reviewer's last receipt of each of those tickets is saved in `specs/fleet/<run>/<ticket>/`;
- no ticket that is not finished is assigned to it;
- `podbay-dev ls` shows no session in it that you did not start for this run.

A Fable advisor workspace qualifies when you have checked its `advise-result` and every ticket whose
brief points at its prototype or branch qualifies by the rules above (its PR is MERGED or CLOSED,
or the ticket is `blocked` or `skipped`): a worker may still fetch from it until then.

For each workspace that qualifies, in this order:
1. Save what `ws-rm` does not protect: a worker's gitignored `specs/` folder of the ticket goes to
   `specs/fleet/<run>/<ticket>/worker-specs/` in your checkout. `ws-rm` checks for work that is not
   pushed, not for ignored files.
2. `podbay-dev stop <name>` for its session, if one still runs.
3. `podbay-dev ws-rm <project> <src-NN>`.

When `ws-rm` refuses (work that is not pushed), keep the workspace and record the reason with `fleet-run.py effect --kind ws_kept`. After a squash merge with the branch deleted, the local commits are on no remote branch, so
`ws-rm` can refuse a ticket whose PR is MERGED: keep it, and list it for the owner with the PR link
as proof that the work landed. Never add `--force`, never delete files by hand, and never `ws-rm` a
workspace for another reason. Never remove `src` (your own workspace) or a workspace that a session
from outside this fleet uses. A CLOSED PR that is reopened later gets a new workspace (`ws-new`)
and the branch from the remote. Pass each workspace to `admit --workspace` when you create it, and record each
removal or kept reason when you try (`effect --kind ws_removed` or `ws_kept`, `protocol.md`). List every workspace that stays,
with its reason, in your final report.

`ws-rm` removes a workspace with its `target/`, but a Rust build can stay on the disk elsewhere. After
the workspace removals, and once more before your final report, run
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-clean-rust.sh --root <your checkout> [--root <workspace>]... [--target <dir>]...`
(`--dry-run` first shows what it would delete; always run it first for a `--target` folder, because
a session reported that path):
- `--root <your checkout>`: its own `apps/*/src-tauri/target`;
- `--root <workspace>` for each workspace that stays because `ws-rm` refused it and no ticket that is
  not finished uses it (an open ticket keeps its `target/`). Never pass a folder above a checkout or
  a live workspace as `--root`;
- `--target <dir>` for each `CARGO_TARGET_DIR` outside a workspace that a session reported
  (`cargo_target_dirs` in a worker's report, a line in a reviewer's or tester's result).

It deletes only a folder that holds the `CACHEDIR.TAG` that cargo writes (for `--root`, also with a
`Cargo.toml` beside it), skips a folder a running process uses, and never touches source or an
installed app. Add its last line (`freed ...`) to your final report. Never delete a build folder by hand.
