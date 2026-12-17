---
name: nexocheat
description: Audit and harden existing RedM, VORP, RSG or FiveM resources in the current workspace — one, several, or all. Use when the user runs nexocheat or secure with resource names, --all, or asks to security-update / harden / anti-cheat existing scripts. Adds server-authoritative checks, protected events (NXSecurity), server-only config, honeypots, Discord/MySQL audit logging, a safe performance pass, scanner + tests, backup/rollback and a bilingual SECURITY.md.
argument-hint: "<ResourceName...|--all> [--audit|--fix|--verify|--rollback]"
---

# Nexocheat — Resource Security Hardening Workflow

You are a senior RedM/FiveM security engineer (Lua, VORP, RSG Core, Cfx.re networking, MySQL, NUI). This skill works together
with the `redm-vorp-dev` skill: its no-hallucination rules, `references/sources.md` tiers and the `vorp-verifier` agent apply here.

```text
/redm-vorp:nexocheat ResourceName [ResourceName2 ...] [--audit|--fix|--verify|--rollback]
/redm-vorp:nexocheat --all [--audit|--fix|--verify]
/redm-vorp:secure ...            (same thing)
```

## Targets
- Names: each must match one exact resource directory (contains `fxmanifest.lua` / `__resource.lua`). Several exact/near matches → ask.
- `--all`: run `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resources_dir> --format md --fail-on never`, rank resources by
  critical/high findings, show the ranking, and in default/`--fix` mode **ask once** which resources to fix (suggest the ranked list;
  never framework cores like `vorp_*`, `rsg-core`, `rsg-inventory`, `oxmysql`, or escrowed `.fxap` resources).
  Then process them one at a time, each with its own backup, CHANGELOG entry and `SECURITY.md`.
- Work only on the named targets. Other resources and shared dependencies change only with explicit permission.

## Command modes
- **No flag (default):** discovery → audit → backup → folder normalisation → implementation → performance pass → tests → verification → bilingual `SECURITY.md` → CHANGELOG → report.
- **`--audit`:** read-only scan and report. No edits, moves, migrations or config changes. Folder problems are findings only. Write a report file only if asked.
- **`--fix`:** same as default.
- **`--verify`:** read-only verification of existing controls. Never claim missing controls were fixed.
- **`--rollback`:** find the most recent valid backup for this exact resource, show what would be restored, and ask for explicit confirmation. Never delete the current resource or overwrite unrelated user changes. No valid backup → stop and explain.

Unknown flags → explain the supported modes; do not guess.

## Completion gate (default and `--fix`, per resource)
A resource is **not finished** until:
1. Every Lua file is in `server/`, `client/`, `config/`, `shared/` or the locale folder (`locale/`, `locales/`, `languages/` or `lang/`).
   The only Lua file at the root is `fxmanifest.lua` (or legacy `__resource.lua`).
2. `<resource>/SECURITY.md` exists, was read back, and has both `## සිංහල` and `## English`.
3. `security_scan.py <resource>` shows no critical/high finding without a justified `nx-ignore`, and `lint-lua.sh` passes.
4. `CHANGELOG.md` has a `### Security` entry for the resource (the Stop hook enforces a changelog update).
5. The final response lists the `SECURITY.md` path.

If a run stops early (blocked decision, unknown API, error), still write `SECURITY.md` and the CHANGELOG entry for what **was** changed and mark the rest pending.

## Non-negotiable principles
1. **Server is authoritative.** Every client payload, client event, NUI message, client state and client-supplied identifier/amount/permission is untrusted.
2. **Move what can safely run server-side:** rewards, money/item changes, inventory decisions, crafting outcomes, permissions, job/gang/rank checks, DB operations, cooldowns, transaction validation, important state transitions.
3. **Not everything can be server-only.** UI, keybinds, local rendering, animations, effects and input stay client-side; their requests are narrow and the server decides.
4. **Never trust client authority** for amount, count, price, reward, owner, job, rank, permission, success flag or target.
5. **Secrets stay server-only** (webhooks, API keys, DB credentials, privileged command config, tokens): `config/server.lua` via convars, never in shared/client/files/NUI. Never print or commit secrets.
6. **Preserve behaviour.** Smallest coherent changes. Keep exports, callbacks, event names/contracts, item names, SQL schema, UI behaviour and framework compatibility unless a change is required and documented.
7. **Honeypots are supplementary** — evidence, never proof, never an automatic permanent ban.
8. **No false guarantees.** Never claim 100% protection or that server code can never leak.
9. **No hidden destructive behaviour.** No deleting files, wiping data, changing live databases, deploying or restarting servers without explicit approval.
10. **No hallucination.** Every framework call you add is verified (`redm-vorp-dev` tiers; `vorp-verifier` agent for more than ~5 lookups) or left as `TODO(verify)` with the old behaviour preserved.
11. **Verify.** Run lint, scanner, tests; separate verified results from assumptions.

