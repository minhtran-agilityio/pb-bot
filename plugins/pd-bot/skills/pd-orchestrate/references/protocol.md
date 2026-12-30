# Fleet protocol v2

The shape of what sessions on one machine send each other, with `SendMessage` to the title the `assign` gives. The first
line is

```
[pd-msg v2] <type> <run>/<ticket> <from-role>
```

with `<from-role>` `orchestrator`, `worker`, `reviewer`, `tester` or `advisor`. A message wakes its receiver: nobody
polls.

| Type | From → to | Body |
|---|---|---|
| `assign` | orchestrator → any | the role's skill (an advisor: the path of `advice.md`), checkout, brief path if there is one, session names, what only that role needs (a reviewer: is the ticket risky) |
| `question` | any → orchestrator | one question, the options, the one you recommend |
| `answer` | orchestrator → asker | the answer, and whether the owner gave it |
| `review-request` | worker → reviewer | checkout path, branch, base ref, head SHA, the targeted tests with a reason for each, changed files with no test, new `known_base_failures` |
| `review-result` | reviewer → worker and orchestrator | to the worker, the full result (below); to the orchestrator, the verdict, its head SHA, what it must decide, each `load-dependent` test with its evidence, what was not checked |
| `report` | worker → orchestrator | once, after the pass, only what the review result does not say: branch, head SHA, own decisions, questions for the owner, what nobody verified and why, other work left alone, new `known_base_failures`. UI change: the design decision table, screenshot paths, differences from the brief's picture. Behavior table: each row's test and the failing run you saw before the code |
| `findings` | orchestrator → worker | the ticket is open again: after a review, only your decisions; after CI, the failing job and its cause |
| `escalate` | any → orchestrator | why you stopped, what you tried with its output; then wait for the answer |
| `advise-request`, `advise-result` | orchestrator ↔ advisor | `advice.md` |
| `feature-test-request`, `feature-test-result` | orchestrator ↔ tester | `milestone.md` |

Until the pass the orchestrator gets only a `question` or an `escalate`: each message makes it re-read its whole context.

## The brief

One file, `specs/<run>-<ticket>/brief.md`, the same bytes in the worker's and the reviewer's checkout. It states the
outcome; the session picks its method.

- `objective`: the outcome, in a sentence.
- `context`: the ticket verbatim, the owner's answers, base (with SHA), branch, what you learned.
- `done_when`: outcomes and checks a person could run or read.
- `tests`: the targeted and the full command, who runs the full check, the known-failures file.
- `scope`: the changes needing the owner's yes that this ticket approves, or "none"; any check no session can run (such
  as macOS) and its nearest stand-in.

## Review result

`pass` or `changes`, valid only for the head SHA it names; each `done_when` item with the command and exit code, or the
`file:line`, that shows it; each finding with severity (critical, high, medium, low), evidence and what would close it;
what was not checked.

**Risky** is a ticket that touches login, sessions, permissions, payments, secrets, personal data, bulk or irreversible
deletion, a path under `hooks/`, `scripts/`, `.github/`, `migrations/` or a settings file, or what the project file's
`Risky here` names. Its reviewer also runs a security review and lists the findings.
