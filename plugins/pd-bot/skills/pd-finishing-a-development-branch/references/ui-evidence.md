# UI evidence on the PR

A UI change (a touched `.tsx`, `.jsx`, `.vue`, `.svelte`, `.css`, `.scss` or `.html` file, or an FE
ticket) gets before and after screenshots of each screen that renders a touched file, so the
reviewer sees what users will see. Take them from the running app, or a headless browser with mock
data; when none can be made, ask the owner. Look at each image first: no real personal data,
secrets, emails or private session text (mock data on a public repo).

Attach them after `gh pr create` with `gh pr comment <n> --attach <file>`, which needs gh 2.99.0 or
newer. Before you create the PR, check that `gh pr comment --help` lists `--attach`; when it does
not, look for a newer gh on the machine or tell the owner, rather than leaving the PR without its
screenshots.

## Behavior table

A branch built from an owner-confirmed behavior table (`pd-shape` slice mode) also shows the
`pd-verify` run of that table on the PR head: one row per id with PASS or FAIL and its still,
attached as above. When the prototype (the `prototype` file of
`.claude/pd-bot.json`, else `specs/<slug>/prototype.html`) gave a reference still of the same state,
put it next to the real one:

| id | observable result | result | still | prototype |
|---|---|---|---|---|
| B1 | <the row's observable result> | PASS | <image> | <image, or none> |

The result comes from the run's assertion, not from comparing the two images: the prototype is a
standalone page, not the real app, and pixel differences are expected.

A screenshot is evidence for the reviewer; it never decides pass or fail.
