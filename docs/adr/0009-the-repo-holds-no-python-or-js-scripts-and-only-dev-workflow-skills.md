---
ticket: none
stage: decision
status: accepted
confidence: medium
decided_by: owner
date: 2026-12-10
---

# 0009. The repo holds no Python or JS scripts, and only dev-workflow skills

## Context

ADR 0008 removed the run-log CLI and the gate scripts. About 5,700 lines of Python stayed: CI
checkers that grep skill text (`check_skill_tool_conformance.py`, `check_allowed_tools_wide.py`,
`audit_skill_prompts.py`, `check_frontmatter_contract.py`, `check_py39_compat.py`,
`check_release_summary.py`), helpers a skill had to call (`write_adrs.py`,
`rebuild_solution_index.py`, `ste-lint.py`, `fleet-settings.py`) and their pytest files. Ten bash
"contract" tests pinned exact phrases in skill text. Six skills served release notes, writing
style or meta work, not the path from ticket to merged PR.

The owner asked (2026-12-10) to remove the Python and JS scripts and keep only skills used to
develop: plan, code, test, fix, review, ship.

## Decision

- No Python or JS file in the plugin or the harness. A tool that must exist is a short bash script
  that runs on macOS bash 3.2 (`fleet-settings.sh` replaces `fleet-settings.py`).
- The model writes ADRs, lessons in docs/solutions and `INDEX.md` itself (`pd-compound`), checked by
  reading, not by a script.
- Removed skills: `pd-asd-ste100`, `pd-release-notes`, `pd-release-summary`, `pd-session-retro`,
  `pd-recall`, `pd-decision-record`. A worker lists an unexpected choice under `## Decisions` in
  the PR body instead.
- Removed tests: pytest files, the Python eval harness for `pd-tickets`, and the bash tests that
  grep skill prose. Kept: tests that run a hook or a script (merge guard, secrets scan, session
  hooks, setup merges, publish check, release scripts, lints).

## Consequences

- A skill's wording can drift with no test to catch it; the independent review and the owner are
  the check. Add a test back only for a measured miss (ADR 0008).
- CI needs no Python or pytest. Hooks that read JSON still try `python3` first and fall back to
  `jq` or `sed`; that is a runtime fallback, not a script file.
- Release notes are written by hand or by asking the model directly.

## How to reverse

Restore the files from the commit before this ADR; each removal is a whole file or folder.
