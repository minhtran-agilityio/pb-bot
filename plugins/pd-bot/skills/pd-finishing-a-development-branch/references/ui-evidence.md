# UI evidence on the PR

A UI change (a touched `.tsx`, `.jsx`, `.vue`, `.svelte`, `.css`, `.scss` or `.html` file, or an FE
ticket) gets before and after screenshots of each screen that renders a touched file, so the
reviewer sees what users will see. Take them from the running app, or a headless browser with mock
data; when none can be made, ask the owner. Look at each image first: no real personal data,
secrets, emails or private session text (mock data on a public repo). After `gh pr create`:

- gh 2.99.0 or newer: `gh pr comment <n> --attach <file>`.
- Older gh: add the images to the `pr-evidence` branch under `pr-<n>/` with git plumbing (never on
  the ticket branch, never force-push), then post one comment with a before/after table:
  ```bash
  PARENT=""
  if git fetch -q origin pr-evidence; then
    PARENT=$(git rev-parse FETCH_HEAD)   # the branch may not exist yet: then PARENT stays empty
  fi
  export GIT_INDEX_FILE=$(mktemp -u)
  if [ -n "$PARENT" ]; then
    git read-tree "$PARENT"
  fi
  git update-index --add --cacheinfo 100644,$(git hash-object -w <file>),pr-<n>/<name>   # once per file
  T=$(git write-tree)
  rm -f "$GIT_INDEX_FILE"
  unset GIT_INDEX_FILE
  if [ -n "$PARENT" ]; then
    C=$(git commit-tree "$T" -p "$PARENT" -m "Evidence for PR #<n>")
  else
    C=$(git commit-tree "$T" -m "Evidence for PR #<n>")
  fi
  git push origin "${C}:refs/heads/pr-evidence"
  ```
  On a non-fast-forward push, fetch and run it again. Pin each image URL to `$C`:
  `https://raw.githubusercontent.com/<owner>/<repo>/<C>/pr-<n>/<name>`, and check one returns 200.

## Behavior table

A branch built from an owner-confirmed behavior table (`pd-shape` slice mode) also shows the
`pd-verify` run of that table on the PR head: one row per id with PASS or FAIL and its still, the
way the before/after images are attached above. When `specs/<slug>/prototype.html` gave a reference
still of the same state, put it next to the real one:

| id | observable result | result | still | prototype |
|---|---|---|---|---|
| B1 | <the row's observable result> | PASS | <image> | <image, or none> |

The result comes from the run's assertion, not from comparing the two images: the prototype is a
standalone page, not the real app, and pixel differences are expected.

A screenshot is evidence for the reviewer; it never decides pass or fail.