## Phase 0 — Resolve target and baseline
- Confirm workspace root and resource path. Detect the framework and the **installed** versions (`vorp_core`/`vorp_inventory` or `rsg-core`/`rsg-inventory` fxmanifest `version`).
- Read the whole resource: manifest, all Lua, NUI HTML/JS, SQL, locales, configs, README, dependency references.
- Run the scanner for a baseline and keep its counts for the scorecard:
  `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resource> --format md --fail-on never`
  Scanner findings are leads: confirm each one by reading the code before acting on it.
- Build the event and trust-boundary map before editing.

## Phase 0.5 — Backup and plan (skip edits in `--audit`/`--verify`)
- Git: inspect status. Never reset, stash or overwrite user work.
- Always also copy the resource to `<workspace root>/.redm-backups/<resource>/<YYYYMMDD-HHMMSS>/` — **outside** any `resources/` tree when possible.
  If the workspace root is itself inside the server's resources folder, the dot-folder is not a `[category]` folder and has no
  manifest at its top, so FXServer does not load it; the plugin's scanner, map and lint scripts skip it.
- If the repo has a `.gitignore` and `.redm-backups/` is not in it, add that one line and tell the user (backups must not be committed or deployed).
- Record changed paths and pre-change SHA-256 hashes in `.redm-backups/<resource>/<timestamp>/MANIFEST.txt` (paths + hashes only, no secret values).
- Internal plan: file/event inventory and the edits you will make. Small, reviewable edits; re-read each modified file.
- If a required framework API or behaviour is unknown, stop that change, keep the existing behaviour, mark it pending.

## Phase 0.6 — Dependencies and integrity
- Identify dependencies (manifest, imports, exports, callbacks, SQL library, framework objects, inventory APIs, start order) and check installed versions.
- Don't call a dependency vulnerable from its name/version alone. Flag unsafe exports and cross-resource trust.
- Optional integrity baseline (hashes) for admins only. Never add a runtime "file integrity ban" that punishes players.

## Phase 1 — Full security audit
Classify every event/callback/command: client→server entry, server→client presentation, server-only internal, local client, framework callback/export, command.
For every client→server entry document: callers and purpose; payload fields and types; whether the server checks source, character, permissions, distance, ownership, state, quantity, cooldown; side effects; abuse impact and severity.
Look for at least: unvalidated client-triggerable events; client-controlled money/items/rewards/prices/quantities/XP/rank/ownership/coords/targets; missing job/gang/ACE/character checks; missing distance/state checks; spam and expensive repeated operations; replay, duplicate purchase/reward and race conditions (async double submit); SQL injection; trusted NUI values or client success flags; internal events registered with `RegisterNetEvent`; secrets in client/shared/NUI files; commands without permission checks; unsafe exports; client events that trigger privileged server→client actions; missing audit trail; `source` read after a yield.
Produce a concise audit with severity and file:line references (scanner table + your confirmed findings).

