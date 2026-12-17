# CLAUDE.md — RedM / VORP Server

> Claude Code reads this automatically. Shared rules for all AI agents live in `AGENTS.md` — read it too.
@AGENTS.md

## Project
- Platform: **RedM** (RDR2 roleplay, CFX) · Framework: <!-- FILL: VORP / RSG Core (from CODEBASE_MAP.md) --> · Language: **Lua 5.4**
- Core version: <!-- FILL from vorp_core or rsg-core fxmanifest.lua -->
- Inventory version: <!-- FILL from vorp_inventory or rsg-inventory -->
- DB library: <!-- FILL: oxmysql / ghmattimysql -->
- Resources root: `resources/` · Map of everything: **`CODEBASE_MAP.md`** (generated — never hand-edit)

## Always
1. Use the **`redm-vorp-dev`** skill for any code task.
2. Read `CODEBASE_MAP.md` before planning. Grep before writing anything new.
3. Verify every API/native/hash/prop/anim/scenario via the repo, the approved sources, or Context7. No memory-based identifiers.
4. Server-authoritative for money, items, jobs, permissions — security baseline + NXSecurity for every script (new or changed). Performance rules too.
5. Lint changed Lua (`/redm-vorp:verify` or the PostToolUse hook does it).
6. Update `CHANGELOG.md` under `[Unreleased]` before finishing (Stop hook enforces it).

## Commands
| Command | Use |
|---|---|
| `/redm-vorp:init` | First-time setup / refresh docs |
| `/redm-vorp:map-codebase` | Regenerate CODEBASE_MAP.md |
| `/redm-vorp:sync-refs` | Refresh local copies of native DBs / femga / enums / VORP source |
| `/redm-vorp:new-resource <name> <spec>` | Scaffold a resource |
| `/redm-vorp:debug <error>` | Debug workflow |
| `/redm-vorp:tebex <package\|audit\|webhook\|escrow> ...` | Tebex delivery / audit / webhooks / escrow prep |
| `/redm-vorp:verify <path>` | Audit identifiers + security + performance |
| `/redm-vorp:nexocheat <res...\|--all> [--audit\|--fix\|--verify\|--rollback]` | Full security hardening of existing resources (alias `/redm-vorp:secure`) |
| `/redm-vorp:perf <dir>` | Find/fix performance problems |

## Don't
- Don't edit core framework resources (`vorp_*` / `rsg-core`, `rsg-inventory`) unless explicitly asked — extend via exports/events.
- Don't rename existing events/exports (other resources depend on them — check the map).
- Don't commit `Config.Debug = true`.
- Don't commit `.redm-backups/` (nexocheat backups) or any real webhook/secret.

## Local notes
<!-- FILL: ensure order quirks, custom frameworks on top of VORP, staging server, etc. -->
