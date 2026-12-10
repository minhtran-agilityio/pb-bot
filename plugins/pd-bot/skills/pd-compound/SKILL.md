---
name: pd-compound
description: Preserve durable bugs, patterns and failed approaches as `docs/solutions/` lessons, and repo-level decisions as `docs/adr/` ADRs. Use only after a session produced a reusable learning.
allowed-tools: Read, Write, Edit, Grep, Glob
---

# Compound — keep what this session learned

**Goal.** The next agent that hits the same problem finds the answer in seconds instead of
re-learning it. A lesson nobody can find, or a near-duplicate of one that exists, is worse than
none: it costs reading time and splits the truth.

**What counts.** Only a learning that will recur: a bug with a confirmed root cause and fix, a
pattern and how to use it, a failed approach and why it failed, or a repo-level decision (hard to
reverse, beyond this ticket, two real options). A one-off fact, a preference already in
`CLAUDE.md`, or something the code makes obvious is not recorded. When nothing qualifies, say so
and write nothing.

**Where it goes.**
- A lesson: `docs/solutions/<category>/<slug>.md`, shaped by the matching file in `templates/`
  (`bug-track`, `knowledge-track`, `failure-track`). Frontmatter needs `applicable_when` and
  `confirmed_at: <today>`. For a bug with `specs/<slug>/diagnosis.md`, the root cause is its
  confirmed hypothesis.
- A decision: the next numbered `docs/adr/NNNN-<slug>.md`, with the same frontmatter and sections as
  the newest ADR there, and `decided_by` set to who decided. An agent's own decision gets
  `status: proposed` so the owner can reverse it.
- Then add or update the record's one line in `docs/solutions/INDEX.md`, keeping its order and format.

**Same mistake twice.** Before writing, search `docs/solutions/` and `docs/adr/`. When an existing
record covers the same learning, update it instead of adding a new one, add a
`**Recurred:** <date>` line, and promote it into `docs/solutions/critical-patterns.md` (templates
`critical-patterns-*.md`). A recurrence that applies only to certain paths: propose a rule in the
report; a human decides, because a rule changes what every session loads.

**Done when** each new or updated file is listed in your report with one line on why it will
recur, `INDEX.md` names every file under `docs/solutions/` (other than itself and
`critical-patterns.md`), and no two records say the same thing.
