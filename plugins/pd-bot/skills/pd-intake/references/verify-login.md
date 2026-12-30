# Verify login check

For a `Verify:` row, a behavior table row or an acceptance text that logs in. Check only the variables
the row needs (both when it only says login), one command each. Exit 0 is set and 1 is unset, not a tool
error: do not retry it with `echo`, `env`, `printenv` or `.env`.

```bash
test -n "$VERIFY_USER"
test -n "$VERIFY_PASSWORD"
```

One set and one unset counts as unset. Never print a value. Never read, grep or list `.env` or any
secrets file: settings deny only `Read` of `.env`, so this rule is yours to keep.

A variable is unset: a CONFIRM question, with these options in this order:

1. Use throwaway credentials for a local test server (recommended).
2. The owner sets the variables, then the run starts.
3. Skip the login steps of the `Verify:` row.

The accepted answer goes into the Confirmed decisions comment, so the run does not stop later. In
`Mode: auto`, take answer 1 into `decisions[]` with `needs_review: true` and the words "throwaway
credentials OK": verify creates throwaway values only when that consent is written down
(`${CLAUDE_PLUGIN_ROOT}/skills/pd-verify/references/run-app.md`).
