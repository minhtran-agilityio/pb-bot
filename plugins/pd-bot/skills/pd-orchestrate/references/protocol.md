# Fleet protocol v2

The shape of the messages between sessions, not how anyone works.

## Messages

`SendMessage` to the session title the `assign` gives. The first line of every message is

```
[pd-msg v2] <type> <run>/<ticket> <from-role>
```

`<from-role>` is `orchestrator`, `worker`, `reviewer`, `tester` or `advisor`. The body is plain text.

| Type | From → to | Body |
|---|---|---|
| `assign` | orchestrator → any | the role's skill, checkout, path of the brief (below), session names, and what only that role needs (a reviewer: is the ticket risky) |
| `question` | any → orchestrator | one question, the options you see, the one you recommend |
| `answer` | orchestrator → asker | the answer, and whether the owner gave it |
| `advise-request` | orchestrator → advisor | the problem (below, "Advice") and who to answer |
| `review-request` | worker → reviewer | checkout path, branch, base ref, head SHA, the targeted tests with a reason for each, new `known_base_failures` |
| `review-result` | reviewer → worker and orchestrator | to the worker, the full result (below); to the orchestrator, the verdict, its head SHA, what it must decide, what was not checked |
| `report` | worker → orchestrator | once, after the pass: branch, head SHA, own decisions, questions for the owner, what nobody verified and why, other work left alone, new `known_base_failures`; for a UI change, the design decision table, the screenshot paths and differences from the brief's picture; for a behavior table, each row's test and the failing run you saw before the code |
| `advise-result` | advisor → orchestrator | the solution (below, "Advice") |
| `findings` | orchestrator → worker | after a review, only your decisions (the worker has the result); after CI, the failing job and its cause. The ticket is open again |
| `escalate` | any → orchestrator | why you stopped, what you tried with its output; then wait for an answer |
| `feature-test-request` / `feature-test-result` | orchestrator ↔ tester | `milestone.md` |

Until the pass, worker and reviewer talk to each other; the orchestrator gets only a `question` or an
`escalate` from the worker. Each session ends its part with a message, which wakes the receiver, so
nobody polls. All sessions are on one machine: a reviewer fetches from the worker's checkout path.

## The brief

One file, `specs/<run>-<ticket>/brief.md`, the same bytes in the worker's and the reviewer's checkout.
It states the outcome; the session picks its method.

- `objective`: the outcome, in a sentence.
- `context`: the ticket verbatim, the owner's answers, base (with SHA), branch, what you learned.
- `done_when`: outcomes and checks a person could run or read.
- `tests`: the targeted and the full command, who runs the full check, the known-failures file.
- `scope`: the changes needing the owner's yes that this ticket approves, or "none"; any check no
  session can run (such as macOS) and its nearest stand-in.

## Review result

`pass` or `changes` and the head SHA checked; each `done_when` item with the command (and its exit
code) or `file:line` that shows it; each finding with severity (critical, high, medium, low), evidence
and what would close it; and what was not checked. A result is valid for its head only.

A ticket is risky when it touches login, sessions, permissions, payments, secrets, personal data, bulk
or irreversible deletion, or a path under `hooks/`, `scripts/`, `.github/`, `migrations/` or a settings
file, or what the project file's `Risky here` names. Its reviewer also runs a security review and lists
the findings.

## Advice

For one problem the orchestrator cannot solve. The advisor session has a workspace of its own and no skill:
the `assign` gives it the path of this file.

- **Request**: the problem and what a good outcome looks like; what was tried and how each attempt failed, with
  its output; the files, branches and checkouts; the constraints; what is ruled out. The advisor asks one
  `question` for what is missing and goes on.
- **Work**: the attempts are evidence, not a frame: check first that the problem is the one the orchestrator
  thinks it is, and see the failure yourself on the commit it names. Prove the answer with the smallest prototype
  on a scratch branch, and let a fresh `pd-bot:advisor` agent try to break it.
- **Result**, for a reader who was not there: the answer in two or three sentences; why the attempts failed; the
  change, concrete enough to become a brief, with the prototype's branch and commit; the command that shows it
  works and its output; alternatives; what is not verified and what would show it wrong. With no good solution,
  name the constraint the owner would have to relax.
- **Limits**: do not commit to the run's branches, push, open a PR or ticket, merge, take over the ticket, or
  message its workers. Do not run scripts from outside sources.
