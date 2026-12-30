# Run the app

## Config

`verify.config.json` (at the repo root, or the path the prompt or the row names) is only for a behavior table, or a
`Verify:` row that starts a service or calls HTTP. Other runs never read, create or commit it.

- **Behavior table**: use an existing config only. Never infer, write or commit one.
- **`Verify:` row** with none: infer the start recipe from the README, `package.json` or `Makefile`, write it and commit
  it on the ticket branch. With no `baseUrl` or `startCommand` to infer, report BLOCKED and write no file.

Keys: `baseUrl`, `startCommand`, `loginEnv` (the names `VERIFY_USER` and `VERIFY_PASSWORD`), and an optional `env` that
maps an app variable to a `$VERIFY_*` name, such as `{"APP_USER": "$VERIFY_USER"}`; each value must match
`^\$VERIFY_[A-Z_]+$`. The file holds names and placeholders, never a value.

Export each resolved `env` entry, and a free `PORT` when `baseUrl` has `${PORT}` (substitute the value before you use
it; empty means none is free: BLOCKED). zsh has no `/dev/tcp`, so keep the `bash -c`:
`export PORT=$(bash -c 'for p in $(seq 4100 4199); do (: </dev/tcp/127.0.0.1/$p) 2>/dev/null || { echo $p; exit; }; done')`
Start `startCommand` in the background, wait for `baseUrl`, and stop it after.

## Login

Once, before captured steps: fill the form with `browser_fill_form` from `VERIFY_USER` and `VERIFY_PASSWORD`, then
`browser_click` submit. Never pass the password through `browser_run_code_unsafe`. Save `storageState` to
`.playwright-mcp/storage-state.json` (gitignored), nowhere else.

A variable is unset: BLOCKED; never guess a password for a real or staging account. The one exception is throwaway
credentials for one run, random, created in your own shell (`export VERIFY_PASSWORD=$(openssl rand -hex 16)`) and never
written to a file, the PR or the config, when all three hold:

- both variables are unset;
- you start the server yourself with `startCommand`, on throwaway data, and stop it;
- the `Verify:` row, the brief's owner-confirmed behavior table section or a Confirmed decisions comment says
  `throwaway credentials OK`. No code enforces this consent: the rule is yours to keep.

## Browser steps

For each row (set up its precondition, do its action) or each step of the `Verify:` row:

1. `browser_navigate` to the page and `browser_snapshot` it.
2. `browser_run_code_unsafe` with an assertion on exact text or a selector; a false one throws, and the step fails.
3. `browser_take_screenshot` into `.playwright-mcp/<ticket>/`, named by row id or step number (`B3.png`). In a worktree
   the tool refuses the path: use `page.screenshot({ path })` in `browser_run_code_unsafe`.

At the end count the errors in `browser_console_messages`. In a `Verify:` row run, one or more is a fail. In a table run
they fail only a row that asserts on them, because pass or fail comes from the rows the owner confirmed.
