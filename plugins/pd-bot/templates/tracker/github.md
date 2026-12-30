# Tracker: GitHub issues

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/tracker/README.md`). Never run `gh auth token`.

- Ticket id: the issue number, digits only, written `#<n>`.
- Read: `gh issue view <n> --comments`
- Comment: `gh issue comment <n> --body-file <file>` (show the owner the file first)
- Link PR: `Closes #<n>` in the PR body; GitHub links it.
- Create (optional): `gh issue create --title '<title>' --body-file <file>`
- List (optional): the open tickets of a milestone,
  `gh issue list --milestone '<name>' --state open --json number,title,labels`

Keep the single quotes and write `'` inside them as `'\''`: in double quotes the shell would expand the text.
