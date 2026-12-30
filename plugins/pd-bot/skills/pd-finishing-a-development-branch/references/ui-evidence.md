# UI evidence on the PR

A UI change (a touched `.tsx`, `.jsx`, `.vue`, `.svelte`, `.css`, `.scss` or `.html` file, or an FE
ticket) gets before and after screenshots of each screen that renders a touched file. Take them from
the running app, or a headless browser with mock data; when none can be made, ask the owner. Look at
each image first: no real personal data, secrets, emails or private session text (mock data on a
public repo).

Attach them after `gh pr create` with `gh pr comment <n> --attach <file>`, which needs gh 2.99.0 or
newer. Before you create the PR, check that `gh pr comment --help` lists `--attach`; when it does not,
look for a newer gh on the machine or tell the owner, rather than leaving the PR without screenshots.

A branch built from an owner-confirmed behavior table also shows its `pd-verify` run on the PR head,
with the stills attached the same way, and next to each a reference still of the prototype when the run
took one:

| id | observable result | result | still | prototype |
|---|---|---|---|---|
| B1 | <the row's observable result> | PASS | <image> | <image, or none> |

A screenshot never decides pass or fail: the result comes from the run's assertion. The prototype is a
standalone page, so pixel differences are expected.
