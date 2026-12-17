---
description: Download/update local copies of the approved reference repos (native DBs, femga, Halen84 enums, VORP + RSG source, RedM-Compendium; optionally every VORPCORE repo) for exact offline lookups
argument-hint: "[--with-decomp] [--all-vorp]"
---
Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/sync-refs.sh $ARGUMENTS`.

Then report:
1. Which repos synced and their last-commit dates (from `SYNCED.md` in the cache dir).
2. Any failures (network, auth) — do not retry more than once.
3. Compare the cached `vorp_core` / `vorp_inventory` `fxmanifest.lua` `version` with the versions installed in this repo's `resources/`. If they differ, warn: "docs/cache describe a newer VORP than this server — installed source wins."

Quick self-test: `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lookup-native.sh PROMPT_REGISTER_BEGIN` should print a hash.
