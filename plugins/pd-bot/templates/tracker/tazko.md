# Tracker: Tazko

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/tracker/README.md`).
Commands checked with `tazko --help` on 2026-12-19. Never run `tazko auth token`: it prints a secret.

- Ticket id: the card id (`tazko card view` also takes a title, but titles change).
- Read: `tazko card view <card> --json`
- Comment: `tazko card comment <card> "<text>"` (one argument; show the owner the text first)
- Link PR: a comment with the PR URL, `tazko card comment <card> "PR: <url>"`, because
  `tazko card link` joins two cards, not a card and a URL. Put the card id in the PR body.
- Create (optional): `tazko card create --board <board> --list <list> "<title>"`, then the body
  (for a slice, the behavior table) as a comment, because `create` takes a title and no body.
- Board: <board>
- List: <list>
