# Natives / hashes / content lookup procedure

0. **Local first (exact, offline):**
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/lookup-native.sh SET_PED_CONFIG_FLAG   # by (partial) name
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/lookup-native.sh 0xDEADBEEF00000000     # by hash (placeholder — paste the hash from the repo)
   ```
   Searches both `[rdr3natives]` (VORPCORE/RDR3natives) and `[nativedb]` (alloc8or). Exit code 3 = not found → unverified.
   Enums / discoveries: `grep -rn "<ENUM_OR_NAME>" ~/.cache/redm-vorp-refs/{RDR3-Native-Flags-And-Enums,rdr3_discoveries}`.
   How Rockstar calls it (after `sync-refs --with-decomp`): `grep -rn "<NATIVE_NAME>" ~/.cache/redm-vorp-refs/rdr2-scripts-decompiled | head`.
1. **Need a native (no cache)?** Search rdr3natives.com by what it does (e.g. "PROMPT", "SET_PED_CONFIG_FLAG").
   Copy: name, hash, params, return type. Note namespace. Cross-check with https://alloc8or.re/rdr3/nativedb/ if params look odd.
2. **Native takes a flag/enum int?** Open Halen84/RDR3-Native-Flags-And-Enums, find the enum for that param.
   Use a named local constant, never a magic number:
   ```lua
   local PCF_DisableHorseGallop = 0x...  -- [Halen84] ePedConfigFlags, verify value
   ```
3. **Need a model/ped/weapon/clothing/ptfx/audio hash?** femga/rdr3_discoveries → the matching folder.
4. **Need a prop?** spooni props. **Need coords?** spooni map → `vector4(x, y, z, heading)`.
5. **Need a scenario?** rdr2mods scenarios list — exact string.
6. **Need an animation?** rdr2mods anim list — exact dict + clip. Always:
   ```lua
   RequestAnimDict(dict)
   while not HasAnimDictLoaded(dict) do Wait(10) end
   ```
7. **Models:** `RequestModel(hash)` + wait for `HasModelLoaded`, then `SetModelAsNoLongerNeeded`.

## Prompt (UI) natives — common in RedM
Prompts are created via `PromptRegisterBegin` / `PromptSetControlAction` / … / `PromptRegisterEnd`.
Look up each with `lookup-native.sh PROMPT_` and copy control hashes from the repo or femga (`grep -rn INPUT_ ~/.cache/redm-vorp-refs/rdr3_discoveries`). Do not guess control hashes.
