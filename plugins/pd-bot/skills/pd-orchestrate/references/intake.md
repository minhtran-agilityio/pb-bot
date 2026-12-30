# Is this ticket ready?

A ready ticket lets a worker start without guessing what the owner wants, and tell when it is done. For several tickets,
give each to an agent, in parallel; no agent plans or implements here.

Read the ticket and the project file (what is risky and goes together here). Look up facts yourself; the owner answers
decisions. Write `specs/<slug>/intent.md` from `${CLAUDE_PLUGIN_ROOT}/templates/specs/intent.md`, the owner's request
verbatim. An agent returns that request, slug, verdict, size, dependencies, a one-sentence reason and the questions,
each with a recommended answer.

| Verdict | When | Then |
|---|---|---|
| READY | The goal fits one sentence; each acceptance criterion can be checked by a command or visible behavior; scope is clear; dependencies are done; no decision is left for a human; it has a `Verify:` row | Start it |
| CONFIRM | One to three small decisions remain | Ask each so that "yes" accepts the recommendation; the answers go on the ticket as a Confirmed decisions comment |
| GRILL | Important, or deep decisions: auth or security, data migration or deletion, a public contract, money, an irreversible action, cross-module design, the label `grill` | `pd-bot:pd-shape` with the owner |
| BLOCKED | Too large, or a dependency is missing | Propose a split, or name the dependency |

**`Verify:` row**: a line starting `Verify:` in the body or in a Confirmed decisions comment. Without one:

- The ticket states the exact check (a repro with its expected result, criteria with exact values): write that as the
  row in `intent.md` and say so. It restates the owner's words, so the ticket can still be READY.
- Otherwise it is a CONFIRM decision: draft the row as the recommended answer.

**Only a claude.ai artifact link as spec**: never open it. The ticket is not READY: ask the owner to put the spec in the
tracked prototype file or the ticket text.

**Size** guides model and effort: S small and local, M several parts or a design choice, L cross-cutting or risky. A size
the owner set (a `depth:` label or line) wins.

## A check that logs in

Test only the variables the row needs (both when it only says login), one command each: `test -n "$VERIFY_USER"`,
`test -n "$VERIFY_PASSWORD"`. Exit 1 means unset, not a tool error. Never print a value (`echo`, `env`, `printenv`) or
read, grep or list a secrets file: settings deny only `Read` of `.env`, so the rest is yours to keep. When one is unset,
ask, in this order:

1. Throwaway credentials for a local test server (recommended). Write it on the ticket as "throwaway credentials OK":
   `pd-bot:pd-verify` creates them only when that consent is written down.
2. The owner sets the variables, then the run starts.
3. Skip the login steps of the row.
