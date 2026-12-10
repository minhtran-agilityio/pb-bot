---
name: pd-xia2
description: "Find out how something actually works here before building on it. Use when the user asks to add a feature to code they have not explained, names a library or API the repo does not already use, or asks how an existing part of the system works — and NOT when the question is which of several approaches to take, which is shape. Produces a research brief: specs/<slug>/research-brief.md for a large change, a short inline brief otherwise."
allowed-tools: Glob, Grep, Read, Write, WebSearch, WebFetch, Bash(ls *)
---

# Xia2 — research before building

Goal: know what already exists before anything is built, so the change reuses and fits instead of
duplicating. Read-only apart from the brief.

- Start with `AGENTS.md`, `CLAUDE.md`, `README.md`, and `docs/solutions/` and `docs/adr/` for
  related work. Find the stack and versions from the manifests; map reuse points, extension points,
  tests and config.
- Look outside the repo only when the change has an external surface (a new or upgraded
  dependency, an external system, a version-specific API): version-matched official docs and one or
  two upstream implementations. Not reaching them is not a blocker.
- Cite every fact as `file:line` or a URL, and label inferences, so the reader can check them.
- Recommend in this order of preference: reuse, adapt upstream, use a built-in, build new; say why
  the others lost.

Write `specs/<slug>/research-brief.md` (`references/research-brief-template.md`) for a large
change; otherwise return a short brief inline.

## Auto mode

With `Mode: auto` the caller cannot answer: record each judgment call in `decisions[]`, and return
`needs_advisor: true` with the question when blocked or unsure.
