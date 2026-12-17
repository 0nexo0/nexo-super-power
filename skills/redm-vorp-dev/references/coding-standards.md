# Coding standards

## Resource layout (one layout for new resources and for nexocheat-hardened ones)
```
resource_name/
├── fxmanifest.lua      -- fx_version 'cerulean', game 'rdr3', rdr3_warning line, lua54 'yes'
├── SECURITY.md         -- bilingual security notes (Sinhala + English)
├── config/
│   ├── shared.lua      -- client-safe tunables (shared_scripts). Global table: Config
│   ├── client.lua      -- optional client-only UI settings
│   └── server.lua      -- server-only: secrets via convars, prices, rewards, thresholds (server_scripts ONLY). Global: ServerConfig
├── server/
│   ├── security.lua    -- NXSecurity (from templates/security/server/security.lua)
│   └── main.lua
├── client/main.lua
├── shared/             -- optional shared non-config code
└── locale/en.lua       -- if the project uses locales (follow the repo's folder name: locale/, locales/ or languages/)
```
When editing an **existing** resource, keep its current layout unless the task is `/redm-vorp:nexocheat`; never move
files as a side effect of a small fix. No magic numbers in logic: tunables live in `config/`.

Manifest:
- Mirror the manifest of an existing resource in the repo (same rdr3_warning line, same deps style).
- `[cfx-docs]` says `lua54` is deprecated (all Lua runs 5.4 since June 2025) — keeping `lua54 'yes'` is harmless; follow the repo.
- `rdr3_warning`: copy the exact line from an existing working resource; if the server prints the "pre-release warning" message for a resource, that resource is missing it.
- DB resources: `server_script '@oxmysql/lib/MySQL.lua'` before your server files + `dependency 'oxmysql'` `[oxmysql]`.
- Server order: `@oxmysql/lib/MySQL.lua` → `config/server.lua` → `server/security.lua` → other server files.
- Prefer explicit file lists over globs when load order matters.

## Lua
- `local` everything. Globals you may add: `Config`, `ServerConfig`, `NXSecurity` (and whatever the repo already uses).
- Names: `camelCase` locals/functions, `PascalCase` for tables/modules, `UPPER_SNAKE` for constants.
- Event names: `resourceName:server:action` / `resourceName:client:action`.
- In event handlers, capture `local src = source` on the first line — `source` changes after a `Wait`/await.
- No `while true do Wait(0)` without a sleep strategy — see `performance.md`.
- Clean up on `onResourceStop` (delete spawned entities, blips, prompts).
- DB: use the same library the repo uses (usually `oxmysql`). Parameterised queries only (`?` placeholders — https://coxdocs.dev/oxmysql/placeholders).
- Sync per-entity/per-player data with state bags rather than spamming events where the repo already does so `[cfx-docs: state-bags]`.

## Paid / Tebex resources
- Escrow: keep `config/shared.lua`, `config/server.lua`, `config/client.lua` and locales in `escrow_ignore` (buyers must edit them); no NUI in escrowed files (unsupported) `[cfx-escrow]`.
- Tebex delivery commands: console-only (`source == 0`), idempotent on `{transaction}`, amounts from `ServerConfig` — see `references/tebex.md`.

## Security
- Follow `security-baseline.md` for every change.
- Never `TriggerClientEvent(-1, ...)` with private data.
- Log economic actions (money/items) with identifier + charid (+ Tebex transaction id when applicable).
- Secrets (`sv_tebexSecret`, DB strings, webhook URLs) live in a git-ignored cfg as convars, never in the repo.
