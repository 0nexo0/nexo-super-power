# Security baseline — applies to EVERY script you write or change

This is the minimum for any new resource and for any part of an existing resource you touch.
Full hardening of a whole existing resource is `/redm-vorp:nexocheat <resource>` (alias `/redm-vorp:secure`).

## 1. Layout (new resources; existing ones are normalised by nexocheat)
```
<resource>/
├── fxmanifest.lua
├── SECURITY.md              -- bilingual (Sinhala + English), see skills/nexocheat/references/security-md-template.md
├── config/shared.lua        -- client-safe settings            (shared_scripts)
├── config/client.lua        -- optional client-only UI settings (client_scripts)
├── config/server.lua        -- secrets, prices, rewards, thresholds, private coords (server_scripts ONLY)
├── server/security.lua      -- NXSecurity, copied from ${CLAUDE_PLUGIN_ROOT}/templates/security/server/security.lua
├── server/*.lua
├── client/*.lua
├── shared/*.lua             -- only shared non-config code
└── locale/ (or the repo's existing locales/ / languages/ folder) · html/ · sql/
```
Manifest server order: `'@oxmysql/lib/MySQL.lua'` (if DB) → `'config/server.lua'` → `'server/security.lua'` → other server files.

## 2. Every client → server request
- Register it with `NXSecurity.RegisterProtectedEvent(name, opts, handler)` (or the resource's existing equivalent gate):
  `schema` for every argument (bounded strings, integer ranges, enums), a `rateLimit`/`cooldown`,
  `permission` for job/gang/rank (re-checked at action time), `near` for interactions, `validate` for state/ownership.
- The client sends **intent only** (which item, which shop, how many within a bound). Prices, rewards, payouts, XP,
  item metadata and targets are derived on the server from `config/server.lua` or the database.
- `source` comes from the server. Never accept a source/identifier/charid/job from the client.
- Check the return value of every money/item call; on failure undo what was already done — no partial mutation.
- One-time actions (purchase, payout, job finish, Tebex delivery): `NXSecurity.ClaimOnce(key)` or a server token
  (`IssueToken` → `ConsumeToken`), plus a UNIQUE key in the DB when it must survive restarts.
- Internal server-only events: `AddEventHandler`, never `RegisterNetEvent`.

## 3. Callbacks, commands, exports
- Framework callbacks (VORP / RSG): call `NXSecurity.Check(src, 'cb:name', opts, args)` at the top and return early on failure.
- Commands that change state: `NXSecurity.RegisterCommand(name, { ace = 'group.admin' } | { consoleOnly = true }, fn)`.
- Exports that change state: document who may call them; validate arguments the same way.

## 4. Secrets and data
- Webhooks, API keys, `sv_tebexSecret`, DB strings: convars from a git-ignored cfg, read only in `config/server.lua`.
- Nothing secret in `shared_scripts`, `client_scripts`, `files {}`, NUI, client events or error messages.
- SQL: `?` placeholders only (`[oxmysql]`). No `..` or `string.format` with values.
- Logs: identifier + charid + action; never IPs, passwords, tokens or full payloads.

## 5. Detection (supplementary)
- 1–3 honeypot events per resource with `NXSecurity.RegisterHoneypot(name)`; grep the whole workspace first to
  prove nothing calls them. A trigger is evidence, not proof. `KickThreshold = 0` unless the owner sets a policy.

## 6. Check before finishing
```bash
python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resource_dir>      # no critical/high left (or justified nx-ignore)
bash ${CLAUDE_PLUGIN_ROOT}/scripts/lint-lua.sh <resource_dir>
```
The PostToolUse hook runs both on every edited `.lua` file and reports high+ findings back to you.
