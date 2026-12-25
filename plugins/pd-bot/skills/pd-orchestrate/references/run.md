# Running the tickets

## Notes file

It (`SKILL.md` has the path) is in the git directory so `git clean` leaves it and nobody commits it.
Append a dated line for whatever a successor would need: the goal, base and start time
(`date -u +%FT%TZ`), each task with the path of its brief,
which session and workspace works on it, attempts and their outcome, PRs and
their state, a session line at every change
(`session <title> <checkout> <role> <model> <ticket> assigned|reported|stopped`), open owner
questions with the exact wording, the owner's answers verbatim, and workspaces you kept and why.
Read your notes before you push, open a PR or start a session, so a resumed run does not do it twice.

## Reading the work

Read tickets with the project's tracker recipe (`.claude/pd-bot/tracker.md`); without one, the owner
pastes the ticket text. The project file (`${CLAUDE_PLUGIN_ROOT}/templates/project/README.md`), when
there is one, feeds the briefs' `tests` and `scope`, the order of tickets and the risk. For a
milestone, use the recipe's `List` line when it has one. A slice
(`specs/<slug>/brief.md` with an owner-confirmed behavior table, from `pd-shape` slice mode) skips
intake: the table is its `done_when`, and the brief quotes it verbatim. `pd-bot:pd-intake` (one
agent per ticket, in parallel) gives a readiness verdict and a depth; a ticket that needs design
work goes through `pd-bot:pd-shape` with the owner. Ask the owner all questions together. A depth
the owner set (a `depth:` label or line) wins.

## Capacity

Before you start a session, check `free -g`, `df -h`, `nproc`, `uptime`, and `podbay-dev ls` (other
people's sessions count too). A session is a full clone plus a Claude process, and its builds and
tests can take several GB of memory and disk. When the machine is tight, wait for a session to
finish. A usage-limit line in a session means stop assigning and tell the owner when it resets.

## Splitting and ordering

Tickets that change the same files or depend on each other's code conflict in parallel: run them in
sequence, or stack the later one on the earlier branch (that branch is then its base everywhere,
including the PR). Note the reason for the order. One ticket per worker context, also when several
share one PR: a worker with three screens compacted four times and re-read about 700k characters.
Before parallel tickets start, hand out in the briefs what git does not flag as a conflict: the next
migration and list numbers, and one writer or an order for each hot file (`Shared files`).

## Session or subagent

A ticket's author and reviewer are sessions (a small edit of your own may be reviewed by a new
agent). They wait for test runs and each other, and on a
subscription a session's cache lasts an hour, a subagent's five minutes: after a longer wait it
writes its whole context again; so do your own waiting subagents, unless the project's
`.claude/settings.json` sets `"subagentPromptCacheTtl": "1h"` (`pd-setup` offers it).

