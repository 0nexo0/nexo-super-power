# Approved sources (the ONLY external sources allowed)

Sources are **tiered**. Always try the highest tier first. When two sources disagree, the higher tier wins
and you must mention the disagreement in your reply.

Local mirrors: run `/redm-vorp:sync-refs` once (and again weekly). It shallow-clones the GitHub sources below into
`${REDM_REFS_DIR:-~/.cache/redm-vorp-refs}` so you can **grep exact values offline** instead of fetching pages or recalling.
A local grep hit is more reliable than a WebFetch summary — prefer it.

---

## Tier 0 — Ground truth on THIS server
| Tag | Source | Use it for |
|---|---|---|
| `[repo]` | The server repo (`resources/**`) | Anything already used and working here. Cite `[repo: path:line]`. |
| `[repo-rsg]` | The **installed** `rsg-core`, `rsg-inventory`, other `rsg-*` folders | Same as above, for RSG servers. |
| `[repo-vorp]` | The **installed** `vorp_core`, `vorp_inventory`, `vorp_character`, `vorp_menu`, `vorp_lib` folders in the repo | Real export names, argument order, event names **for the installed version**. Grep `exports(`, `RegisterServerEvent`, `Core.` here before trusting any doc. |

## Tier 1 — Official framework / platform docs
| Tag | Source | Use it for | How to query |
|---|---|---|---|
| `[vorp-docs]` | Index for LLMs: https://docs.vorp-core.com/llms.txt | List of every VORP doc page | WebFetch once, then fetch the page you need |
| `[vorp-docs]` | Core: https://docs.vorp-core.com/api-reference/core.md | `GetCore`, Users, Characters (currency/job/xp), Notifications, Callbacks, Instancing, Statebags, Webhooks | WebFetch the **`.md`** URL (cleaner than the HTML page) |
| `[vorp-docs]` | Inventory: https://docs.vorp-core.com/api-reference/inventory.md | `exports.vorp_inventory:*` items/weapons/usable items, inventory events & statebags | same |
| `[vorp-docs]` | Character: https://docs.vorp-core.com/api-reference/characters.md | vorp_character events/exports/statebags | same |
| `[vorp-docs]` | Menu / Inputs / Progressbar: https://docs.vorp-core.com/api-reference/menu.md · https://docs.vorp-core.com/api-reference/inputs.md · https://docs.vorp-core.com/api-reference/progressbar.md | UI helpers | same |
| `[vorp-docs]` | Metabolism / Animations / Lib: https://docs.vorp-core.com/api-reference/metabolism.md · https://docs.vorp-core.com/api-reference/animations.md · https://docs.vorp-core.com/api-reference/lib.md | vorp_metabolism, premade anims, vorp_lib modules | same |
| `[vorp-docs]` | Best practices: https://docs.vorp-core.com/bestpractices.md · FAQ: https://docs.vorp-core.com/faq.md | Official style / common problems | same |
| `[vorp-src]` | GitHub org: https://github.com/VORPCORE — `vorp_core`, `vorp_inventory-v2` (installs as `vorp_inventory`), `vorp_character`, `vorp_menu`, `vorp_lib`, `vorp_progressbar`, `VORP_txAdmin` | Source code = the real API when docs are vague. Check release tags vs the installed version. | Local mirror (`sync-refs`) → grep; or browse the repo |
| `[rsg-docs]` | https://www.rsgcore.com/docs/ — per resource: `https://www.rsgcore.com/docs/<rsg-resource>/`; full text in each repo's `DOCS.md` (e.g. https://raw.githubusercontent.com/Rexshack-RedM/rsg-core/main/DOCS.md) | RSG Core: core object, player, money, items, callbacks, notify, events, jobs/gangs, permissions, state bags, DB schema | Read `references/rsg-patterns.md`; grep local `DOCS.md` (sync-refs) or fetch raw DOCS.md |
| `[rsg-src]` | https://github.com/Rexshack-RedM (`rsg-core`, `rsg-inventory`, `txAdminRecipe`) | RSG source when docs are vague | Local mirror → grep |
| `[cfx-docs]` | Resource manifest: https://docs.fivem.net/docs/scripting-reference/resource-manifest/ | `fxmanifest.lua` keys (`fx_version`, `game`, `lua54`, `dependencies`, `shared_scripts`, …) | WebFetch |
| `[cfx-docs]` | Events: https://docs.fivem.net/docs/scripting-manual/working-with-events/ (+ `listening-for-events/`, `triggering-events/`, `canceling-events/`) | `RegisterNetEvent`, `TriggerServerEvent`, `TriggerClientEvent`, `source` | WebFetch |
| `[cfx-docs]` | State bags: https://docs.fivem.net/docs/scripting-manual/networking/state-bags/ · Net IDs: https://docs.fivem.net/docs/scripting-manual/networking/ids/ | `Entity(x).state`, `Player(src).state`, `NetworkGetNetworkIdFromEntity` | WebFetch |
| `[cfx-docs]` | Lua runtime: https://docs.fivem.net/docs/scripting-manual/runtimes/lua/ · Debugging/profiler: https://docs.fivem.net/docs/scripting-manual/debugging/ · NUI: https://docs.fivem.net/docs/scripting-manual/nui-development/ | Citizen Lua specifics (`Wait`, `CreateThread`, backtick hashes, exports), profiler, NUI | WebFetch |
| `[oxmysql]` | https://coxdocs.dev/oxmysql (placeholders: https://coxdocs.dev/oxmysql/placeholders) · repo: https://github.com/CommunityOx/oxmysql | `MySQL.query/single/scalar/insert/update/prepare/transaction` (+ `.await`) | WebFetch |
| `[tebex]` | Creators: https://docs.tebex.io/creators/llms.txt · Developers: https://docs.tebex.io/developers/llms.txt (full page list in `references/tebex.md`) | Store packages, delivery commands & variables, `sv_tebexSecret`, Game Server API, webhooks, Headless/Checkout API | Read `references/tebex.md`, then WebFetch the `.md` page; or the Tebex docs MCP |
| `[cfx-escrow]` | https://docs.fivem.net/docs/server-manual/asset-escrow/ | Paid resources: what can be escrowed, `escrow_ignore`, entitlement errors | WebFetch |
| `[lua]` | Lua 5.4 manual: https://www.lua.org/manual/5.4/ | Language/stdlib semantics (`string.format`, integer division, `table.*`) | WebFetch the section |
| `[vorp-site]` | VORP modules list: https://vorp-core.com/modules/ (Required / Optional modules) · org repos: https://github.com/orgs/VORPCORE/repositories (also https://github.com/vorpcore) | Which VORP modules exist / are required, and where each repo lives | WebFetch; for code use the local mirror (`sync-refs --all-vorp`) and grep |
| `[redm-official]` | https://redm.net/ — official RedM (Cfx.re) hub: download, server list, links to docs.fivem.net, forum, marketplace | Platform-level facts only; technical details come from `[cfx-docs]` | WebFetch |
| `[context7]` | Context7 MCP | Latest docs for libraries indexed there (oxmysql, etc.) | `resolve-library-id` → `query-docs` (older Context7 versions: `get-library-docs`). If VORP isn't indexed, fall back to `[vorp-docs]` — don't accept a "close" library match. |

