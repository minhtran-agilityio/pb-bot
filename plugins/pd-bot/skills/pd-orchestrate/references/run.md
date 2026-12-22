# Running the tickets

Part of `pd-bot:pd-orchestrate`. Reasons and limits, not a procedure.

## Notes file

`<git dir>/pd-bot/runs/<run>/notes.md`. It is in the git directory so `git clean` leaves it and
nobody commits it. Append a short dated line whenever something changes that a successor would
need: the goal and base, each task with its `done_when`, which session and workspace works on it,
attempts and their outcome, PRs and their state, a session line at every change
(`session <title> <checkout> <role> <model> <ticket> assigned|reported|stopped`), so a successor
knows which sessions are done and can stop them, open owner questions with the exact wording, the
owner's answers verbatim, and workspaces you kept and why. Before you push, open a PR or start a
session, read your notes so a resumed run does not do it twice.

## Reading the work

Read tickets with the project's tracker recipe (`.claude/pd-bot/tracker.md`); without one, the
owner pastes the ticket text. For a milestone, use the recipe's `List` line when it has one.
A slice (`specs/<slug>/brief.md` with an owner-confirmed behavior table, from `pd-shape` slice mode)
skips intake: the table is its `done_when`, and the brief quotes it verbatim.
`pd-bot:pd-intake` (one agent per ticket, in parallel) gives a readiness verdict and a depth; a
ticket that needs design work goes through `pd-bot:pd-shape` with the owner. Collect the questions
for the owner and ask them together. A depth the owner set (a `depth:` label or line) wins.

## Capacity

Before you start a session, look at the machine: `free -g`, `df -h`, `nproc`, `uptime`,
and `podbay-dev ls` for what already runs (other people's sessions count too). Each session is a
full clone plus a Claude process, and builds and test suites in it can take several GB of memory
and disk. If memory, disk or load is tight, wait for a session to finish instead of starting
another. `podbay-dev usage` shows token use; a usage-limit line in a session means stop assigning
and tell the owner when it resets.

## Splitting and ordering

Your judgment. Tickets that change the same files or depend on each other's code conflict when
they run in parallel from the same base: run them in sequence, or stack the later one on the
earlier branch (that branch is then its base everywhere, including the PR). Note the reason for
any order that is not obvious.

## The brief you send

The shape is in `protocol.md`. Add the project's targeted and full test commands, whether CI runs the full suite on the PR
(`pd-work/references/test-scope.md`), the reviewer's session name,
your own session name and "Follow the `pd-bot:pd-work` skill". A UI change should show before and
after screenshots (`pd-finishing-a-development-branch/references/ui-evidence.md`): the worker saves
them under `specs/<slug>/evidence/` in its checkout, not its session scratchpad (a stop can clear
it), and lists their paths in its report. For a slice,
the worker writes a failing test per behavior row before the code, and a session other than the
worker runs the table with `pd-bot:pd-verify`, blind to the plan and the diff; the PR body shows the
table with PASS or FAIL per row and the stills.
Before you assign a slice, copy `specs/<slug>/` into the worker's workspace and the verifier's:
`specs/` is gitignored, so a new workspace lacks it. When `.claude/pd-bot.json` has `prototype`,
the prototype is a tracked file, so copy only the brief; the workspace has the file already, and
the brief names its path and commit SHA. Otherwise `specs/<slug>/` holds `prototype.html` too.
No session opens an artifact link (`rules/behavior.md`, rule 7): each one makes the owner answer
a permission prompt. Tell them to read the local file and to report a missing one, with the link
and where they found it.

In the same step, copy the project's gitignored local files (`localFiles` in `.claude/pd-bot.json`,
such as `CLAUDE.local.md`) from your checkout into each new workspace with
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-local-files.sh --from <your checkout> --to <workspace>`.
Do not use a bare `cp`: in Gyre it nested a file inside a directory that stood at the target path, and
Claude silently did not load it. The script lands each file at its exact path and exits 1 on a
directory or symlink target, a missing source or a path outside the repo; fix that before you send
the brief. Right after the copy run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-local-files.sh --check <workspace> --from <your checkout>`
once: it confirms every listed file is present, so no worker needs a prompt for it.

A session that builds Rust keeps `CARGO_TARGET_DIR` unset or inside its workspace; if it sets it
elsewhere it reports the folder, so clean-up can find it (`podbay.md`, Clean up).

Models and effort: a session starts at effort `medium`; `fleet-settings.sh` writes it unless you
pass `--effort`. Raise it only for a reason you write in one line in the run notes (a ticket's size
alone is not one), because higher effort costs time and tokens on work that does not need it.
Choose the model by what the task needs; the script writes whatever you pick. Any row above medium needs an explicit `--effort` when you call `fleet-settings.sh`. Examples:

| Kind of work | Model | Effort |
| --- | --- | --- |
| Docs or skill text that follows a decided ADR; a small, clear fix | Sonnet 5.6 | medium |
| Ordinary feature or bug fix | Sonnet 5.6 | medium |
| Hard, cross-cutting, or after a failed attempt | Opus 5.6 | high |
| Reviewer, ordinary ticket | Sonnet 5.6 | high (pass `--effort high`) |
| Reviewer, large or risky ticket (depth L) | Opus 5.6 | high (pass `--effort high`) |
| Research and lookups (`researcher`) | Haiku 5.5 | medium |

## Review

Start the reviewer with the worker: a session in its own workspace (`pd-bot:pd-review`) with an
`assign` brief that holds the ticket text verbatim, the owner's answers and `done_when`. The worker
sends that reviewer its `review-request` itself, and the reviewer runs the tests and answers both
of you, so test output stays out of your context. Before you open the PR, check that the passing
`review-result` is for the head the worker reported. `changes` goes back to the
worker as `findings`; a new head needs a new review. You decide a disputed finding with the
advisor's help, not alone.

## When a task fails

Read the evidence yourself first: often the brief was wrong or missed a fact. Retry a few times,
with a better brief, a stronger model or more effort when that is what was missing. A
`pd-bot:advisor` question (Opus 5.6) is cheap; a `pd-bot:pd-advise` session on Fable 5.2 in its own
workspace is for a problem the Opus advice did not unblock or a high-stakes design call. After
that, ask the owner one specific question with the evidence, the options and your recommendation,
and note it. Waiting never counts as approval. Always answer an agent that sent `escalate`.

## Delivering

Unless the mode is `local`: push from the worker's checkout (`git -C <checkout> push -u origin
<branch>`, never force) and open the PR with `gh pr create --head <branch> --base <base>`, using the
body sections of `pd-bot:pd-finishing-a-development-branch`. For a UI change, attach the
worker's before and after screenshots (and, for a slice, the `pd-verify` stills) as its
`references/ui-evidence.md` says before you report the PR; a UI report with no screenshot paths goes
back to the worker. Link the PR on the ticket with the
recipe's `Link PR` line. Wait for CI on the reviewed head.

- Base `feat/*`: once review passed and CI is green, merge with a plain `gh pr merge <n>`. A fix
  where the worker decided a requirement the ticket left open waits for the owner instead.
- Base `main` or anything else: the owner merges. The merge guard asks them; you never merge it.

## Final report

Lead with the outcome. Per ticket: state, PR, CI, review rounds, what nobody verified, open owner
decisions. Then cost (`podbay-dev usage`), sessions still running (each with the reason; normally none), workspaces removed and each kept
workspace with its reason, the `freed` line of the Rust clean-up, and what you would change next
time.