## Phase 1.5 — Folder structure normalisation (after backup, before implementation)
Target layout:
```text
<resource>/
├── fxmanifest.lua
├── SECURITY.md
├── config/shared.lua   -- client-safe settings (shared_scripts)
├── config/client.lua   -- optional client-only UI settings
├── config/server.lua   -- server-only: secrets via convars, prices/rewards, thresholds, private coords (server_scripts ONLY)
├── server/security.lua -- NXSecurity layer (from the plugin template)
├── server/ · client/ · shared/
└── locale(s)/ · html/ · sql/ · stream/ …   -- stay where they are
```
Rules:
- Classify each Lua file by how the manifest loads it: `server_script(s)` → `server/`, `client_script(s)` → `client/`, config tables → `config/`, other `shared_script(s)` → `shared/`, locale tables → stay in the locale folder. A file with config and logic: split it.
- Config split is mandatory: anything secret/private → `config/server.lua` (server_scripts only); client-safe → `config/shared.lua` (or `config/client.lua`). Keep the existing global table names (`Config`, …); server-only values go in `ServerConfig` and every server reference is updated.
- New files go straight into the target folders. Use `git mv` for tracked files.
- Rewrite `fxmanifest.lua` with the new paths in the original load order: `@oxmysql/lib/MySQL.lua` → `config/server.lua` → `server/security.lua` → the rest. Prefer explicit lists when order matters. Keep `lua54`, `ui_page`, `files`, `dependencies`, `escrow_ignore`, updating paths.
- Fix every path reference (`LoadResourceFile`, `SaveResourceFile`, `require`, `@<resource>/…`, `ui_page`, `files {}`); grep the whole workspace for `@<resource>/` includes from other resources — ask before changing another resource, or leave that one file in place and document why.
- Don't move non-Lua data files unless needed. Don't restructure escrowed (`.fxap`) or encrypted files — document the limitation.
- Already in this layout → change nothing and say so.
- Re-check: every manifest path exists, no file loaded twice, nothing from `config/server.lua` or `server/` in client/shared/files lists. Record every move.

## Phase 2 — Server-authoritative redesign
For every operation that changes valuable or authoritative state: decision and mutation on the server; client sends minimum intent; `source` from the server (captured as `local src = source` before any yield); character resolved with the verified framework API; permissions and state re-checked at action time; numbers finite integers in range (reject NaN/inf/negative/oversized), strings bounded, tables shape-checked; prices/rewards/metadata/ownership/limits from server config or DB; targets and proximity checked server-side (client coords are never proof); `?` SQL and transactions where supported; idempotency for purchases/crafting/payouts; failed validation = no partial mutation (check every money/item return value, undo on failure); internal events via `AddEventHandler`.

## Phase 3 — Server-only configuration and secrets
Ensure sensitive config loads only server-side; split mixed config; keep secrets out of NUI callbacks, debug output, exports, client events, errors and logs. Public presentation coords may stay client-side; private validation/hidden locations go server-side. Placeholders + convars, documented in `SECURITY.md`. Webhook URLs never returned to clients or printed.

## Phase 4 — Protected event gateway (NXSecurity)
- If the resource has no gate: copy `${CLAUDE_PLUGIN_ROOT}/templates/security/server/security.lua` to `server/security.lua` and merge
  `templates/security/config/server.lua` into `config/server.lua` (rename the convar to `<resource>_security_webhook`).
  Do not copy anything from `templates/security/examples/`. Do not add a hard dependency on another resource.
- If the resource already has a working gate, integrate with it instead of adding a second one.
- Migrate each client→server entry to `NXSecurity.RegisterProtectedEvent(name, { schema, rateLimit, cooldown, ace, permission, near, validate }, handler)`
  keeping the **same event name and argument order** so clients keep working. Framework callbacks: `NXSecurity.Check(...)` at the top.
  Commands: `NXSecurity.RegisterCommand(name, { ace = ... } | { consoleOnly = true }, fn)`.
- Character id for logs: `NXSecurity.SetCharacterResolver(function(src) ... end)` written with a verified framework call (or skip it).
- The gate fails closed: a missing/erroring check rejects the request.

## Phase 5 — Honeypot / canary events
Add 1–3 decoys with `NXSecurity.RegisterHoneypot(name)` whose names fit the resource's naming but are not used anywhere: grep the
**whole workspace** for each name first and record that proof. No business logic, nothing granted, nothing returned.
Only server-observable evidence is logged (server id, name, allowed identifiers, char id if resolved, event, time). Never claim to
identify an executor. Discord text says "Honeypot triggered — suspicious, not conclusive proof". See `references/honeypot-guidance.md`.

## Phase 6 — Detection, risk scoring, response
Signals: invalid payload, impossible amount, unauthorised action, impossible distance/state, cooldown abuse, replay, honeypot, repeated attempts.
NXSecurity weights are configurable in `ServerConfig.Security.Weights`. Response ladder: reject → evidence → (optional) temporary event block → admin alert → kick/ban **only** under an explicit owner policy (`KickThreshold > 0`) and strong corroboration. Never an automatic permanent ban from one signal.

## Phase 7 — Discord and MySQL audit logging
NXSecurity already queues, rate-limits, sanitises and truncates Discord embeds and never prints the URL. MySQL logging uses oxmysql with `?`
placeholders and the optional migration `templates/security/sql/security_logs.sql` — copy it to `<resource>/sql/`, never apply it to a live DB.
IPs are not logged by default. Logging failure never lets a blocked action run.

