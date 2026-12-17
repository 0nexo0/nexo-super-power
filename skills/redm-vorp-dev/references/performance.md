# Performance rules (client + server)

Goal: idle resources ≈ 0.00 ms in `resmon`; active ones stay low and only work near the player.
Measure, don't guess: `resmon 1` in F8 (client) and the server profiler `[cfx-docs: debugging/]`.
Only make changes that keep behaviour identical; note anything behaviour-changing for the user.

## Client loops
- Never `while true do` without `Wait`. Never a permanent `Wait(0)`:
  ```lua
  CreateThread(function()
      while true do
          local sleep = 1000
          local dist = #(GetEntityCoords(PlayerPedId()) - Config.Shop.coords)
          if dist < Config.Shop.drawDistance then
              sleep = 0                  -- per-frame work ONLY while close (markers, prompts, DrawText)
              -- ...
          end
          Wait(sleep)
      end
  end)
  ```
- One loop per feature area, not one per shop/NPC: iterate a list inside a single thread.
- Cache in the loop iteration: `PlayerPedId()`, coords. Cache forever: model/anim hashes (backtick hashes or
  `joaat` outside the loop), config lookups.
- Prompts (`UiPrompt*`/`Prompt*` natives) are created once and enabled/disabled, not recreated every frame.
- Request models/anim dicts with a timeout, then `SetModelAsNoLongerNeeded` / `RemoveAnimDict`.
- Clean up on `onResourceStop`: entities, blips, prompts, peds, objects, NUI focus.
- Don't create threads inside loops or event handlers that fire often.

## Network
- No `TriggerServerEvent` in fast loops; send on change or on player action.
- `TriggerClientEvent(name, -1, ...)` only for genuinely global data; never private data.
- Per-entity / per-player state that others need: state bags where the repo already uses them `[cfx-docs: state-bags]`.
- Keep payloads small; send ids, not whole tables.

## Server
- No `Wait(0)` loops on the server; use timers of seconds, or event-driven code.
- DB: `?` placeholders, indexes on lookup columns, `MySQL.prepare` for hot queries, batch writes,
  never a query per player per tick. Cache read-mostly data in memory and invalidate on change.
- Clean per-player tables on `playerDropped` (NXSecurity does this for its own state).
- Avoid O(players²) work; use routing buckets / distance culling where the repo supports it.

## NUI
- Hide = stop rendering (no hidden animations running); throttle `SendNUIMessage` (≤ 10/s);
  remove listeners on close; `SetNuiFocus(false, false)` on resource stop.

## Scanner codes (security_scan.py)
`PERF001` per-frame loop · `PERF002` loop without Wait · `PERF003` hash in loop · `PERF004` thread in loop ·
`PERF005` server event in fast loop.
