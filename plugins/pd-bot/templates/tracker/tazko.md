# Tracker: Tazko

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/tracker/README.md`).
Commands checked with `tazko --help` on 2026-12-19. Never run `tazko auth token`: it prints a secret.

- Ticket id: the card id, letters, digits, `_` and `-` only (`tazko card view` also takes a title,
  but titles change and can hold shell characters).
- Read: `tazko card view <card> --json`
- Comment: write the text to a file, show the owner the file, then
  `tazko card comment <card> "$(cat <file>)"`. Never put the text itself in the command: a table
  or ticket text can hold a backtick or `$`, which the shell would run inside double quotes.
- Link PR: a comment with the PR URL, `tazko card comment <card> "$(cat <file>)"` with `PR: <url>`
  in the file, because `tazko card link` joins two cards, not a card and a URL. Put the card id in
  the PR body.
- Create (optional): write the title to a file, then
  `tazko card create --board <board> --list <list> "$(cat <file>)"`, and post the body (for a
  slice, the behavior table) as a comment, because `create` takes a title and no body.
  Board: <board>. List for new cards: <list>.
- List (optional): `tazko card list --board <board> --list <list> --json`, the open cards of one
  list.
