# Tebex (store, delivery commands, webhooks) + Cfx Asset Escrow

Use this file when a task involves: selling/delivering items, money, VIP, whitelist or vehicles/horses via Tebex;
commands Tebex runs on the server; Tebex webhooks / APIs; or packaging a paid resource with Asset Escrow.

> Facts below were checked against the docs on 2026-11-26. Tebex docs change — re-fetch the `.md` page before relying on a detail.
> **Tebex's docs only name FiveM, not RedM.** RedM uses the same Cfx server, but treat RedM-specific behaviour as
> `unverified` until tested on your server.

## Sources (tag `[tebex]` / `[cfx-escrow]`)
| Topic | URL (fetch the `.md`) |
|---|---|
| Creator docs index | https://docs.tebex.io/creators/llms.txt |
| Developer docs index | https://docs.tebex.io/developers/llms.txt |
| Docs search MCP (creators / developers) | https://docs.tebex.io/creators/~gitbook/mcp · https://docs.tebex.io/developers/~gitbook/mcp (wired in `.mcp.json`) |
| FiveM/Cfx server setup | https://docs.tebex.io/creators/tebex-control-panel/game-servers/fivem.md |
| FiveM server wrapper | https://docs.tebex.io/creators/tebex-control-panel/game-servers/fivem/fivem-server-wrapper.md |
| Commands & variables | https://docs.tebex.io/creators/command-management/an-introduction-to-commands.md |
| Command troubleshooting / resending | https://docs.tebex.io/creators/command-management/command-troubleshooting.md · https://docs.tebex.io/creators/command-management/resending-commands.md |
| Packages (create / test) | https://docs.tebex.io/creators/tebex-control-panel/how-to-create-packages/how-to-create-a-package.md · https://docs.tebex.io/creators/tebex-control-panel/how-to-create-packages/how-to-test-a-package.md |
| FiveM package best practices / Cfx Marketplace | https://docs.tebex.io/creators/growth-and-success/fivem-best-practices-for-packages.md · https://docs.tebex.io/creators/growth-and-success/cfx-marketplace.md |
| Custom variables | https://docs.tebex.io/creators/tebex-control-panel/settings/custom-variables.md |
| Game Server API (overview / auth / errors) | https://docs.tebex.io/developers/game-server-api/overview.md · https://docs.tebex.io/developers/game-server-api/authentication.md · https://docs.tebex.io/developers/game-server-api/error-handling.md |
| Webhooks | https://docs.tebex.io/developers/webhooks/overview.md · https://docs.tebex.io/developers/webhooks/login-webhooks.md |
| Headless API (custom storefront) | https://docs.tebex.io/developers/headless-api/introduction.md · https://docs.tebex.io/developers/headless-api/endpoints.md |
| Checkout API | https://docs.tebex.io/developers/checkout-api/overview.md · https://docs.tebex.io/developers/checkout-api/endpoints.md |
| Official Cfx plugin source | https://github.com/BuycraftPlugin/Tebex-FiveM (linked from the Game Server API overview) |
| Asset Escrow | https://docs.fivem.net/docs/server-manual/asset-escrow/ · `escrow_ignore` in https://docs.fivem.net/docs/scripting-reference/resource-manifest/ |

## Verified facts
**Server connection** `[tebex: game-servers/fivem.md]`
- Secret goes in `server.cfg`: `sv_tebexSecret "YOUR_TEBEX_SECRET_KEY"`. Never commit the real key — keep it in a git-ignored cfg that `server.cfg` `exec`s.
- The integration polls for new purchase commands every 60 seconds; commands support offline delivery with the native integration. RCON/MySQL options exist but the native integration is recommended.

**Commands & variables** `[tebex: an-introduction-to-commands.md]`
- Universal variables: `{id}` `{username}` `{transaction}` `{server}` `{price}` `{currency}` `{time}` `{date}` `{email}` `{ip}`
  `{packageId}` `{packageName}` `{packagePrice}` `{packageExpiry}` `{purchaserName}` `{purchaserUuid}` `{purchaseQuantity}`.
- FiveM-specific: `{hexid}`. No RedM-specific variable is documented — check what `{id}` / `{hexid}` actually contain on your server before mapping to a VORP identifier.
- Commands usually run 1–3 minutes after payment. **Global** commands run once per payment (not per package) and on **all** servers, even if restricted by server tag.

