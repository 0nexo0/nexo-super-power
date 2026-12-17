---
description: Bootstrap this repo for AI-driven RedM/VORP/RSG dev — creates CLAUDE.md, AGENTS.md, CHANGELOG.md (baseline) and CODEBASE_MAP.md, plus a security scan baseline
argument-hint: "[resources_dir] (default ./resources)"
---

Use the `redm-vorp-dev` skill.

1. Resources dir = `$ARGUMENTS` or `./resources` (if neither exists, find the folder containing `fxmanifest.lua` files and confirm with the user).
2. Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/map-codebase.sh <dir> CODEBASE_MAP.md`. Read the result.
3. For each of `CLAUDE.md`, `AGENTS.md`, `CHANGELOG.md` at repo root:
   - If missing: copy from `${CLAUDE_PLUGIN_ROOT}/templates/` and fill the `<!-- FILL -->` sections using ONLY facts from CODEBASE_MAP.md and files you actually read (server.cfg, fxmanifests, vorp_core version).
   - If present: merge — keep the user's content, add missing sections. Show a diff summary.
4. CHANGELOG baseline: under `## [0.0.0] - <today> — Baseline (existing code)` list every resource from the map with its version and one-line purpose **derived from its files** (if purpose is unclear, write "purpose: unverified").
5. Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lint-lua.sh <dir>` and record failing files under a "Known issues" list in CHANGELOG baseline.
6. Run `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <dir> --format md --fail-on never` and record the counts per resource
   (critical/high) under "Known issues" too.
7. If `.gitignore` exists and lacks `.redm-backups/`, add it (backups made by nexocheat must never be committed or deployed) and say so.
8. Report: resources found, framework + versions detected, lint failures, security scan summary (top resources by critical/high
   with a suggestion to run `/redm-vorp:nexocheat <name>` or `/redm-vorp:secure --all`), anything unverified.
