# RSG Core patterns — CHECK BEFORE USE

Use this file instead of `vorp-patterns.md` when the server runs **RSG Core** (folder `rsg-core` in `resources/`).
RSG is a different framework from VORP — never mix their APIs in one resource unless the repo already bridges them.

> Checked against https://www.rsgcore.com/docs/rsg-core/ and https://www.rsgcore.com/docs/rsg-inventory/ on 2026-11-26.
> Like VORP: repo code > installed rsg-* source > docs. Read the installed `rsg-core/fxmanifest.lua` version first.

## Sources (tag `[rsg-docs]` / `[rsg-src]`)
| Topic | URL |
|---|---|
| All docs (one page per resource) | https://www.rsgcore.com/docs/ · guides https://www.rsgcore.com/guides/ · resource list https://www.rsgcore.com/resources/ |
| Core | https://www.rsgcore.com/docs/rsg-core/ — raw: https://raw.githubusercontent.com/Rexshack-RedM/rsg-core/main/DOCS.md |
| Inventory | https://www.rsgcore.com/docs/rsg-inventory/ — raw: https://raw.githubusercontent.com/Rexshack-RedM/rsg-inventory/main/DOCS.md |
| Any other resource | `https://www.rsgcore.com/docs/<resource>/` (e.g. `rsg-target`, `rsg-banking`, `rsg-stables`, `rsg-medic`) — each repo has a `DOCS.md` |
| Source code | https://github.com/Rexshack-RedM (`rsg-core`, `rsg-inventory`, …) · txAdmin recipe https://github.com/Rexshack-RedM/txAdminRecipe |
| Setup generator | https://www.rsgcore.com/setup/ |

Prefer the **raw DOCS.md** (or the local mirror from `/redm-vorp:sync-refs`) over the HTML page — it's the full text, no summarising.
The rsg-core doc page is long (29 sections) — fetch with an offset or grep the local `DOCS.md` for the section you need.

## Checked against the latest RSG source (local cache, 2026-12-17)
Latest seen: `rsg-core` 3.8.1, `rsg-inventory` 3.7.0. Installed version still wins.
| Call | Where it is defined (latest source) |
|---|---|
| `exports['rsg-core']:GetCoreObject()` | `[rsg-src: rsg-core/server/main.lua:7]` (client: `client/main.lua:8`) |
| `Player.Functions.AddMoney(moneytype, amount, reason)` / `RemoveMoney(...)` | `[rsg-src: rsg-core/server/player.lua:372, 387]` |
| `exports['rsg-inventory']:AddItem(target, name, amount, info, slot, reason)` | `[rsg-src: rsg-inventory/server/main.lua:479]`, exported by `server/compat.lua:109` |
| `RemoveItem(target, name, amount, slot, reason)` · `CanCarry(target, name, amount)` | `[rsg-src: rsg-inventory/server/main.lua:499, 545]` |
| Legacy player-object `AddItem(item, amount, slot, info, reason)` | `[rsg-src: rsg-inventory/server/compat.lua:116]` |

## Load order / manifest
- Manual install order: `ensure oxmysql`, `ensure ox_lib`, `ensure rsg-core` (then rsg resources). `[rsg-docs: home]`
- The rsg-core docs say rsg-core itself has no ox_lib dependency; other rsg resources may use it — check their fxmanifest. `[rsg-docs: rsg-core §5]`
- fxmanifest conventions: see rsg-core docs §2 "Resource Setup (fxmanifest)" — mirror an existing rsg resource in the repo.

## Core object & player (server)
```lua
local RSGCore = exports['rsg-core']:GetCoreObject()              -- [rsg-docs: rsg-core §1]
local Player  = RSGCore.Functions.GetPlayer(source)              -- [rsg-docs: rsg-core §6-7] accepts a server id
if not Player then return end
-- Player.PlayerData: source, citizenid, license, cid, name, money, charinfo, job, gang, metadata, position, items, weight/slots, optin
```

## Money  `[rsg-docs: rsg-core §8]`
Types: `cash`, `gold`, `bank`, `bloodmoney`.
```lua
if Player.Functions.RemoveMoney('cash', 25, 'bought-horse') then ... end
Player.Functions.AddMoney('cash', 50, 'delivery-reward')
```

## Items  `[rsg-docs: rsg-inventory]`
```lua
local ok, err = exports['rsg-inventory']:AddItem(src, 'bread', 1, nil, nil, 'shop-purchase') -- (target, name, amount?, info?, slot?, reason?)
-- err: 'too_heavy' | 'no_space' | 'carry_limit' | 'invalid_item'
local ok2, err2 = exports['rsg-inventory']:CanCarry(src, 'bread', 1)      -- use instead of legacy CanAddItem
exports['rsg-inventory']:RemoveItem(src, 'bread', 1, nil, 'eaten')       -- (target, name, amount?, slot?, reason?) → ok
exports['rsg-inventory']:HasItem(src, 'bread', 1)                        -- items: name | {names} | {name=count}
exports['rsg-inventory']:GetItemCount(src, 'bread')
exports['rsg-inventory']:GetItemByName(src, 'bread')                     -- lowest slot first, or nil
```
Note: rsg-inventory docs say the legacy AddItem order `(target, name, amount, slot, info, reason)` is also accepted — match what the repo uses, don't mix.
Shared item **definitions** (not player inventory): `exports['rsg-core']:AddItem(name, {...})` / `UpdateItem` / `RemoveItem(name)` `[rsg-docs: rsg-core §10]`.
Stashes: prefer `OpenStash` over the legacy `OpenInventory(src, id, {...})` form.

## Usable items / callbacks / notify / events
```lua
RSGCore.Functions.CreateUseableItem('bandage', function(source, item) ... end)      -- [rsg-docs: rsg-core §11]

-- server                                                                           -- [rsg-docs: rsg-core §5]
RSGCore.Functions.CreateCallback('myres:server:getData', function(source, cb, arg1) cb(result) end)
-- client
RSGCore.Functions.TriggerCallback('myres:server:getData', function(result) ... end, arg1)
-- AwaitCallback exists as the replacement for lib.callback.await — check §5 for its signature before use

RSGCore.Functions.Notify(source, 'Not enough cash', 'error', 4000)                  -- [rsg-docs: rsg-core §15] (server form)

AddEventHandler('RSGCore:Server:PlayerLoaded', function(Player) ... end)            -- [rsg-docs: rsg-core §20]
RegisterNetEvent('RSGCore:Client:OnPlayerLoaded', function()
    PlayerData = RSGCore.Functions.GetPlayerData()
end)
```
Jobs/gangs/multi-job (§9), permissions (§12), commands (§13), prompts (§18), routing buckets (§19), state bags (§21),
DB schema (§28) and **Security Notes (§26)** — fetch that section when the task touches them.

## Server-authoritative checklist (same as VORP)
- [ ] `GetPlayer(source)` not nil
- [ ] Job/gang/grade re-checked on server
- [ ] Distance re-checked server-side for interactions
- [ ] Prices/amounts from server Config; check `RemoveMoney` / `AddItem` return values
- [ ] Cooldown on spammable events
- [ ] Network events go through `NXSecurity.RegisterProtectedEvent` (or an equivalent existing gate) — see `security-baseline.md`
