# VORP patterns — CHECK BEFORE USE

> These are starting points, not truth. VORP APIs change between versions.
> Before using any call below: (1) grep the repo for an existing usage, (2) confirm on
> the matching `.md` doc page below (or the installed VORP source). If the repo's vorp_core version
> differs, the repo wins.

| Topic | Doc page (fetch the .md) | Installed source to grep |
|---|---|---|
| Core object, users, characters, currency, job, notify, callbacks, instancing, statebags | https://docs.vorp-core.com/api-reference/core.md | `resources/**/vorp_core/` |
| Items, weapons, usable items, canCarry, inventory events | https://docs.vorp-core.com/api-reference/inventory.md | `resources/**/vorp_inventory/` |
| Character creation events/exports | https://docs.vorp-core.com/api-reference/characters.md | `resources/**/vorp_character/` |
| Menus / inputs / progressbar | https://docs.vorp-core.com/api-reference/menu.md · inputs.md · progressbar.md | `vorp_menu/`, `vorp_inputs/`, `vorp_progressbar/` |
| vorp_lib modules | https://docs.vorp-core.com/api-reference/lib.md | `vorp_lib/` |
| All pages | https://docs.vorp-core.com/llms.txt | — |

## Checked against the latest VORP source (local cache, 2026-12-17)
Latest release seen: `vorp_core` 3.4, `vorp_inventory` 1.1. **Your installed version still wins** — re-grep it.
| Call | Where it is defined (latest source) |
|---|---|
| `exports.vorp_core:GetCore()` | `[vorp-src: vorp_core/server/apicontroller.lua:285]` (client export too: `client/clientapi.lua:143`) |
| `Core.getUser(source)` → user or nil | `[vorp-src: vorp_core/server/apicontroller.lua:45]` |
| `user.getUsedCharacter` (property, not a call) | `[vorp-src: vorp_core/server/class/user.lua:125]` |
| `character.addCurrency(currency, quantity)` | `[vorp-src: vorp_core/server/class/character.lua:366]` |
| `exports.vorp_inventory:addItem(source, name, amount, metadata, cb, allow, degradation, percentage)` | `[vorp-src: vorp_inventory/server/services/inventoryApiService.lua:286, 2024]` |
| `exports.vorp_inventory:subItem` · `canCarryItem` · `registerUsableItem` | `[vorp-src: vorp_inventory/server/services/inventoryApiService.lua:2018-2027]` |
Read the function body for return values / callbacks before relying on them (e.g. whether `addItem` returns a boolean or uses `cb`).

## Find the installed versions first
```bash
grep -n "version" resources/**/vorp_core/fxmanifest.lua resources/**/vorp_inventory/fxmanifest.lua 2>/dev/null
```

## Core object (newer VORP)
```lua
local Core = exports.vorp_core:GetCore()   -- [vorp-docs: core.md#Export]
```
Older resources may use `TriggerEvent("getCore", function(core) ... end)`. Match what the repo uses.

## Server: get the player's character
```lua
local user = Core.getUser(source)              -- [vorp-docs: core.md#Users]
if not user then return end
local character = user.getUsedCharacter        -- [vorp-docs: core.md#Characters] property in current docs; older versions differ
-- character.identifier, character.charIdentifier, character.money, character.job ...
```

## Currency / items / notify / callbacks
Look these up every time in the docs sections:
- Character → currency add/remove
- Inventory → add/remove/can-carry items, register usable items — called as `exports.vorp_inventory:<name>(...)`
- Notify → tip/right-tip/objective notifications
- Callback → register (server) / trigger (client)

Write the verified signature into a comment the first time it is used in a file:
```lua
-- [vorp-src: vorp_inventory/server/services/inventoryApiService.lua:286] addItem(source, name, amount, metadata, cb, allow, degradation, percentage) checked YYYY-MM-DD
```

## Server-authoritative checklist
- [ ] Validate `source` exists and has a character
- [ ] Re-check job/grade/permission on server
- [ ] Re-check distance (server-side coords) for interaction events
- [ ] Re-check price / amount from server `Config`, never from client args
- [ ] Rate-limit or cooldown spammable events
- [ ] Network events go through `NXSecurity.RegisterProtectedEvent` (or an equivalent existing gate) — see `security-baseline.md`
