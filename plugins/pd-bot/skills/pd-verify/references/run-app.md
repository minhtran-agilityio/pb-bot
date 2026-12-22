# Run the app: Start config, Login, Browser steps

Read this before Start config, Login or Browser steps. Skip it for tickets that start no service and call no HTTP.

## Start config

Only a behavior table, or a `Verify:` row that starts a service or calls HTTP, uses the config
`verify.config.json` (at the repo root, or the path the prompt or the `Verify:` row names). Others
skip Start config and Login, and never read, create or commit it.

A behavior table run uses an existing config only: never infer, write or commit one. Read it (step 1), then go to step 4.

1. Read the config.
2. If it does not exist, infer the start recipe from the README, `package.json`, or `Makefile`, and
   write it. Never write or use a config with an empty `baseUrl` or `startCommand`: if it cannot be
   inferred, report BLOCKED and write no file.
3. Commit a file you wrote on the ticket branch.
4. Export a free `PORT` when `baseUrl` has `${PORT}`, and each `env` entry; resolve `$VERIFY_*`. Start
   `startCommand` in the background, wait for `baseUrl`, stop it after.

### Keys

`baseUrl`, `startCommand`, `loginEnv` (the NAMES `VERIFY_USER` and `VERIFY_PASSWORD`), and an optional
`env`. The file holds names and placeholders only, never a value.

`env` maps an app variable to a `$VERIFY_*` name, for example
`{"APP_USER": "$VERIFY_USER", "APP_PASSWORD": "$VERIFY_PASSWORD"}`. Each value must match
`^\$VERIFY_[A-Z_]+$`; export each app variable with the value of the variable it names.

### Free port

Pick it with bash; no Python is needed. zsh has no `/dev/tcp`, so keep the `bash -c`:
`export PORT=$(bash -c 'for p in $(seq 4100 4199); do (: </dev/tcp/127.0.0.1/$p) 2>/dev/null || { echo $p; exit; }; done')`.
It takes the first port from 4100 to 4199 that nothing listens on. An empty `PORT` means none is
free: report BLOCKED with that reason. `baseUrl` holds the placeholder, such as
`http://127.0.0.1:${PORT}` (substitute the value before you use it), and `startCommand` reads `PORT`.

## Login

Once, before captured steps:

1. Open the login page. Fill the form with `browser_fill_form` from `VERIFY_USER` and `VERIFY_PASSWORD`, then `browser_click` submit. Never pass the password through `browser_run_code_unsafe`.
2. Save `storageState` to `.playwright-mcp/storage-state.json` (gitignored), nowhere else.
3. Run captured steps signed in.

If a variable is unset, report BLOCKED unless throwaway credentials are allowed. Never guess a password.

### Throwaway credentials

Create them in your own shell, for example `export VERIFY_PASSWORD=$(openssl rand -hex 16)`, only when:

- `VERIFY_USER` and `VERIFY_PASSWORD` are unset;
- the stage starts the server itself with `startCommand`;
- the `Verify:` row, the owner-confirmed behavior table section of the brief, or a Confirmed
  decisions comment says `throwaway credentials OK`.

Otherwise report BLOCKED. The password is random, lives for one run, and protects a server on
throwaway data that the stage started and stops. Never write it to a file, the PR or the config.
No code enforces the consent: the rule is yours to keep. Real or staging accounts keep
owner-supplied variables: never invent them.

Typing it with `browser_fill_form` is accepted for this case only. Never pass it through
`browser_run_code_unsafe`.

## Browser steps

For each row of the behavior table (set up its precondition, do its action, assert its observable
result) or each step in the `Verify:` row:

1. `browser_navigate` to the page.
2. `browser_snapshot` it.
3. `browser_run_code_unsafe` with an assertion on exact text or a selector. A false assertion
   throws and the step fails.
4. `browser_take_screenshot` into `.playwright-mcp/<ticket>/`, named by row id or step number (`B3.png`). In a worktree
   the tool refuses the path; use `page.screenshot({ path })` in `browser_run_code_unsafe`.

After the last step, call `browser_console_messages` and count the errors. In a `Verify:` row run,
one or more is a fail. In a behavior table run, report the count; it fails only a row that asserts
on it, because pass or fail comes from the rows the owner confirmed.
