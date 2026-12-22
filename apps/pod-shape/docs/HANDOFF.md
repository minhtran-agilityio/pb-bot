# Shape Board — Hand-off for the build session

Version 2, 2026-11-22. Read all of this before you do anything. Do not write code until step 0 (the spike) is done and the owner has seen the result.

## 0. What is in this bundle

You received `shape-board-handoff.zip`. Unzip it **outside** the repo first (for example `~/Downloads/shape-board-handoff/`). Do not commit anything until the owner confirms the target folder (section 2).

| Path in the zip | What it is | Where it goes later (inside the app folder) |
| --- | --- | --- |
| `HANDOFF.md` | This file | `docs/HANDOFF.md` |
| `prototype/shape-board-prototype.html` | Clickable UI prototype, one HTML file. Open it in a browser | `docs/prototype/` (reference only, not app code) |
| `design-system/DESIGN_SYSTEM.md` | Design system (v1.3 in the zip; the current version is in `docs/DESIGN_SYSTEM.md`), the UI contract | `docs/DESIGN_SYSTEM.md` |
| `design-system/tokens.css` | Tailwind v4 tokens | `src/styles/tokens.css` |
| `design-system/icons.ts` | The only allowed icon map | `src/components/app/icons.ts` |
| `design-system/CLAUDE.md.snippet.md` | Rules for coding agents | Paste into the app's `CLAUDE.md` |
| `design-system/preview.html` | Visual reference of every token and component | `docs/` (reference only) |
| `design-system/anti-slop-report.html` | Why v1.3 banned some patterns (history) | `docs/` (reference only) |
| `design-system/assets/` | Logo SVGs + `branch-pattern.svg` | `src/assets/brand/` |
| `logos/final/` | Final logo: icon SVG, 1024 PNG (for `tauri icon`), lockup SVG/PNG | `src/assets/brand/` (+ run `tauri icon` on the PNG) |

## 1. What to build

**Shape Board** is a personal desktop app that runs only on the owner's Mac. It takes a prototype (a Claude artifact) through a "grill" step and then creates GitHub milestones and issues from it.

The flow: add a repo, paste an artifact, grill it, generate issues, then see everything in one tree.

- The tree: Project (= 1 GitHub repo) → Artifact → Feature (= 1 brief) → Milestone → Issue.
- Issue status is read live from GitHub: open, has PR, merged, closed. (No "running" in V1: owner decision, question 5.)
- The owner works on many projects. The tree lets them check status fast without opening the Claude desktop app.

Sources of truth:

- **Design doc (architecture, protocol, data model, risks):** https://claude.ai/artifact/K47EPMgWrZgCv37Z7zSzyH (Vietnamese).
- **Design system:** `docs/DESIGN_SYSTEM.md` (v2.4, "Cozy") is the contract (owner request 2026-11-22, from the Cozy prototype). The artifact https://claude.ai/artifact/WRkcjobJX9VCEi74o3mVjN shows v2.0 too; where they differ (four issue statuses), the repo file wins.
- **Clickable prototype:** https://claude.ai/artifact/3xwd3RbWe9k1kyFMa8bgjo (same as `docs/prototype/shape-board-prototype.html`; replaces the earlier FVACosM4PvP3syMpk9ngc1, owner decision 2026-11-22). It shows every screen and flow with fake data. Copy its screens and behavior. Do not copy its code: it is a single esbuild bundle, and its source files were not kept.

If the design doc and the design system disagree, follow the design doc for behavior and the design system for looks. One known conflict is listed in section 5.

## 2. Where the code goes, and access

- Repo: https://github.com/minhtran-agilityio/pb-bot (public). The owner's local checkout is at `~/Documents/agilityio/pb-bot` on their Mac.
- **Folder, still to confirm:** the owner said `app/pod-shape`. pb-bot already has a Tauri app at `apps/pod-board` (Pod Board), so the owner may mean `apps/pod-shape`. **Ask before you create the folder.** You can copy Pod Board's Tauri build setup (the app was removed on 2026-12-22; see tag `v0.9.4`).
- **Push access:** the cloud GitHub account (`minhtran3124`) cannot push to pb-bot. Pushes and PRs go from the owner's Mac (directly, or through Remote Control).
- The spike (step 0) must run on the owner's Mac. It needs `claude` logged in with the owner's subscription, `gh` logged in, and the pd-bot plugin with `pd-shape` installed.

