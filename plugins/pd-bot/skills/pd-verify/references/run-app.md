# Run the app: Start config, Login, Browser steps

## Start config

`verify.config.json` (at the repo root, or the path the prompt or the `Verify:` row names) is only for a
behavior table, or a `Verify:` row that starts a service or calls HTTP. Other runs never read, create or
commit it.

- **Behavior table**: use an existing config only. Never infer, write or commit one.
- **`Verify:` row** with no config: infer the start recipe from the README, `package.json` or `Makefile`,
  write it and commit it on the ticket branch. Never write or use one with an empty `baseUrl` or
  `startCommand`: if it cannot be inferred, report BLOCKED and write no file.

Keys: `baseUrl`, `startCommand`, `loginEnv` (the NAMES `VERIFY_USER` and `VERIFY_PASSWORD`), and an
optional `env` that maps an app variable to a `$VERIFY_*` name, for example
`{"APP_USER": "$VERIFY_USER", "APP_PASSWORD": "$VERIFY_PASSWORD"}`; each value must match
`^\$VERIFY_[A-Z_]+$`. The file holds names and placeholders only, never a value.

Export a free `PORT` when `baseUrl` has `${PORT}` (such as `http://127.0.0.1:${PORT}`; substitute the
value before you use it) and each resolved `env` entry. Start `startCommand` in the background, wait for
`baseUrl`, and stop it after. Pick the port with bash (zsh has no `/dev/tcp`, so keep the `bash -c`); an
empty `PORT` means none is free: BLOCKED.
`export PORT=$(bash -c 'for p in $(seq 4100 4199); do (: </dev/tcp/127.0.0.1/$p) 2>/dev/null || { echo $p; exit; }; done')`

## Login

Once, before captured steps: fill the login form with `browser_fill_form` from `VERIFY_USER` and
`VERIFY_PASSWORD`, then `browser_click` submit. Never pass the password through
`browser_run_code_unsafe`. Save `storageState` to `.playwright-mcp/storage-state.json` (gitignored),
nowhere else.

If a variable is unset, report BLOCKED; never guess or invent a password for a real or staging account.
The one exception is throwaway credentials, created in your own shell (for example
`export VERIFY_PASSWORD=$(openssl rand -hex 16)`) only when all three hold:

- `VERIFY_USER` and `VERIFY_PASSWORD` are unset;
- the stage starts the server itself with `startCommand`, on throwaway data, and stops it;
- the `Verify:` row, the owner-confirmed behavior table section of the brief, or a Confirmed decisions
  comment says `throwaway credentials OK`. No code enforces this consent: the rule is yours to keep.

The password is random and lives for one run. Never write it to a file, the PR or the config.

## Browser steps

For each row of the behavior table (set up its precondition, do its action, assert its observable result)
or each step in the `Verify:` row:

1. `browser_navigate` to the page and `browser_snapshot` it.
2. `browser_run_code_unsafe` with an assertion on exact text or a selector. A false assertion throws and
   the step fails.
3. `browser_take_screenshot` into `.playwright-mcp/<ticket>/`, named by row id or step number (`B3.png`).
   In a worktree the tool refuses the path; use `page.screenshot({ path })` in `browser_run_code_unsafe`.

After the last step, count the errors in `browser_console_messages`. In a `Verify:` row run, one or more is
a fail. In a behavior table run, report the count; it fails only a row that asserts on it, because pass or
fail comes from the rows the owner confirmed.
