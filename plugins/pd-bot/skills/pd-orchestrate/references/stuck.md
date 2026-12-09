# When something is stuck

Part of `pd-bot:pd-orchestrate`.

Stuck means: the same check failed twice after a fix; a worker and a reviewer used their 3 rounds;
an agent sent `escalate`; a session is silent past its budget; or you have tried two different
approaches yourself. `fleet-run.py next` prints `stuck` after 3 fix cycles, and `fail --task <t>
--code <CODE>` counts a failed attempt. Two failures with the same code make `next` advise a call
to the advisor. When you ask the advisor, `admit --role advisor` first; the answer goes in the log
as an `effect --kind advisor`. Climb one step at a time:

1. **Think.** Read the evidence yourself: the `escalate` body carries the attempts and their
   output. Often the brief was wrong or a fact was missing: fix the brief and assign again, with a
   stronger model if the first one lacked depth.
2. **Advisor, in process.** One question to the `pd-bot:advisor` agent (Opus 5.5, read-only), with
   the facts and what was tried. For a disputed finding its verdict is `accept`, `fix` or `owner`.
   When the escalating agent already asked this advisor and says so, that answer counts as this
   step; do not ask the same question again.
3. **Advisor session on Fable 5.2.** When the Opus advice did not unblock the work: make a new
   workspace, start a session there, set its model to `claude-fable-5-2`, and send an
   `advise-request` with "Follow the `pd-bot:pd-advise` skill", your session name, and the brief
   that skill describes, including the checkout path and branch that hold the failing commit. It
   researches, may build a prototype, and returns a solution. Go straight to this step, without
   step 2, only for a high-stakes architecture decision or when the owner asks.
   You stay the decider: check the solution's key claims, stop the advisor session when no
   question is left, then write a new brief (`run.md`, the
   exception to "no steps") for the same worker when its context still helps, or for a new one.
4. **Owner.** A decision only a human can make, or nothing above worked. Bring the evidence, the
   options and your recommendation, as one question. Record it with `ask --task <t> --question ...
   --action ... --deadline 7d`: the task is `needs_you`, and `next` shows the deadline. After the
   deadline the task is `dead_letter`; nothing is approved by waiting. The owner's answer is
   `unblock --answer ...`; `close` ends the task.

Only an advisor or the owner may accept an open finding. It stays in the receipt with
`accepted_by`, and you list it for the owner before the merge. You do not accept one yourself.

An agent that sent `escalate` waits. Always answer it: an `answer`, a new `assign`, or a message
that the ticket is closed.
