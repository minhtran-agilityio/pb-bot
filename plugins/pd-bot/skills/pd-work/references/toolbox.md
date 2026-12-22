# Worker toolbox

Part of `pd-bot:pd-work`. Options, not steps: use one when it helps.

| Situation | What helps |
|---|---|
| Two readings of the ticket would build different things | ask the orchestrator, with your recommendation; go on with the parts that do not depend on the answer |
| Wrong behavior, cause unknown | Read `${CLAUDE_PLUGIN_ROOT}/skills/pd-diagnosing-bugs/SKILL.md` (the Skill tool cannot load it) |
| Unknown code or library | `pd-bot:pd-xia2`, or a `pd-bot:researcher` agent for a narrow lookup |
| More than one sound approach | `pd-bot:pd-shape` in auto mode; the `pd-bot:advisor` agent for a second opinion |
| Many moving parts | `pd-bot:pd-writing-plans`, then `pd-bot:implementer` agents for independent steps |
| A risky change (auth, secrets, data deletion, public contract) | the `pd-bot:security-reviewer` agent on your diff before review |
| The same check failed twice after a fix | the `pd-bot:advisor` agent; if still stuck, tell the orchestrator |
| A choice a reader might not expect | list it in your report: what, why, how to reverse; the orchestrator puts it under Decisions in the PR body |
| The ticket taught something that will recur | `pd-bot:pd-compound` before the review, so the lesson ships with the fix |
| A UI change | before and after screenshots of each changed screen, paths in your report, untracked; check them for personal data and secrets. Attaching them to the PR: `${CLAUDE_PLUGIN_ROOT}/skills/pd-finishing-a-development-branch/references/ui-evidence.md` |
| You build Rust | keep `CARGO_TARGET_DIR` unset or inside your workspace; if it is elsewhere, list the folder as `cargo_target_dirs` in your report so clean-up can delete it |
