# Tracker: Tazko

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/tracker/README.md`). Commands checked with
`tazko --help` on 2026-12-19. Never run `tazko auth token`: it prints a secret.

- Ticket id: the card id, letters, digits, `_` and `-` only (`tazko card view` also takes a title, but titles change and
  can hold shell characters).
- Read: `tazko card view <card> --json`
- Comment: `tazko card comment <card> "$(cat <file>)"`, after the owner saw the file. Never the text itself in the
  command: the shell would run a backtick or `$` in it.
- Link PR: a comment with `PR: <url>`, because `tazko card link` joins two cards, not a card and a URL. Put the card id in
  the PR body.
- Create (optional): `tazko card create --board <board> --list <list> "$(cat <title file>)"`, then the body (for a
  slice, the behavior table) as a comment, because `create` takes a title and no body. Board: <board>. List for new
  cards: <list>.
- List (optional): `tazko card list --board <board> --list <list> --json`, the open cards of one list.