## 3. Agreed decisions (do not reopen)

| Topic | Decision |
| --- | --- |
| Platform | Tauri 2: Rust backend + web UI |
| UI stack | React + TypeScript + Tailwind CSS v4 + shadcn/ui (Radix) + lucide-react through `icons.ts` |
| Storage | SQLite on the local machine. Save the full grill history |
| Claude access | Use the owner's Claude subscription. The app runs the Claude Code CLI in the background: `claude -p` with `--session-id` on the first turn and `--resume <id>` after that, plus `--output-format stream-json --verbose`. No API key |
| GitHub access | `gh` CLI, already logged in. The app stores no tokens |
| Getting artifacts | No official API exists for claude.ai Projects or artifacts. The terms do not allow an app to read claude.ai cookies or sessions. Main way: a local PostToolUse hook saves each artifact the owner publishes from Claude Code on the Mac (one HTML copy + one log line), and the app watches these and offers to add each new artifact to a project in one click. The hook only writes; the app only reads (section 11). Fallback: drag-and-drop an `.html` file, or paste the artifact link and its HTML. A new file or a new paste creates a new version |
| Grill logic | Reuse the `pd-shape` skill from pd-bot. Do not rewrite its rules in Rust. The app disables `AskUserQuestion` and appends a system prompt. Claude then prints questions as a fenced `p2g-questions` JSON block (same shape as the AskUserQuestion input). The app shows them as cards and sends the answers back with `--resume` |
| Grill output | 1 grill session = 1 feature = 1 brief (`specs/<slug>/brief.md`, local scratch, not committed). The owner confirms the brief in the app |
| Issue creation | Run `/pd-bot:pd-tickets specs/<slug>/brief.md`. Its single owner approval becomes the review screen. After creation, the app finds the issues by their `source:` line and stores the links |
| Ticket rules | A new feature with 2 or more issues gets a milestone. A small update is 1 issue. Brief content goes into each issue, and the brief is not committed |
| ADR rules | ADRs are repo-wide and rare. A decision needs an ADR only if it is hard to reverse, affects architecture/data/security/users beyond the feature, and has 2 or more real options. The owner decides. ADRs go to main via a PR |
| ADR from the grill | Owner decision (question 3): git limited to `docs/adr/` plus `gh pr create`, never merge. *Advisor-reviewed change, build step 3:* the app enforces it, Claude gets no shell. After the owner says yes to an `ADR` question and confirms the app's dialog, Claude only writes a decisions file in a scratch folder. The app then runs `write_adrs.py`, checks that the change is only new `docs/adr/NNNN-*.md` files, commits them on `adr/<slug>` in a temporary worktree, pushes only that branch and runs `gh pr create`, all with argv it builds itself. This replaces the git part of pd-shape `references/adr.md` steps 2-3 inside the app: a probe showed that a `*` in a Bash permission rule also matches extra arguments, so Bash rules cannot fence git |
| Not in V1 | No "run podbay" button. No auto mode. No sync across machines. No fetching from claude.ai |
| Prototype preview | Use an iframe with `sandbox="allow-scripts"` and without `allow-same-origin`, so the pasted prototype cannot reach Tauri commands |

## 4. Open questions: status at hand-off

**Status after the owner's answers (2026-11-22):** all questions are answered. The prototype's defaults for 4 and 5 do not apply.

