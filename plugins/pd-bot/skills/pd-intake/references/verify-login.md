# Verify login check

Run this when a `Verify:` row, a behavior table row or the acceptance text logs in: log in, sign in, a dashboard behind
a login, `VERIFY_USER`, `VERIFY_PASSWORD`, password, credentials.

Check only the variables the row needs (both when it only says login), one read-only check each;
the exit code is the answer (0 set, 1 unset). Exit 1 is the answer "unset",
not an error of the tool, so do not retry it or debug it with `echo`, `env`, `printenv` or `.env`:

```bash
test -n "$VERIFY_USER"
test -n "$VERIFY_PASSWORD"
```

One set and one unset counts as unset.

Never print a value. Never read, grep or list `.env` or any secrets file. This is a rule in the text only: the repo
`settings.json` denies `Read` of `.env`, but not `Grep`, `Glob` or `ls`, so it is yours to keep.

## A variable is unset

It is one of the CONFIRM questions. Offer, in this order:

1. Use throwaway credentials for a local test server (recommended).
2. The owner sets the variables, then the run starts.
3. Skip the login steps of the `Verify:` row.

The accepted answer goes into the Confirmed decisions comment, so the run does not stop later.

In `Mode: auto`, take answer 1, record it in `decisions[]` with `needs_review: true`, and write
"throwaway credentials OK" in it: the verify stage creates throwaway values only when that consent
is written down (`plugins/pd-bot/skills/pd-verify/references/config.md`).
