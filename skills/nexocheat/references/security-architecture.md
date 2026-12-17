# CV Security Architecture Reference

## Trust model

The game client is untrusted. A client can inspect client-delivered Lua/JS/assets, alter local state, invoke exposed network events, replay requests, and send malformed payloads. Server-side Lua is not normally delivered to clients, but server source can leak through host compromise, file access, backups, source control, or operator mistakes.

The objective is not to hide event names. The objective is to ensure a client cannot cause a valuable state change unless the server independently authorizes it.

## Event categories

| Category | Recommended handling |
|---|---|
| Client intent to server | Network event/callback with strict server validation |
| Server-only internal logic | `AddEventHandler` or local function; avoid network registration |
| Server to client UI/presentation | Client handler; no authority granted |
| Client-only presentation/input | Client code; treat all resulting requests as untrusted |
| Admin command | Server-side permission checks and audit |

Never register an internal server-only event as a network event merely for convenience.

## Server-authoritative transaction pattern

1. Receive the request; use the server-provided `source`.
2. Resolve the current character from the server-side framework.
3. Validate payload shape, types, bounds, and allowed values.
4. Verify permissions and current game state.
5. Derive costs/rewards from server-owned data.
6. Apply rate limit and idempotency/replay checks.
7. Perform the database/inventory transaction.
8. Record an audit result.
9. Send only the minimum result needed by the client.

A failed check must not partially mutate money, inventory, ownership, or database state.

## Configuration split

- `config/server.lua`: secrets, webhook URLs, privileged commands, anti-cheat thresholds, private validation settings.
- `config/shared.lua`: only values genuinely needed by both sides and safe for clients to read.
- `config/client.lua`: presentation defaults and client-only UI settings.

Nexocheat and new resources share this standard layout (Phase 1.5 / coding-standards.md): all config in `config/`, server Lua in `server/`, client Lua in `client/`, shared non-config code in `shared/`, locale Lua in the locale folder. The reusable gate is `server/security.lua` (NXSecurity) from the plugin template. Keep the existing global table names when splitting. The manifest must load server-only config only in server scripts. A file called `config.lua` is not private merely because of its filename.

Public map/blip coordinates may be client-safe. Hidden stash locations, secret interiors, validation-only coordinates, and anti-abuse thresholds should remain server-side if they are not needed for rendering.

## Rate limiting

Use server-side per-source/per-event buckets (NXSecurity: fixed window per player per event, plus cooldowns on accepted calls). Handle player drop and character changes to clean state. Avoid a single global limiter that lets one player affect everyone. Use a monotonic timer where available and account for wraparound. Do not use client timestamps as trusted clocks.

## Replay / idempotency

For one-time operations, use server-generated transaction identifiers or state transitions and enforce uniqueness in server/database state. A client nonce can help correlate a request but is not proof of authenticity. Use database unique constraints/transactions where appropriate.

## Risk scoring

Risk scores should be explainable and configurable. Correlate independent signals. Avoid automatic permanent bans from one signal. Prefer reject → evidence → alert → temporary containment → admin review.

## Limits

- `GetInvokingResource()` can help in some server-side resource-call contexts; it does not reveal the external cheat executor behind a client network event.
- Server generally cannot reliably identify the cheat menu/executor name from a network event.
- A server cannot prove a player is cheating merely because an event exists in client files.
- A honeypot trigger is evidence of a suspicious request, not conclusive attribution.
- No global standalone resource can automatically secure all other resources without explicit integration.
