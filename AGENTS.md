# AGENTS

Claude God: Ken's fork of the Claude usage-monitor macOS app (Swift/SwiftUI). Development guidelines live in [CLAUDE.md](CLAUDE.md). This file carries repo-local agent rules that are not upstream (kept here to avoid conflicts when syncing the upstream Lcharvol/Claude-God repo).

## Doc frontmatter

Markdown files in this repo may carry YAML frontmatter (title, status,
project, tags, maps). It feeds an Obsidian vault that mirrors these docs.

- PRESERVE it when editing. Do not strip it. Do not reformat it.
- New docs should include it. Copy the shape from a sibling doc.
- `maps:` values are Obsidian wikilinks. They look inert here. They are not
  dead - leave them alone.

## Links in docs

Use relative markdown links: [design](./docs/DESIGN.md)
NEVER use [[wikilinks]] in this repo. These docs render on GitHub, where
[[foo]] appears as literal text.

## Fork-local code delta

The fork is docs-only EXCEPT four patches.

1. Login item (2026-09-01): Sources/UsageManager.swift
re-registers the login item at the end of init() when launchAtLogin is on and the
app runs from /Applications. Upstream only registers on a Settings toggle flip,
so a bundle deploy strands a stale Background Task Management entry and the app
silently stops starting at login. Expect a merge conflict near init's closing
lines when upstream touches init; keep our block.

2. Usage ring (2026-12-22): Sources/UsageHeroView.swift. The three text lines in
the ring stay on one line and shrink to fit; upstream 2.31.1 wraps "99.0%" and
pushes the reset time onto the ring. heroQuota puts "Weekly (all)" in the ring
when no session is running; upstream shows the fullest quota, which can be a
single model. Drop our text change if upstream fixes the wrap; keep heroQuota.

3. GLM tab (2026-12-22): Sources/Providers/GLMProvider.swift plus a `.glm` case
in ProviderID and every switch over it. It reads ZaiMeter's status.json, so this
app never handles the z.ai key. ZaiMeter sends the GLM alerts; `alertsElsewhere`
keeps GLM out of ours. A provider added upstream will conflict in Provider.swift
and ProvidersManager.init; keep both.

4. Fetch time in the export (2026-12-22): `limits_fetched_at` in usage.json, set
where the server's answer is applied. `generated_at` also moves on a stats reload
after a failed fetch. Ken's `credits` command refuses a file without the field.
