# AGENTS.md — Rules for any AI coding agent (Claude, Codex, Cursor, Copilot…)

## Context
RedM (Red Dead Redemption 2 roleplay) server on the <!-- FILL: VORP / RSG Core --> framework, Lua 5.4.
Full inventory of resources, events, exports, callbacks, commands and DB tables: **`CODEBASE_MAP.md`**.

## Rule 0 — No hallucination
Every function, native, hash, flag, event, export, prop, animation, scenario and coordinate must be traceable to:
1. existing code in this repo (preferred), or
2. the installed VORP resources' own source (`resources/**/vorp_*`) — it matches this server's version, or
3. one approved source (full tiered list: redm-vorp plugin `references/sources.md`):
   - VORP API — https://docs.vorp-core.com/llms.txt → `api-reference/<core|inventory|characters|menu|inputs|progressbar|lib>.md`
   - VORP source — https://github.com/VORPCORE
   - RSG Core — https://www.rsgcore.com/docs/ (full text: each repo's `DOCS.md`) · source https://github.com/Rexshack-RedM
   - CFX runtime — https://docs.fivem.net/docs/ (manifest, events, state bags, Lua runtime)
   - Tebex — https://docs.tebex.io/creators/llms.txt · https://docs.tebex.io/developers/llms.txt · Asset escrow — https://docs.fivem.net/docs/server-manual/asset-escrow/
   - oxmysql — https://coxdocs.dev/oxmysql · Lua 5.4 — https://www.lua.org/manual/5.4/
   - Natives — https://rdr3natives.com/ (data: https://github.com/VORPCORE/RDR3natives) · https://alloc8or.re/rdr3/nativedb/
   - Discoveries/hashes — https://github.com/femga/rdr3_discoveries
   - Flags & enums — https://github.com/Halen84/RDR3-Native-Flags-And-Enums
   - Decompiled game scripts — https://github.com/outsider31000/rdr2-scripts-decompiled
   - Props — https://spooni.pages.dev/props · Map coords — https://spooni.pages.dev/map
   - Scenarios — https://www.rdr2mods.com/wiki/pages/list-of-rdr2-scenarios/
   - Animations — https://www.rdr2mods.com/wiki/pages/list-of-animations-dictionaries-and-animations-r21/
   - Latest library docs — Context7 MCP
   - Community discovery only (never proof): https://forum.cfx.re/c/redm-releases · https://forum.cfx.re/c/redm-development · GitHub topics redm-resource / redm-script / redm-knowledge-base · https://github.com/oakfen/RedM-Compendium · https://redm.fivemad.com/ · https://docs.redm.store/ (only for that store's scripts) · https://vorp-core.com/modules/ · https://redm.net/
4. If not traceable → write `-- TODO(verify): ...` and report it. Never guess.

## Workflow
1. **Exists?** Read CODEBASE_MAP.md → grep → reuse.
2. **Needed?** State client/server split, events, config, DB, items. Ask if money/DB/permissions are ambiguous.
3. **Verify** each identifier (cite the source in your reply).
4. **Build** following the standards below.
5. **Debug/Test** — lint + in-game test plan with expected output and rollback.
6. **Record** — CHANGELOG.md `[Unreleased]`; re-generate CODEBASE_MAP.md if structure changed.

## Standards
- Layout: `fxmanifest.lua`, `SECURITY.md`, `config/{shared,server,client}.lua`, `server/` (incl. `security.lua`), `client/`, `shared/`, locale folder.
- `local` everything; `Config` is the only global you add.
- Events: `resource:server:action` / `resource:client:action`.
- Server validates: source, character, job/grade, distance, amounts (from `ServerConfig`), cooldowns, replay. Every client→server event goes through `NXSecurity.RegisterProtectedEvent` (or the resource's existing gate).
- Secrets only in `config/server.lua` via convars (server_scripts only). Nothing secret in shared/client/NUI.
- Performance: no idle per-frame loops, no network spam, cleanup on `onResourceStop`.
- Tebex delivery commands: console-only, idempotent on `{transaction}`, amounts from `ServerConfig`. Secrets never committed.
- Parameterised SQL only. Clean up entities/blips/prompts on `onResourceStop`.
- No `Wait(0)` loops without distance-based sleep.
- `Config.Debug` gates all debug prints.

## Definition of done
- [ ] Lint passes on changed files
- [ ] `security_scan.py` shows no critical/high (or a justified `nx-ignore`)
- [ ] `SECURITY.md` updated for security-relevant changes (Sinhala + English)
- [ ] All identifiers cited or marked TODO(verify)
- [ ] Test plan given
- [ ] CHANGELOG.md updated
- [ ] CODEBASE_MAP.md regenerated if resources/events/exports/DB changed
