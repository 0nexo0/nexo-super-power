---
description: Tebex work for RedM (VORP or RSG Core) — delivery commands for a package, audit existing Tebex code, webhook handler, or escrow prep for a paid resource
argument-hint: <package | audit | webhook | escrow> <details>
---
Use the `redm-vorp-dev` skill. Read `${CLAUDE_PLUGIN_ROOT}/skills/redm-vorp-dev/references/tebex.md` FIRST — it has the verified facts,
the doc page list and the console-only delivery pattern. Before relying on any Tebex detail not in that file, fetch the linked `.md`
page (or use the Tebex docs MCP). Tebex docs name FiveM, not RedM: anything RedM-specific is `unverified` until tested.

Task: $ARGUMENTS

Pick the mode from the first word (if missing or unclear, ask which one):

### `package <what the package gives>` — e.g. `package VIP 30 days: 50 gold + horse`
1. Grep the repo for existing Tebex code (`tebex`, `sv_tebexSecret`, console-only `RegisterCommand`). Reuse it if present.
2. Spec: package name, what is delivered, one-off vs subscription (expiry command?), online/offline handling.
3. Write a console-only server command (`source ~= 0` → return), amounts/items from `ServerConfig.Tebex` (config/server.lua), idempotent on `{transaction}`
   (DB table of delivered transactions), offline queue delivered on character select, and logging (identifier + charid + transaction).
   Use the detected framework (VORP → vorp-patterns.md, RSG → rsg-patterns.md). Verify every currency/item/job call for the installed version — `TODO(verify)` otherwise.
4. Give the exact command line to paste into the Tebex package, using only documented variables from tebex.md
   (e.g. `mycmd {id} {transaction}`), and say how to check what `{id}` contains on RedM with a test purchase.
5. Expiry/refund: matching remove command for subscriptions; note `payment.refunded` / `payment.dispute.*` handling.
6. Lint, test plan (Tebex "test package" page from tebex.md + server console output), CHANGELOG under Added/Security/Database.

### `audit [path]`
Delegate to the `vorp-verifier` agent for Tebex-related code (default: grep the whole repo). Report: player-callable delivery
commands, missing idempotency, amounts taken from args instead of Config, missing offline path, committed `sv_tebexSecret`,
webhook handlers without `X-Signature` / IP / validation checks. Table + fixes. Do not edit unless asked.

### `webhook <events>`
Only if the user really needs webhooks (most servers only need delivery commands — say so). Implement the checks from tebex.md:
raw-body SHA256 → HMAC-SHA256 with secret vs `X-Signature`, source-IP allowlist, `validation.webhook` reply with the same `id`,
handle only the listed event types. Secret from a convar, never hard-coded. Mark any CFX HTTP-handler API `TODO(verify)` unless found in repo/[cfx-docs].

### `escrow <resource>`
Prepare a paid resource for Cfx Asset Escrow: check file types are supported (Lua/YFT/YDD/YDR; NUI is not), add `escrow_ignore`
for `config/shared.lua`, `config/server.lua`, `config/client.lua`, locales and any buyer-editable files, move all tunables into those files, check size < 1 GB, list what the buyer
can and cannot edit. Then CHANGELOG.

End with the skill's Summary block.
