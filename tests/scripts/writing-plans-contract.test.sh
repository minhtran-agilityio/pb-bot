#!/bin/bash
source "$(dirname "$0")/../lib.sh"
SKILL="plugins/pd-bot/skills/pd-writing-plans/SKILL.md"
t "writing-plans reads design and research brief when they exist"
grep -q 'docs/adr/' "$ROOT/$SKILL" && grep -q 'research-brief.md' "$ROOT/$SKILL" && pass || fail "inputs missing"
t "writing-plans steps carry Files, Effort, Done-when and a parallel group"
grep -q '\*\*Files\*\*' "$ROOT/$SKILL" && grep -q '\*\*Effort\*\*' "$ROOT/$SKILL" && grep -q '\*\*Done-when\*\*' "$ROOT/$SKILL" && grep -q '\*\*Parallel group\*\*' "$ROOT/$SKILL" && pass || fail "step fields missing"
t "writing-plans drops the retired machinery and the deleted pd-implement skill"
! grep -q 'pd-implement\|check_plan_contract\|render_plan\|review-loop\|subagent-driven-development' "$ROOT/$SKILL" && pass || fail "retired machinery still referenced"
t "writing-plans has an Auto mode section"
grep -q '^## Auto mode' "$ROOT/$SKILL" && pass || fail "Auto mode section missing"
finish