## Tier 2 — Natives (names, hashes, params)
| Tag | Source | Use it for | How to query |
|---|---|---|---|
| `[rdr3natives]` | https://rdr3natives.com/ — data: https://github.com/VORPCORE/RDR3natives (`rdr3natives.json`, `natives_cfx.json`) | Native name ↔ hash, params, return type, community notes. VORP's own native DB. | **Local:** `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lookup-native.sh <NAME or 0xHASH>`; web: search the site |
| `[nativedb]` | https://alloc8or.re/rdr3/nativedb/ — data: https://github.com/alloc8or/rdr3-nativedb-data (`natives.json`) | Second opinion on hash/params; game build each native appeared in | Same lookup script (it searches both JSONs) |

Rule: a native is **verified** only when the hash + param count match in at least one of these. If the two
DBs disagree on params, say so and use the version the repo already uses.

## Tier 3 — Game data / discoveries
| Tag | Source | Use it for | How to query |
|---|---|---|---|
| `[femga]` | https://github.com/femga/rdr3_discoveries | Hashes & lists: weapons, peds, horses, clothes, animations, AI, ptfx, audio, interiors, imaps, prompts/controls, composites | Local mirror → `grep -rn` ; raw files via raw.githubusercontent.com |
| `[Halen84]` | https://github.com/Halen84/RDR3-Native-Flags-And-Enums | Flag/enum values for native params (ped config flags, task flags, …) | Local mirror → grep the enum name |
| `[decomp]` | https://github.com/outsider31000/rdr2-scripts-decompiled (build 1491.50) · https://github.com/Halen84/RDR3-Decompiled-Scripts | How Rockstar's own scripts call a native (arg order, flags, sequence) | Local mirror (opt-in, large) → grep native name |
| `[spooni-props]` | https://spooni.pages.dev/props | Prop/object model names | Search keyword, copy exact model name |
| `[spooni-map]` | https://spooni.pages.dev/map | World coords (vector3/vector4) | Pick point, copy coords exactly |
| `[rdr2mods-scen]` | https://www.rdr2mods.com/wiki/pages/list-of-rdr2-scenarios/ | Scenario strings for `TaskStartScenarioInPlace` etc. | Exact string from the list |
| `[rdr2mods-anim]` | https://www.rdr2mods.com/wiki/pages/list-of-animations-dictionaries-and-animations-r21/ | Anim dict + clip pairs | Dict AND clip must both come from the list (or `[femga]` animations folder) |

