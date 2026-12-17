# RedM / VORP Resource Audit Checklist

Use actual source code and installed framework APIs (VORP or RSG Core). Do not assume a particular release or inventory implementation.
Start from the scanner: `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resource> --format md` — then confirm each lead in the code.

## Resource discovery
- [ ] `fxmanifest.lua` / legacy manifest
- [ ] client and server Lua
- [ ] shared scripts/config
- [ ] NUI HTML/JS/CSS
- [ ] SQL schema/migrations
- [ ] locale files
- [ ] dependencies and exports
- [ ] commands and callbacks
- [ ] folder layout: server Lua in `server/`, client Lua in `client/`, config in `config/`, locale Lua in the locale folder, no Lua at root except the manifest
- [ ] server-only config (`config/server.lua`) listed only under `server_scripts`

## Event audit
- [ ] Every `RegisterNetEvent` inventoried
- [ ] Every `AddEventHandler` classified
- [ ] Every `TriggerServerEvent` mapped to server handler
- [ ] Every server-to-client event mapped to client handler
- [ ] Internal-only events not network registered
- [ ] No client-provided source/character identity trusted
- [ ] `local src = source` captured before any Wait/await
- [ ] No client-side permission checks treated as security

## Economy and inventory
- [ ] Money amount derived/validated server-side
- [ ] Item name/count/metadata allowlisted
- [ ] Inventory capacity and ownership checked server-side
- [ ] Purchase price from server config/database
- [ ] Rewards and XP calculated server-side
- [ ] Duplicate payout/purchase/crafting completion prevented (ClaimOnce / server token / DB unique key)
- [ ] Async double submit prevented (exclusive in-flight lock while the handler awaits DB)
- [ ] Every money/item call's return value checked; failures undone (no partial mutation)
- [ ] Database operations parameterized and transactional where needed

## World and interaction
- [ ] Proximity and target validation server-side where reliable
- [ ] Job/gang/rank/role checks repeated at action time
- [ ] Entity/network IDs validated before use
- [ ] State transitions validated
- [ ] Client coordinates not accepted as proof
- [ ] Public presentation coordinates distinguished from private validation coordinates

## Configuration and operations
- [ ] Webhooks and tokens server-only
- [ ] DB credentials not in resource/client config
- [ ] Admin command permissions checked server-side
- [ ] Debug mode cannot disclose secrets
- [ ] No secret returned through NUI or client events
- [ ] Logs do not leak sensitive payloads

## Detection
- [ ] Per-event rate limits
- [ ] Payload schema validation
- [ ] Replay/duplicate detection
- [ ] Structured audit records
- [ ] Honeypots have no legitimate caller
- [ ] Honeypot alert not treated as conclusive proof
- [ ] Discord logging is rate-limited and safely escaped
- [ ] Evidence retention is configurable

## Compatibility
- [ ] Existing event contracts preserved or migrated completely
- [ ] Exports/callbacks preserved
- [ ] Manifest load order correct
- [ ] Framework APIs verified against installed version
- [ ] Character switch/player drop cleanup
- [ ] NUI behavior preserved
- [ ] SQL migration documented, not applied to production without approval