A subagent is for a bounded helper that does not wait: a lookup (`researcher`), research, a
mechanical edit. Give each its own scratch folder (on Gyre one overwrote another's files). Start
research after the owner's first answers, which can replace its input.

## The brief you send

One file per ticket, shaped as in `protocol.md`, so worker and reviewer hold the same criteria; each
`assign` gives its path. In it:

- `tests` names who runs the full check. Find out, do not assume: read whether a CI config runs it
  on a pull request into this ticket's base branch. If so, nobody runs it locally and you read the
  result before a merge. If not, or only in part (say, no e2e), the reviewer runs what is missing,
  once, as its last step on the head it is about to pass (for tickets into `feat/*`, once on the
  feature's tip: `milestone.md`), as
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-heavy.sh -- <full command>` (with the real path), so
  heavy runs take turns. It is never a `done_when` item: worker and reviewer each run those, which
  took 26 of one ticket's 33 minutes.
- `tests` also gives the path of the project's known-failures file (test name, base SHA, failure
  line), tracked or in `localFiles`. Start it before the first review; each base failure goes there,
  not only into your notes. Before the first full check, `command -v` its tools; report a missing one.
- `done_when` holds what a reviewer can observe, not commit counts. A text change names the file and
  the section.
- A UI change asks for before and after screenshots
  (`pd-finishing-a-development-branch/references/ui-evidence.md`), saved under
  `specs/<slug>/evidence/` in the worker's checkout, not its session scratchpad (a stop can clear
  it).
- A UI ticket with a prototype or a design also gets a picture of each screen or state it changes,
  next to the brief: models read a picture better than a description of it. The brief names the files
  and says, for worker and reviewer, that a difference from a picture is not a failure by itself: the
  `done_when` decides. Take each picture from the prototype file or an image the owner gave, never
  from an artifact link; with neither, the brief says there is no picture.
- For a slice, the worker writes a failing test per behavior row before the code, and another
  session runs the table with `pd-bot:pd-verify`, blind to the plan and the diff; the PR body shows
  PASS or FAIL per row and the stills.

Before the `assign`, copy into the new workspaces what git does not bring:

- The brief, with its pictures, to the same path in the worker's and the reviewer's. When it
  changes, copy it again and tell both.
- For a slice, `specs/<slug>/` to the worker's and the verifier's. When `.claude/pd-bot.json` has
  `prototype`, that file is tracked: copy only the slice's brief, and name the file's path and
  commit SHA in yours. Otherwise include `prototype.html`: no session opens an artifact link
  (`rules/behavior.md`, rule 7).
- The project's gitignored local files (`localFiles` in `.claude/pd-bot.json`, such as
  `CLAUDE.local.md`), to every one:
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/fleet-local-files.sh --from <your checkout> --to <workspace>`,
  then once `--check <workspace> --from <your checkout>`. Not a bare `cp`: on Gyre it nested a file
  in a directory at the target path, and Claude silently did not load it. Fix an exit 1 first.

A session that builds Rust keeps `CARGO_TARGET_DIR` unset or inside its workspace; elsewhere, it
reports the folder for the clean-up.

`fleet-settings.sh` writes effort `medium` unless you pass `--effort`. Raise it only for a reason in
your notes (size alone is not one): it costs time and tokens. Choose the model by the task:

| Kind of work | Model | Effort |
| --- | --- | --- |
| Docs or skill text that follows a decided ADR; a small, clear fix | Sonnet 5.6 | medium |
| Ordinary feature or bug fix | Sonnet 5.6 | medium |
| Hard, cross-cutting, or after a failed attempt | Opus 5.6 | medium; on a retry high (pass `--effort high`) |
| Reviewer, ordinary ticket | Sonnet 5.6 | high (pass `--effort high`) |
| Reviewer, large or risky ticket (depth L) | Opus 5.6 | high (pass `--effort high`) |
| Research and lookups (`researcher`) | Haiku 5.5 | medium |

## Review

Start the reviewer with the worker: a `pd-bot:pd-review` session with the same brief. The worker
gets the full `review-result`, so test output stays out of your context, and goes on after `changes`
without you: send `findings` only for what you must decide. A new head needs a new review. Before
you open the PR, check that the pass is for the head the worker reported. You decide a disputed
finding with the advisor's help, not alone.
Once the final check starts (the full check on the head about to pass, or CI on the PR), a new ask from
the owner is its own ticket, said in one line, unless they say plainly it belongs in this one. A defect
in the ticket's own work, or a change on main to what "done" means, is no new ask and reopens it.

## When a task fails

Read the evidence yourself first: often the brief was wrong or missed a fact. Retry a few times,
with what was missing: a better brief, a stronger model or more effort. A `pd-bot:advisor` question
(Opus 5.6) is cheap; a `pd-bot:pd-advise` session on Fable 5.2 in its own workspace is for a problem
the Opus advice did not unblock or a high-stakes design call. After that, ask the owner one specific
question with the evidence, the options and your recommendation. Waiting never counts as approval.
Always answer an agent that sent `escalate`.

## Delivering

Unless the mode is `local`: push from the worker's checkout
(`git -C <checkout> push -u origin <branch>`, never force) and open the PR with
`gh pr create --head <branch> --base <base>`, using the body sections of
`pd-bot:pd-finishing-a-development-branch`. For a UI change, attach the worker's screenshots (and,
for a slice, the `pd-verify` stills) as its `references/ui-evidence.md` says before you report the
PR; a UI report with no screenshot paths goes back to the worker. Link the PR on the ticket with the
recipe's `Link PR` line. Where there is CI, wait until every check passed on the reviewed head: read
each one, because a cancelled or missing job is no pass and `gh pr checks` exits 0 for a cancelled one.

- Base `feat/*`: once the review passed, and CI where it runs on that PR, merge with a plain `gh pr merge <n>`. A
  fix where the worker decided a requirement the ticket left open waits for the owner instead. Before
  the branch goes to `main`, `milestone.md`'s full check applies, also when it holds a single ticket.
- Any other base: the owner merges, through the merge guard's prompt; you never merge it.

When the base moves after the pass, a round per commit is waste (38 minutes in one run), but a
decision that landed there can change what "done" means (twice in that run):

- Right before the merge, or before you ask the owner for it, read what landed in the ticket's spec,
  prototype or design source since the brief's base SHA. If it changes "done", update the brief and
  open the ticket again with `findings`; its review then covers the changed `done_when` too.
- No such change, no conflict, no file changed on both sides, and CI checks the merge result: go on.
- Otherwise the worker (resumed if stopped) merges the base in, once, now and not at each move; the
  reviewer checks it as `test-scope.md` says for such a head, and gives a verdict for it.

## Final report

Lead with the outcome. Per ticket: state, PR, CI, review rounds, what nobody verified, open owner
decisions. Then cost (the run's usage file and `podbay-dev usage`), sessions still running (normally
none) and workspaces kept, each with its reason, workspaces removed, and the `freed` line of the
Rust clean-up.

This session is then spent: end the report with "Next run: a fresh session" and how to get one
(`podbay.md`, A fresh orchestrator), and write that line in the notes.
