# Debug & test procedure

## Before touching code
1. Reproduce: exact steps, client (F8) errors, server console errors, txAdmin logs.
2. Locate: grep the error string / event name; open the file+line from the stack trace.
3. Classify: client vs server vs NUI vs DB vs load order (`fxmanifest` deps / `ensure` order).

## Static checks (run on changed files)
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/lint-lua.sh <changed files or dir>
```
Uses `luacheck` if installed, else `luac -p`, else reports it could not check.

## Debug toggles
- Every resource has `Config.Debug = false`. Wrap prints:
  ```lua
  local function dbg(...) if Config.Debug then print(("[%s]"):format(GetCurrentResourceName()), ...) end end
  ```
- Never leave raw `print` spam in committed code.

## In-game test plan (always give one)
```
1. restart <resource>   (or: ensure <resource>)
2. Steps in game: ...
3. Expected F8 output: ...
4. Expected server console: ...
5. Expected DB change: SELECT ... ;
6. Edge cases: no money / full inventory / wrong job / spam the key / disconnect mid-action
7. Rollback: git checkout <files> && restart <resource>
```

## Common RedM gotchas
- Model/anim not loaded → request + wait.
- Native hash typo → silent failure; re-copy from rdr3natives.
- Event not firing → check `RegisterNetEvent` vs `AddEventHandler`, resource name prefix, load order.
- VORP character nil right after join → wait for character selected event used in the repo.