| `[compendium]` | https://github.com/oakfen/RedM-Compendium (local mirror via sync-refs) | Community research: YMT/YTD files, custom horse models/coat textures, native use-cases, YMAP research | Local mirror → grep. Cross-check any native hash against Tier 2 before use |
| `[fivemad]` | https://redm.fivemad.com/ — free RedM toolkit (2D/3D map, joaat hash calculator, game text search, server.cfg generator, FiveM→RedM porting guide) | Quick hash/coord tooling and porting notes | Use the tool, then confirm hashes with `lookup-native.sh` / femga. Its store links are commercial — not a code source |
| `[redm-store-docs]` | https://docs.redm.store/ — RedM Store's documentation for its own scripts, frameworks and APIs | ONLY for resources from that store that are installed on this server | WebFetch the page for that product; never apply it to other frameworks |

## Tier 4 — Community discovery (ideas and existing releases, never proof)
| Tag | Source | Use it for |
|---|---|---|
| `[cfx-forum-releases]` | https://forum.cfx.re/c/redm-releases | Finding existing free/paid RedM releases before building something new |
| `[cfx-forum-dev]` | https://forum.cfx.re/c/redm-development | Known issues, workarounds, how others solved a RedM problem |
| `[gh-topic]` | https://github.com/topics/redm-resource · https://github.com/topics/redm-script · https://github.com/topics/redm-knowledge-base | Open-source RedM resources and knowledge bases to study |

Tier 4 rules:
- A Tier 4 page can tell you **that** something exists or **how someone approached it**. It can never verify an identifier: every native, hash, export, event or API you take from it must still be confirmed in Tier 0–3 and tagged with that source.
- Before copying code from a release or repo: check its license, then run `/redm-vorp:nexocheat <resource> --audit` on it. Third-party code is untrusted until audited.
- Forum posts go stale: prefer the newest reply and check it against the installed framework version.

---

## Rules
- **Tier order:** repo → installed framework source (VORP or RSG) → official docs → native DBs → discoveries → community (Tier 4, discovery only). Never skip down a tier when a higher one answers it.
- **Version check first:** read `version` in the installed `vorp_core` / `vorp_inventory` `fxmanifest.lua`. Docs describe the latest release; if the repo is older and the doc call isn't in the installed source, it's `unverified` for this server.
- **Cite precisely:** `[vorp-docs: inventory.md#Exports]`, `[rdr3natives: 0xHASH]`, `[femga: path/file]`, `[repo: path:line]`. A citation without a path/anchor is not a citation.
- **Natives:** RedM uses `Citizen.InvokeNative(0xHASH, ...)` for many natives without a named wrapper. Copy the hash **from the lookup script output or the repo**, never type it from memory. Put the native name in a comment next to it.
- **Model hashes:** backtick `` `model_name` `` or `joaat("model_name")` with the exact name from the source.
- **WebFetch summaries can be wrong.** For anything numeric (hashes, enum values, coords) prefer a local grep or a raw.githubusercontent.com file over a summarised HTML page.
- If a source cannot be reached, say so and mark `-- TODO(verify)`. Do not substitute memory.
- Never pull code from random pastebins or AI-generated "docs" sites. Forum/GitHub-topic code is Tier 4: audit it first, verify its identifiers in Tier 0–3. Other sources only if the user explicitly approves — then add them here.
