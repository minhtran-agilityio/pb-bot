# Tracker: GitHub issues

Read by the pd-bot skills (contract: the pd-bot plugin's `templates/tracker/README.md`).
Never run `gh auth token`.

- Ticket id: the issue number, digits only, written `#<n>`.
- Read: `gh issue view <n> --comments`
- Comment: `gh issue comment <n> --body-file <file>` (show the owner the file first)
- Link PR: `Closes #<n>` in the PR body; GitHub links it.
- Create (optional): write the body to a file, then
  `gh issue create --title '<title>' --body-file <file>`, with `'` in the title written as `'\''`.
- List (optional): the open tickets of a milestone,
  `gh issue list --milestone '<name>' --state open --json number,title,labels`. Single quotes, with
  `'` written as `'\''`: in double quotes the shell would expand the name.
