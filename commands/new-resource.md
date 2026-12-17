---
description: Scaffold a new VORP or RSG Core resource — verified APIs only, security layer and performance rules built in
argument-hint: <resource_name> <what it should do>
---
Use the `redm-vorp-dev` skill. Task: $ARGUMENTS

1. Read CODEBASE_MAP.md; pick the 1–2 most similar existing resources and read their fxmanifest + main files. Mirror their style.
   Check Tier 4 discovery sources (`references/sources.md`) for an existing maintained release and tell the user if one fits.
2. Write a short spec: client/server split, events (and what the client may choose vs what the server derives), config keys
   (shared vs server), DB, items, honeypot names. List every external API/native/prop/anim/scenario with its source tag.
   Anything without a source → stop and ask, or mark TODO(verify).
3. Look each one up (local cache / approved sources). Use the `vorp-verifier` agent if more than ~5 lookups.
4. Scaffold (layout in `references/coding-standards.md`):
   - `fxmanifest.lua` (server order: `@oxmysql/lib/MySQL.lua` if DB → `config/server.lua` → `server/security.lua` → `server/main.lua`)
   - `config/shared.lua` (with `Config.Debug = false`), `config/server.lua` (from `${CLAUDE_PLUGIN_ROOT}/templates/security/config/server.lua`, convar renamed)
   - `server/security.lua` (copy of `${CLAUDE_PLUGIN_ROOT}/templates/security/server/security.lua`, unchanged)
   - `server/main.lua` — every network event via `NXSecurity.RegisterProtectedEvent`, commands via `NXSecurity.RegisterCommand`, 1–3 honeypots
   - `client/main.lua` — distance/state-based sleeps, cleanup on `onResourceStop`
   - `sql/` migration if a table is needed (not applied), locale folder if the repo uses locales
   - `SECURITY.md` — bilingual, from `skills/nexocheat/references/security-md-template.md`
5. Run `lint-lua.sh` and `security_scan.py` on the new resource — no critical/high left. Give the in-game test plan,
   update CHANGELOG.md (Added + Security), re-run the map.
