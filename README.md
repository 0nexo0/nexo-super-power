# redm-vorp 2.0.0 — RedM VORP/RSG Dev + Security (Claude Code plugin)

One plugin that merges **redm-vorp 1.3.0** (dev kit) and **cv-security 1.2.0** (nexocheat hardening).
Every script Claude writes or changes gets the same three rules: verified APIs only, the security baseline, and the performance rules.

## සිංහලෙන් කෙටියෙන්
- **අලුත් script එකක්:** `/redm-vorp:new-resource <name> <විස්තරය>` — security layer එක (`server/security.lua`), server-only config, honeypots, bilingual `SECURITY.md` එක්කම හැදෙනවා.
- **දැනට තියෙන scripts security update කරන්න:** `/redm-vorp:secure <resource>` හෝ `/redm-vorp:secure --all` (`/redm-vorp:nexocheat` එකමයි). Backup එකක් අරන්, ෆෝල්ඩර් හදලා, events ආරක්ෂා කරලා, tests run කරලා, `SECURITY.md` ලියනවා. `--audit` = කියවීම විතරයි, `--rollback` = backup එකෙන් ආපහු දාන්න (confirm කරලා).
- **Performance:** `/redm-vorp:perf <resource>`.
- හැම `.lua` edit එකකටම පස්සේ hook එකෙන් lint + security/performance scan එක auto run වෙනවා; high/critical ප්‍රශ්න Claude ට කියනවා.
- කිසිම anti-cheat එකකට 100% ආරක්ෂාව සහතික කරන්න බැහැ. Honeypot එකක් trigger වීම සැකයක් විතරයි, සාක්ෂියක් නෙවෙයි.

## Commands
| Command | What it does |
|---|---|
| `/redm-vorp:init [resources_dir]` | CLAUDE.md, AGENTS.md, CHANGELOG.md baseline, CODEBASE_MAP.md, security scan baseline |
| `/redm-vorp:map-codebase [dir]` | Regenerate CODEBASE_MAP.md (now shows security layer + SECURITY.md per resource) |
| `/redm-vorp:sync-refs [--with-decomp] [--all-vorp]` | Local reference cache (natives, femga, Halen84, VORP, RSG, RedM-Compendium, optionally every VORPCORE repo) |
| `/redm-vorp:new-resource <name> <spec>` | Scaffold with NXSecurity, config split, honeypots, SECURITY.md |
| `/redm-vorp:nexocheat <res...\|--all> [--audit\|--fix\|--verify\|--rollback]` | Full hardening of existing resources (alias `/redm-vorp:secure`) |
| `/redm-vorp:perf <dir> [--report]` | Performance pass |
| `/redm-vorp:verify <path>` | Identifier verification + security/perf scan, read-only |
| `/redm-vorp:debug <error>` | Debug workflow |
| `/redm-vorp:tebex <package\|audit\|webhook\|escrow>` | Tebex delivery / audit / webhooks / escrow prep |

## What runs automatically
- **PostToolUse hook** (`scripts/post-edit.sh`): on every edited `.lua` file → `lint-lua.sh` + `security_scan.py --file` (high+). Problems are sent back to Claude (exit 2).
- **Stop hook** (`scripts/changelog-guard.sh`): blocks finishing once if Lua/SQL/NUI changed (tracked or new files) without a CHANGELOG.md update.

## Security layer (`templates/security/`)
- `server/security.lua` — `NXSecurity`: `RegisterProtectedEvent` (schema validation, per-player per-event rate limit, cooldown, ACE / permission / distance / state checks, async double-submit lock, fail-closed, error isolation), `Check` for callbacks, `RegisterCommand` (console-only / ACE), `RegisterHoneypot`, `ClaimOnce`, `IssueToken`/`ConsumeToken`, risk scoring with decay (no auto-kick by default), Discord queue (rate-limited, sanitised, URL never printed), optional oxmysql audit log, cleanup on `playerDropped`. Framework-agnostic.
- `config/server.lua` — server-only settings (webhook via convar).
- `sql/security_logs.sql` — optional audit table (apply manually).
- `examples/` — usage examples, never copied into resources.
- Tests: `bash tests/run_all.sh` — 18 module unit tests (mocked CFX runtime), scanner expectations on `tests/fixtures/`, hook behaviour, lint.

## Scanner (`scripts/security_scan.py`)
`python3 scripts/security_scan.py <resources_dir> [--format md|json] [--min-severity ..] [--fail-on ..]`
Codes: SEC001 secret in client-visible file · SEC002 hard-coded secret server-side · SEC010 client value into money/item/job call · SEC011 client value written to DB · SEC012 client-chosen target · SEC013 `source` after yield · SEC020 command without permission · SEC030/031 SQL concatenation/format · SEC040 internal event network-exposed · SEC050 client sends price/reward · SEC070 server config shipped to clients · MAN001/002 manifest problems · LAY001 Lua at root · PERF001–005 performance.
Heuristic: findings are leads to confirm. Suppress a confirmed false positive with `-- nx-ignore SEC010: reason`.

## Requirements
`python3` (scanner, hooks), `lua5.4`/`luac` or `luacheck` (lint), `git`, `curl` (`--all-vorp`), `npx` (Context7 MCP, pinned 4.9.13).

## Install (local)
Unzip, then in Claude Code: `/plugin marketplace add <path-to-unzipped-folder>` → `/plugin install redm-vorp@redm-local`.
If cv-security or the old redm-vorp is installed, uninstall them first so commands don't collide.

## Changes from the two source plugins
- One layout everywhere (`config/shared.lua` + `config/server.lua`); map, Tebex escrow and templates updated.
- nexocheat now writes the CHANGELOG entry (no more Stop-hook block), keeps locale Lua in the locale folder, stores backups in `.redm-backups/` (skipped by all scripts, git-ignored), verifies framework calls through the redm-vorp tiers, supports several resources and `--all`, and adds a safe performance pass.
- Lint hook now actually reaches Claude (exit 2); lint handles Cfx backtick hashes with luacheck too and skips Cfx-only syntax instead of failing it.
- Changelog guard sees files in new folders (`-uall`) and ignores backups.
- `vorp-verifier` is read-only via `disallowedTools` and uses Context7's current `query-docs` tool.
- Context7 pinned (`@4.9.13`, no `@latest`).
- New references: Cfx forum RedM releases/development, redm.net, redm.fivemad.com, GitHub topics redm-resource/redm-script/redm-knowledge-base, docs.redm.store, RedM-Compendium, VORPCORE org repos, vorp-core.com/modules — tiered in `sources.md` (community sources = discovery only).
- vorp-patterns / rsg-patterns now cite the exact source lines (latest VORP 3.4 / inventory 1.1, RSG 3.8.1 / inventory 3.7.0). Installed versions still win.