| # | Question | Default the prototype uses | Status |
| --- | --- | --- | --- |
| A | Target folder: `app/pod-shape` or `apps/pod-shape`? | — | **Answered:** `apps/pod-shape` |
| 1 | macOS only for V1? | macOS look (traffic-light title bar) | **Answered:** yes, macOS only for V1 |
| 3 | When `pd-shape` asks "Make this an ADR?" and the owner says yes, may the app let Claude commit, push and open a PR? | ADR step not shown | **Answered:** yes, with git limited to `docs/adr/` + `gh pr create` |
| 4 | Commit the prototype HTML to `prototypes/<slug>.html` on branch `prototype/<slug>` when generating issues, so issues can link to it? | A checkbox in the Create dialog, on by default | **Answered:** no. Do not commit the prototype HTML; drop the checkbox |
| 5 | How does pd-bot mark an issue as "running"? | "Running" status kept | **Answered:** pd-bot has no clear signal, so "running" is dropped from V1 |
| 2 | React or Svelte? | React | Settled by the design system |
| 6 | Separate repo? | — | Settled: code lives in pb-bot |

## 5. Known conflict

When is "Generate issues" enabled? Design system §7.1 says "after at least one Q&A". The design doc says "after the owner confirms the brief". The prototype follows the design doc. **Follow the design doc**, and propose a one-line fix to `DESIGN_SYSTEM.md` §7.1 in your first UI PR. The owner must approve design system changes.

Other prototype choices: the artifact preview is a Dialog, not its own screen. App state in the prototype uses browser localStorage, but the real app uses SQLite.

## 6. Build plan: spike first

Each step is 1 small PR with a clear done point. Do not start step 1 until step 0 passes and the owner has seen the result.

