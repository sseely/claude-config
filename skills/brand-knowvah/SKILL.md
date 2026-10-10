---
name: brand-knowvah
description: Apply the Knowvah "Warm Studio" visual identity to a *.knowvah.com project — either a React/Vite app (CSS tokens, ThemeContext, sidebar layout, App.tsx skeleton) or a VitePress documentation site (colours, JetBrains Mono, logo, favicon, social card, OS contrast preference, all sourced from the published @knowvah/theme package).
user-invocable: true
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch
disable-model-invocation: true
---

Model routing: Sonnet for implementation steps; WebFetch verification steps need no routing.

# brand-knowvah

Apply the Knowvah "Warm Studio" visual identity to a `*.knowvah.com` project.
Two project types, two paths, one theme source (the templates in this skill's
`ui/` directory for apps; the published `@knowvah/theme` package for docs sites):

- **React/Vite app** — CSS theme tokens, ThemeContext, sidebar layout, and the
  App.tsx provider/routing skeleton. Run after the scaffold exists; run
  `auth-setup` first to wire the sidebar profile to a real session.
- **VitePress docs site** — colours, font, logo, favicon, social card, and the
  OS contrast preference. Run once the VitePress site builds.

---

## Step 0 — Resume check

Read `~/.claude/skills/_shared/progress-protocol.md` and run its resume
check now for progress file `.brand-knowvah-progress.md`. On resume, skip Steps 1–2 and jump
to the first unchecked step. If no progress file exists, continue to
Step 1. Follow the protocol's step execution policy for every step.

---

## Step 1 — Project type

Ask first:

0. **Project type** — React/Vite app, or VitePress docs site?

Then read only the matching file and follow it in full:

- **React/Vite app** → read `~/.claude/skills/brand-knowvah/references/react-app-path.md`.
- **VitePress docs site** → read `~/.claude/skills/brand-knowvah/references/vitepress-docs-site.md`.

## Cleanup

Delete `.brand-knowvah-progress.md` per the progress protocol.
