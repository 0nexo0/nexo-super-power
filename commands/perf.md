---
description: Find and fix performance problems (per-frame loops, missing Wait, network spam, leaks) in a resource
argument-hint: <resource dir> [--report]
---
Use the `redm-vorp-dev` skill and `references/performance.md`. Target: $ARGUMENTS

1. Run `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <dir> --format md --fail-on never` and keep only `PERF*` findings.
2. Read the code around each finding plus every `CreateThread`, `while true`, `SetTick`-style loop, NUI message pump and DB query in hot paths.
3. Report: finding, file:line, cost (per frame / per player / per tick), fix. With `--report`, stop here.
4. Otherwise apply only behaviour-preserving fixes (distance/state-based sleeps, hoisting hashes and lookups, single loop over lists,
   prompt reuse, cleanup on `onResourceStop`, throttled network/NUI). Anything that changes behaviour → recommendation only.
5. Lint, re-run the scanner, give an in-game test plan including `resmon 1` before/after, update CHANGELOG.md under Changed.
