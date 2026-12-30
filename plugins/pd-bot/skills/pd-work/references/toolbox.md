# Worker toolbox

Options, not steps: use one when it helps.

| Situation | What helps |
|---|---|
| Wrong behavior, cause unknown | before the fix, one fast command that goes red on this bug, and a probe whose result only the real cause predicts: a fix for a guessed cause moves the symptom. No way to reproduce it: send a `question` with what you tried. Write each secret in output as `<REDACTED>`. Then remove every probe, and name the cause and its evidence in the commit message and your report |
| Two readings of the ticket would build different things | ask the orchestrator, with your recommendation; go on with the parts that do not depend on the answer |
| Unknown code or library | `docs/solutions/INDEX.md` and `docs/adr/` first, then a `pd-bot:researcher` agent; prefer reuse, then adapting upstream or a built-in, over building new |
| More than one sound approach | `pd-bot:pd-shape` in auto mode; the `pd-bot:advisor` agent for a second opinion |
| Many moving parts | your own plan in `specs/<slug>/plan.md`, each step with a command that shows it is done; `pd-bot:implementer` agents for steps that touch different files |
| A risky change (auth, secrets, data deletion, public contract) | the `pd-bot:security-reviewer` agent on your diff before review |
| The ticket taught something that will recur | a lesson, before the review so it ships with the fix: what counts and the format are in `${CLAUDE_PLUGIN_ROOT}/templates/structure/docs-solutions-README.md` |
| The same check failed twice after a fix | the `pd-bot:advisor` agent; if still stuck, tell the orchestrator |
| A choice a reader might not expect | list it in your report: what, why, how to reverse |
| A UI change | before and after screenshots of each changed screen, untracked: `${CLAUDE_PLUGIN_ROOT}/skills/pd-finishing-a-development-branch/references/ui-evidence.md` |
| You build Rust | keep `CARGO_TARGET_DIR` unset or inside your workspace; if it is elsewhere, list the folder as `cargo_target_dirs` in your report so clean-up can delete it |