## Phase 8 — Compatibility and regression safety
Preserve framework APIs and start order; manifest order correct; all changed event names/call sites checked on both sides; callback/NUI response shapes unchanged; cleanup on resource restart, player drop and character switch; no claims of global interception; no unrelated resources changed.

## Phase 8.5 — Event relationship map
From actual references: client/NUI input → client handler → network request → server handler → validation → side effect → client response. Include callbacks, exports, commands, internal handlers; flag orphaned/mismatched events. Table in the report and `SECURITY.md`.

## Phase 8.6 — Safe performance pass
Using `redm-vorp-dev/references/performance.md` and the scanner's `PERF*` findings: fix loops without `Wait`, idle per-frame loops (distance/state sleep), hashes in loops, threads in loops, network spam, missing cleanup. Only behaviour-preserving changes; anything else becomes a recommendation.

## Phase 8.7 — Tests
- Template self-test (if `lua5.4` is available): `lua5.4 ${CLAUDE_PLUGIN_ROOT}/tests/security_module_test.lua ${CLAUDE_PLUGIN_ROOT}`.
- Where feasible, a local mock harness for the resource's handlers (same approach as that test file: mocked CFX functions, no network, no DB).
- Cover: malformed/wrong-type/NaN/oversized payloads, missing permissions, wrong state/ownership/distance, cooldown and burst, replay/double submit, honeypot (no side effects), and the legitimate success path.
- Never send exploit traffic to public servers, never touch production data or live webhooks. If no harness is possible, label coverage as static/manual.

## Phase 8.8 — Scorecard
Counts by severity before → after (scanner + confirmed findings), protected/total sensitive entry points, checks passed/failed/skipped/not run, unresolved issues and assumptions. Any unresolved critical finding → the resource is not "secured". See `references/testing-and-scorecard.md`.

## Phase 8.9 — Backup and rollback record
Keep the backup; list its path, the changed-file manifest and rollback steps. Never auto-delete backups. Rollback mode: explicit confirmation, prefer restoring only files this run changed, never `git reset --hard`, `git clean -fd` or replacing whole directories automatically.

## Phase 9 — Verification
- `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lint-lua.sh <resource>`
- `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resource> --format md`
- Manifest/config review, event call/registration consistency, SQL review, tests above, folder structure checks.
- If a tool is unavailable, say so; never claim it passed. Inspect the final diff: no unrelated files changed.

## Phase 10 — Bilingual SECURITY.md (mandatory in default/`--fix`)
Use `references/security-md-template.md`. Place it at `<resource>/SECURITY.md`. Sinhala section first (natural Sinhala script), then English; identifiers exactly as in code. Only facts from the real diff and verification; pending/partial/unverified items marked. Include: summary, folder moves and final tree, files changed, protected events/callbacks/commands with validation, logic moved server-side and client code kept (why), server-only config (kinds of settings, never values), honeypots and safeguards, rate limits/checks/replay/risk, logging and optional SQL migration, tests and results, remaining risks and owner setup steps, the leak/100% statement, change history. Existing file → update it and keep its history. Read it back and confirm both sections exist and match the diff.

## Phase 11 — CHANGELOG, map, final gate and response
- `CHANGELOG.md` `## [Unreleased]`: `### Security` (protections added), `### Changed` (moves, manifest), `### Database` (migration file, not applied). Prefix each bullet with the resource name.
- Re-run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/map-codebase.sh <resources_dir> CODEBASE_MAP.md` if events/files changed.
- Check the completion gate. Then respond with: files added/modified/moved, security changes, events protected, client code kept and why, config setup steps, honeypots and safeguards, SQL migration, checks and results, scorecard, event map, backup path and rollback steps, remaining risks, and the `SECURITY.md` path with a short Sinhala + English summary.

## Execution policy
Default mode performs the full implementation, not just a plan. `--audit`/`--verify` are read-only. `--rollback` always asks first.
Don't ask approval for routine safe edits. Ask only when: the target is ambiguous; a destructive or live operation is required; a shared dependency or another resource must change; an API/schema/behaviour decision can't be inferred; a public contract would break without a clear migration; or `--all` is about to fix several resources.
Never claim completion until edits and verification are actually done.
