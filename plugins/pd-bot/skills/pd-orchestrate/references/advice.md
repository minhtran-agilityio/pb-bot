# Advice

An advisor session, in a workspace of its own, solves one problem the orchestrator cannot. It has no skill: the `assign`
gives it the full path of this file.

- **Request**: the problem and what a good outcome looks like; what was tried and how each attempt failed, with its
  output; files, branches and checkouts; constraints; what is ruled out; who to answer. The advisor asks one
  `question` for what is missing and goes on.
- **Work**: the attempts are evidence, not a frame. Check that the problem is the one the orchestrator thinks it is,
  and see the failure yourself on the commit it names. Prove the answer with the smallest prototype on a scratch
  branch, and let a fresh `pd-bot:advisor` agent try to break it.
- **Result**, for a reader who was not there: the answer in two or three sentences; why the attempts failed; the
  change, concrete enough to become a brief, with the prototype's branch and commit; the command that shows it works
  and its output; alternatives; what is not verified and what would show it wrong. With no good solution, name the
  constraint the owner would have to relax.
- **Limits**: do not commit to the run's branches, push, open a PR or ticket, merge, take over the ticket or message
  its workers. Do not run scripts from outside sources.