**Game Server API** `[tebex: game-server-api/authentication.md]`
- HTTPS only; secret in header `X-Tebex-Secret`. Endpoint paths are not on that page — get them from the API reference or the plugin source, don't invent them.

**Webhooks** `[tebex: webhooks/overview.md]`
- Verify `X-Signature`: SHA256 of the **raw** body, then HMAC-SHA256 of that hash with the webhook secret (hex). Compute before parsing JSON. Mismatch → ignore.
- Only accept from `18.209.80.3` and `54.87.231.232` (otherwise respond 404).
- Endpoint must first answer `type: "validation.webhook"` with 200 and JSON `{ "id": <same id> }`.
- Types: `payment.completed`, `payment.declined`, `payment.refunded`, `payment.dispute.opened|won|lost|closed`,
  `recurring-payment.started|renewed|ended|cancellation.requested|cancellation.aborted`, `validation.webhook`.

**Asset Escrow** `[cfx-escrow]`
- Supported: Lua, YFT, YDD, YDR. **NUI is not supported.** Max 1 GB. Created assets can't be transferred to another account.
- `escrow_ignore { ... }` in fxmanifest leaves files readable (single file, `folder/*.ext`, `folder/**/*.ext`). Put `config/shared.lua`, `config/server.lua`, `config/client.lua`, locales and anything buyers must edit there (server config stays server-only even when readable).
- Sold through a Tebex package of type "FiveM Asset"; unauthorized servers get "You lack the required entitlement". Re-upload replaces the old version.
- Escrowed code can't be read — so it can't be "verified" by grep. Use only the asset's documented exports/events and mark the rest `unverified`.

## Pattern: delivering a Tebex purchase in VORP
Tebex runs a **server console command**. Make that command console-only and validate everything:
```lua
-- server/tebex.lua  — every API below: verify [cfx-docs] / [vorp-docs] for your version before use
local Core = exports.vorp_core:GetCore()                       -- [vorp-docs: core.md#Export]

RegisterCommand('tebex_givegold', function(src, args)          -- [cfx-docs] verify RegisterCommand signature
    if src ~= 0 then return end                                -- console only: players must never trigger this
    -- (or: NXSecurity.RegisterCommand('tebex_givegold', { consoleOnly = true }, fn) — logs player attempts too)
    local target, amount, tx = tonumber(args[1]), tonumber(args[2]), args[3]
    if not target or not amount or amount <= 0 or amount > ServerConfig.Tebex.MaxGold then return end
    -- idempotency: store tx ({transaction}) in your DB and skip if already delivered (Tebex can resend commands)
    -- offline player: Core.getUser(target) returns nil → queue by identifier in DB and deliver on character select
    local user = Core.getUser(target)                          -- [vorp-docs: core.md#Users]
    if not user then return end -- TODO(verify): offline queue
    -- add currency via the Character API from core.md#Characters  -- TODO(verify) exact method for installed version
    print(('[tebex] delivered %s gold to %s tx=%s'):format(amount, target, tx))
end, true)
```
**RSG Core version** of the same delivery (verified calls from `rsg-patterns.md`):
```lua
local RSGCore = exports['rsg-core']:GetCoreObject()                     -- [rsg-docs: rsg-core §1]
-- inside the same console-only command, after validation + idempotency check:
local Player = RSGCore.Functions.GetPlayer(target)                      -- [rsg-docs: rsg-core §6-7]
if not Player then return end -- TODO(verify): offline queue keyed by citizenid
Player.Functions.AddMoney('gold', amount, 'tebex:' .. tostring(tx))     -- [rsg-docs: rsg-core §8]
```
Tebex package command (example): `tebex_givegold {id} 50 {transaction}` — confirm what `{id}` holds on RedM first.

Checklist:
- [ ] Command rejects `src ~= 0`
- [ ] Amounts/items come from `ServerConfig` (config/server.lua), not from purchase-time text
- [ ] Idempotent on `{transaction}` (resends, double delivery)
- [ ] Offline delivery path (DB queue keyed by license/identifier)
- [ ] Refund/chargeback handling (`payment.refunded`, `payment.dispute.*` webhooks or manual)
- [ ] Logged with identifier + charid + transaction
- [ ] `sv_tebexSecret` not committed
