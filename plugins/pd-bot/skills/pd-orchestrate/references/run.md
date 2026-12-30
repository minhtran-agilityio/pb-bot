# Running the tickets

**Notes.** Append a dated line to `notes.md` for whatever a successor needs: goal, base, start time
(`date -u +%FT%TZ`); each task's brief path, attempts and outcome; PR states; every session change
(`session <title> <checkout> <role> <model> <ticket> assigned|reported|stopped`); open owner questions and the answers,
verbatim; workspaces kept and why. Read them before you push, open a PR or start a session, so nothing happens twice.

## Splitting

- Tickets that change the same files or need each other's code run in sequence, or the later one is stacked on the
  earlier branch, which is then its base everywhere, the PR included.
- One ticket per worker context, also when several share a PR: one worker with three screens compacted four times.
- Before parallel work, the briefs hand out what git does not flag as a conflict: the next migration and list numbers,
  and one writer or an order for each hot file.
- Before each session, check `free -g`, `df -h`, `nproc`, `uptime` and `podbay-dev ls` (other people's sessions count):
  one is a full clone plus builds of several GB. When it is tight, wait for one to finish. On a usage-limit line, stop
  assigning and tell the owner when it resets.
- Author and reviewer are sessions, not subagents: they wait for test runs and each other, and a subagent's cache lasts
  five minutes (a session's an hour on a subscription) unless the project sets `"subagentPromptCacheTtl": "1h"`. A
  subagent is for a bounded lookup or a mechanical edit, with its own scratch folder: one overwrote another's files.
- Start research after the owner's first answers, which can replace its input.

## The brief you send

One file per ticket, shaped as in `protocol.md`:

- `tests` names who runs the full check (`pd-work/references/test-scope.md`): read whether a CI config runs it on a PR
  into this ticket's base, and which part. It is never a `done_when` item: worker and reviewer each run those, which took
  26 of one ticket's 33 minutes. Before the first one, `command -v` its tools; report a missing one.
- `tests` also names the known-failures file (test name, base SHA, failure line), tracked or in `localFiles`. Start it
  before the first review. You add each proven base failure, and each test a `review-result` names as `load-dependent`
  (it failed in the full check and passed alone), marked so.
- `done_when` holds what a reviewer can observe, not commit counts; a text change names the file and section. For a slice
  it is the behavior table, verbatim, and a session other than the worker runs that table with `pd-bot:pd-verify`, blind
  to the plan and the diff.
- A UI change asks for before and after screenshots in `specs/<slug>/evidence/` of the worker's checkout (a stop can clear
  its scratchpad). Put a picture of each changed screen or state next to the brief, from the prototype, the design or an
  image the owner gave, or say there is none. Say that a difference from a picture is no failure by itself: the
  `done_when` decides.
- A session that builds Rust keeps `CARGO_TARGET_DIR` unset or inside its workspace, or reports the folder.

Brief and pictures go to the worker's and the reviewer's checkout at the same path; when they change, copy them again and
tell both. A slice's `specs/<slug>/`, with `prototype.html`, goes to the worker and the verifier. A prototype that
`.claude/pd-bot.json` names is tracked: copy only the slice's brief, and give the file's path and commit SHA in yours.

Choose the model by the task. More effort costs time and tokens and needs a reason in your notes (size alone is not one).

| Kind of work | Model | Effort (`--effort`, default medium) |
| --- | --- | --- |
| Docs or skill text that follows a decided ADR; an ordinary feature or bug fix | Sonnet 5.6 | medium |
| Hard, cross-cutting, or after a failed attempt | Opus 5.6 | medium; high on a retry |
| Reviewer, ordinary ticket | Sonnet 5.6 | high |
| Reviewer, large or risky ticket (size L) | Opus 5.6 | high |
| Research and lookups (`researcher`) | Haiku 5.5 | medium |

## Review

Start the reviewer (`pd-bot:pd-review`) with the worker, on the same brief. After `changes` the worker goes on without
you: send `findings` only for what you must decide. Decide a disputed finding with the advisor, not alone. A new head
needs a new review: before you open the PR, check that the pass names the head the worker reported.

Once the last check runs (the full check on the head about to pass, or CI on the PR), a new ask from the owner is its own
ticket, said in one line, unless they say plainly it belongs here. A defect in the ticket's own work, or a change on main
to what "done" means, is no new ask and reopens it.

**A failed task, or three rounds without a pass.** Read the evidence yourself: often the brief missed a fact. Retry a few
times with a better brief, a stronger model, more effort, or a cheap question to the `pd-bot:advisor` agent. An advisor
session on Fable 5.2 (`advice.md`) is for a problem that did not unblock, or a high-stakes design call. After that, ask
the owner one specific question with the evidence, the options and your recommendation. Waiting never counts as approval.
Always answer an `escalate`.

## Delivering

Unless the mode is `local`, push from the worker's checkout (`git -C <checkout> push -u origin <branch>`) and open the PR
(`gh pr create --head <branch> --base <base>`) with the body of `pd-bot:pd-finishing-a-development-branch`; the worker's
own choices go under Decisions. Before you report it, attach a UI change's screenshots and a slice's `pd-verify` stills
(`pd-finishing-a-development-branch/references/ui-evidence.md`); a UI report without screenshot paths goes back to the
worker. Link the PR on the ticket (recipe, `Link PR`). Where there is CI, read every check on the reviewed head: a
cancelled or missing job is no pass, and `gh pr checks` exits 0 for a cancelled one.

- **Base `feat/*`**: after the pass, and CI where it runs on that PR, merge with a plain `gh pr merge <n>`. A fix where
  the worker decided a requirement the ticket left open waits for the owner instead. Before the branch goes to `main`,
  also with a single ticket, the full check runs on its tip.
- **Any other base**: the owner merges, through the merge guard's prompt. You never do.

**The base moved after the pass.** A round per commit is waste (38 minutes in one run), but a decision that landed there
can change what "done" means (twice in that run). Right before the merge, or before you ask the owner for it, read what
landed in the ticket's spec, prototype or design source since the brief's base SHA:

- It changes "done": update the brief and reopen the ticket with `findings`; its review covers the changed `done_when`
  too.
- It does not, nothing conflicts, no file changed on both sides, and CI checks the merge result: go on.
- Otherwise the worker (resumed if stopped) merges the base in, once, and the reviewer gives a verdict for that head.

## Final report

Lead with the outcome. Per ticket: state, PR, CI, review rounds, what nobody verified, open owner decisions. Then cost
(the run's usage file, `podbay-dev usage`), sessions still running (normally none), workspaces removed, or kept and why,
the Rust clean-up's `freed` line, and up to three lines on what slowed the workers and which skill text to change. End it,
and the notes, with "Next run: a fresh session" and how to get one (`podbay.md`).
