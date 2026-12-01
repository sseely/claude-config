---
paths:
  - "**/*.puml"
  - "**/*.md"
---
<!-- Code review: paths **/*.md loads on any note read; lost after compaction. Revisit if diagrams drawn in chat ignore this rule. -->

# Diagrams

PlantUML is the default for every generated diagram — fenced ```` ```plantuml ````
blocks in Markdown, `.puml` files standalone. Do not use ASCII art or prose
where a diagram type fits.

Two exceptions only:
- The destination has a fixed renderer that excludes PlantUML (e.g. Claude
  Artifacts) — use what it supports and say why.
- The project already standardizes on another notation — match it; don't
  convert existing diagrams as a side effect of unrelated work.

Full rubric (diagram type by question), tie-breakers, and quality bar
(label every edge, cap ~15 nodes, current-or-proposed not both):
`~/.claude/docs/reference/diagrams.md`.