0. **Spike (no UI).** Write a small script that runs `pd-shape` through `claude -p` and `--resume` on one real prototype, using the `p2g-questions` protocol.
   - Done when 3 runs in a row each produce valid `p2g-questions` JSON and end with a `brief.md`.
   - Also check that `/pd-bot:pd-shape` and `/pd-bot:pd-tickets` work as slash commands in `-p` mode.
   - If the spike fails, report to the owner before going on. The fallback is a small `Mode: app` section in `pd-shape`.
   - Report the result as an artifact (owner's standing rule).
1. **App skeleton.** Tauri 2 + React, the design system files in place, fonts, SQLite + migrations, the Projects screen, adding a project (check that `gh`, `claude` and the repo folder are present). Done when a repo is added and still shows after the app restarts.
2. **Artifact.** Import from the artifact hook (section 11: watch `~/claude-artifacts/` and the log, "New artifacts" box, project auto-select, versions), with drag-and-drop and paste link + HTML as the fallback. Store versions, preview in the sandboxed iframe. Done when a real prototype runs inside the app.
3. **Grill.** `claude_runner`, the Grill screen, question cards, Stop/Resume, saved history, brief confirmation. Done when a real prototype is grilled end to end, and an interrupted session can be resumed after closing the app.
4. **Generate issues.** Run `pd-tickets`, show the review screen, create the issues, store the links. Done when real issues appear on GitHub and in the tree.
5. **Tree + status.** The full tree, status from one GraphQL call per project, progress bars. Done when 2 projects with issues in different states show correctly.

## 7. Design system "Cozy" (v2.4), fonts and logo (must follow)

- **UI parts: ask the keeper first.** Before any UI work, ask the keeper session (its name starts with `Pb Bot Storehouse`, for example `Pb Bot Storehouse #UA-01`; copy the name from `ListAgents`) whether the part exists (`DESIGN_SYSTEM.md` §11, `docs/storehouse-keeper.md`). Only the keeper and the `ui-designer` agent change `src/components/ui/`, `src/components/app/` and `tokens.css`.

- Read `DESIGN_SYSTEM.md` fully before any UI work. Paste `CLAUDE.md.snippet.md` into the app's `CLAUDE.md`.
- Use only its tokens, components (§6), layouts (§7) and icons (§8). **Do not invent** a color, size, spacing, radius, shadow, component or variant. No hex or arbitrary Tailwind values. If something is missing, stop and ask the owner first.
- Cozy rules (since v2.0): warm browns and creams with an olive sidebar; terracotta accent near 10% of a screen, one primary button per view; pill controls, rounded cards and panels, soft token shadows; the branch line is the only signature detail (TreeView, PipelineSteps, LevelsLegend, EmptyState); banned patterns in §0.1 (no gradients, glow, sparkles/wand icons, emoji, blobs, card inside card, centered hero, uppercase labels). Icons only through `icons.ts`, never directly from `lucide-react`.
- Status = color + icon + word. Dark and light themes. Run the §10 checklist before you call a UI change done.
- **Fonts.** `@fontsource/outfit` and `@fontsource/jetbrains-mono` (both SIL Open Font License). Outfit (UI, weights 400/500/600) and JetBrains Mono (real code only) are bundled so the app works offline. No CDN, no other font.
- **UI copy is English only, in sentence case.**
- Logo: option 1 (branch tree). Never redraw or recolor it.

## 8. Dependencies and risks

- **`pd-shape` is in PR #59:** https://github.com/minhtran-agilityio/pb-bot/pull/59 (branch `feat/pd-shape`). Check whether it is merged before the spike. If not, install that branch's plugin version on the Mac. Keep the app's protocol in the app's own system prompt and do not depend on `pd-shape` internals.
- `pd-tickets` and `pd-own` have `disable-model-invocation: true`. Only a typed slash command can start them, which is what the app does.
- Main technical risk: Claude may not follow the `p2g-questions` protocol reliably. This is why the spike comes first.
- **Terms risk:** Anthropic allows subscription login for "ordinary, individual usage" of Claude Code. A personal app calling `claude -p` probably fits, but the docs do not say so clearly: https://code.claude.com/docs/en/legal-and-compliance . Keep it personal. Do not distribute the app, and do not run bulk automation.
- Subscription usage limits can stop a grill mid-way. Show the real error, set the session to `failed`, and allow resume.
- Never use `--dangerously-skip-permissions`. Allow only the tools each step needs, with `--allowedTools`.

## 9. Working with the owner

- Software QA/engineer in Da Nang. Writes Vietnamese in chat, so reply in Vietnamese with short, plain sentences.
- **Ask before you build.** They dislike agents that rush ahead. If something important is unclear, ask a few short questions with your recommendation. Do not guess.
- Be direct. Point out weak assumptions and risks.
- **Every report is an artifact** (standing rule), for example spike results, reviews and status reports. Chat gets a short line and the link.
- Do not state today's date unless they confirm it. Cite sources for facts.

## 10. First actions for the new session

1. Read this file, then `DESIGN_SYSTEM.md`, then open the prototype HTML in a browser and click through it.
2. Ask the owner, in one short message: question A (folder), then 1, 3 and 4.
3. Check PR #59's state and how pd-bot marks a running issue (question 5) by reading the pb-bot repo.
4. Write the spike plan (step 0) and wait for the owner's "go".

## 11. Hook export (artifact import)

This replaces "paste link + HTML" as the main way to add an artifact. Paste and drag-and-drop stay as the fallback.

### 11.1 Goal

Each time the owner publishes an artifact from Claude Code on the Mac, a hook saves one HTML copy and writes one log line. Shape Board watches these and offers to add each new artifact to the right project in one click. The hook only writes. The app only reads.

### 11.2 Hook (owner's personal config)

The hook is part of the owner's personal config, and an older version is already installed. **Ask the owner before you change anything in `~/.claude/`.** Then replace `~/.claude/hooks/artifact-log.sh` with this script and run `chmod +x` on it:

```bash
#!/bin/bash
# PostToolUse hook for the Artifact tool: archive each published HTML file and log it.
# Output contract for Shape Board: see apps/pod-shape/docs/HANDOFF.md, section 11 "Hook export".
in=$(cat)
action=$(jq -r '.tool_input.action // "publish"' <<<"$in")
[ "$action" = "publish" ] || exit 0
url=$(jq -r '.tool_response.url // empty' <<<"$in" 2>/dev/null)
[ -n "$url" ] || exit 0                      # failed publish: nothing to do
src=$(jq -r '.tool_response.path // .tool_input.file_path // empty' <<<"$in")
[ -f "$src" ] || exit 0                      # no local file: nothing to archive
ver=$(jq -r '.tool_response.version // empty' <<<"$in")
[ -n "$ver" ] || ver=$(date -u +%Y%m%dT%H%M%SZ)   # no version: use UTC time, never overwrite
title=$(jq -r '(.tool_response.title // "") | gsub("[\t\r\n]"; " ")' <<<"$in")
cwd=$(jq -r '.cwd // ""' <<<"$in")
id=${url##*/}
dest="$HOME/claude-artifacts/$id"
mkdir -p "$dest"
file="$dest/${ver}_$(basename "$src")"
cp "$src" "$file.tmp" && mv "$file.tmp" "$file"   # atomic: readers never see half a file
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$url" "$title" "$dest" "$cwd" "$file" \
  >> "$HOME/.claude/artifact-log.tsv"
exit 0
```

Check that `~/.claude/settings.json` has this entry. Merge it with the hooks that are already there; do not remove any:

```json
{ "hooks": { "PostToolUse": [
  { "matcher": "Artifact", "hooks": [ { "type": "command", "command": "~/.claude/hooks/artifact-log.sh" } ] }
] } }
```

The hook needs `jq`. The tool name "Artifact" and its response fields are not officially documented. If they change, the hook stops writing without an error.

Done check for the hook: after the owner approves, publish one test artifact. Then `tail -1 ~/.claude/artifact-log.tsv | awk -F'\t' '{print NF}'` prints 6, and the column 6 file exists.

### 11.3 Output contract

- HTML: `~/claude-artifacts/<artifactId>/<version>_<original file name>`. With no version, the version is the UTC time (`20261122T113346Z`). Files are never overwritten. Ignore `*.tmp`.
- Log: `~/.claude/artifact-log.tsv`, one line per successful publish, tab-separated, no header:
  1. publish time UTC (`2026-11-22T11:13:40Z`)
  2. artifact link; the id is the last part (`https://claude.ai/artifact/XD26T57sEMLh28o2cF6j1J`)
  3. title, no tabs (`Hook Test Page`)
  4. artifact folder (`/Users/<user>/claude-artifacts/XD26T57sEMLh28o2cF6j1J`)
  5. session cwd, optional (`/Users/<user>/Documents/agilityio/pb-bot`)
  6. saved file, optional (`.../XD26T57sEMLh28o2cF6j1J/20261122T111340Z_hook-test.html`)

  Old lines have only columns 1–4. They stay valid. Read columns by position and ignore extra columns.
- Source of truth: the HTML files in the folder. The log is only an index. If the log is missing or broken, scan the folder.

### 11.4 App behavior (build step 2, "Artifact")

1. The Rust backend watches `~/claude-artifacts/` and the log with the `notify` crate, and does a full scan when the app starts. Store the last log line read in SQLite.
2. An artifactId that is not in any project shows in a "New artifacts" box on the Projects screen: title, publish time, "Add to project", "Ignore".
3. Project auto-select: if column 5 is inside a project's clone folder (the longest match wins), pre-select that project. Otherwise the owner picks it.
4. HTML: every `.html` file in the artifact folder is a version, imported in (file time, name) order, so version numbers follow time; column 6 is metadata only. Save the content into SQLite (`artifact_versions`) at once, and skip it if the hash is the same as the latest version's (a revert A, B, A is still three versions). *Owner-approved (advisor change), 2026-11-23, build step 2: this replaces "the column 6 file if present, else the newest file", which numbered versions out of order on a first scan.*
5. A new file for an artifact already in a project = a new version, marked "updated". Do not re-run the grill.
6. Fallback: drag-and-drop an `.html` file, or paste link + HTML.
7. Edge cases: missing folder or log → banner "Artifact hook not found", and the fallback still works. Bad log line → skip it and log a warning. Show "Last hook write: N days ago". Read only `.html` files, up to 5 MB.
8. Limit: artifacts made on claude.ai or in cloud sessions do not pass through this hook. They need the fallback.
9. Known limit of the preview (owner decision, 2026-11-23, build step 2): each preview URL works once, so a prototype that reloads itself (`location.reload()`, a "Restart" button) does not load again. On WKWebView (Mac check of #99) the frame keeps showing the old page, and the extra request gets a 404; it does not go blank. The "Reload" button above the frame loads it again with a new URL.

All UI uses the design system (English copy, existing components only). Ask the owner if a component is missing.
