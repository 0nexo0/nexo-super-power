#!/usr/bin/env bash
# Generates CODEBASE_MAP.md: every resource, its manifest, scripts, events, exports, commands, DB tables.
# Usage: map-codebase.sh [resources_dir] [output_file]
set -uo pipefail

ROOT="${1:-.}"
OUT="${2:-CODEBASE_MAP.md}"

if [ ! -d "$ROOT" ]; then echo "Directory not found: $ROOT" >&2; exit 1; fi

# Skip VCS, node deps and plugin backups everywhere (backups contain copies of fxmanifest.lua).
PRUNE=( \( -name node_modules -o -name .git -o -name .redm-backups -o -name .nexocheat-backups \) -prune -o )
GREP_EXCL=( --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.redm-backups --exclude-dir=.nexocheat-backups )

uniq_grep() { # pattern, dir -> unique captured names
  grep -rhoE "$1" --include='*.lua' "${GREP_EXCL[@]}" "$2" 2>/dev/null | sed -E "$3" | sort -u | tr '\n' ' '
}

{
  echo "# CODEBASE MAP"
  echo
  echo "_Generated $(date -u +'%Y-%m-%d %H:%M UTC') by map-codebase.sh — do not edit by hand; re-run after structural changes._"
  echo
  echo "Root: \`$ROOT\`"
  echo
  fw=""
  [ -n "$(find "$ROOT" "${PRUNE[@]}" -type d -name vorp_core -print 2>/dev/null | head -1)" ] && fw="VORP"
  [ -n "$(find "$ROOT" "${PRUNE[@]}" -type d -name rsg-core -print 2>/dev/null | head -1)" ] && fw="${fw:+$fw + }RSG Core"
  echo "**Framework detected:** ${fw:-none (no vorp_core / rsg-core folder found)}"
  echo

  mapfile -t MANIFESTS < <(find "$ROOT" "${PRUNE[@]}" \( -name fxmanifest.lua -o -name __resource.lua \) -print | sort)
  echo "**Resources found: ${#MANIFESTS[@]}**"
  echo
  echo "| Resource | Path | Depends on | Lua files | Security layer | SECURITY.md |"
  echo "|---|---|---|---|---|---|"
  for m in "${MANIFESTS[@]}"; do
    d="$(dirname "$m")"; name="$(basename "$d")"
    deps="$(grep -oE "dependenc(y|ies)[^}]*" "$m" 2>/dev/null | grep -oE "'[^']+'|\"[^\"]+\"" | tr -d "'\"" | tr '\n' ' ')"
    n="$(find "$d" "${PRUNE[@]}" -name '*.lua' -print | wc -l | tr -d ' ')"
    sec="no"; grep -rqE "NXSecurity\.|RegisterProtectedEvent" --include='*.lua' "${GREP_EXCL[@]}" "$d" 2>/dev/null && sec="NXSecurity"
    smd="no"; [ -f "$d/SECURITY.md" ] && smd="yes"
    echo "| \`$name\` | \`${d#$ROOT/}\` | ${deps:-—} | $n | $sec | $smd |"
  done
  echo

  for m in "${MANIFESTS[@]}"; do
    d="$(dirname "$m")"; name="$(basename "$d")"
    echo "## \`$name\`"
    echo
    ver="$(grep -E "^\s*version" "$m" | head -1 | grep -oE "'[^']+'|\"[^\"]+\"" | tr -d "'\"")"
    [ -n "$ver" ] && echo "- **Version:** $ver"
    echo "- **Files:**"
    (cd "$d" && find . "${PRUNE[@]}" -type f \( -name '*.lua' -o -name '*.js' -o -name '*.html' -o -name '*.sql' -o -name '*.json' \) -print | sort | sed 's|^\./|  - `|; s|$|`|')

    ev_reg="$(uniq_grep "Register(Net|Server)?Event\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    ev_add="$(uniq_grep "AddEventHandler\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    ev_trig_s="$(uniq_grep "TriggerServerEvent\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    ev_trig_c="$(uniq_grep "TriggerClientEvent\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    exp_def="$(uniq_grep "exports\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    exp_use="$(uniq_grep "exports\.[A-Za-z0-9_]+[:.][A-Za-z0-9_]+" "$d" "s/exports\.//")"
    cmds="$(uniq_grep "RegisterCommand\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    cbs="$(uniq_grep "Callback\.Register\(\s*['\"][^'\"]+['\"]" "$d" "s/.*\(\s*['\"]([^'\"]+)['\"].*/\1/")"
    tables="$(grep -rhoiE "(FROM|INTO|UPDATE|JOIN|TABLE( IF NOT EXISTS)?)\s+\`?[a-z_][a-z0-9_]*\`?" --include='*.lua' --include='*.sql' "${GREP_EXCL[@]}" "$d" 2>/dev/null | awk '{print $NF}' | tr -d '`' | grep -viE '^(set|select|where|exists|not|if)$' | sort -u | tr '\n' ' ')"
    natives="$(grep -rhoE "InvokeNative\(\s*0x[0-9A-Fa-f]+" --include='*.lua' "${GREP_EXCL[@]}" "$d" 2>/dev/null | grep -oE "0x[0-9A-Fa-f]+" | sort | uniq -c | sort -rn | head -10 | awk '{print $2"("$1")"}' | tr '\n' ' ')"
    has_cfg="no"
    [ -f "$d/config.lua" ] && has_cfg="config.lua (legacy layout)"
    [ -d "$d/config" ] && has_cfg="config/ ($(cd "$d/config" && ls *.lua 2>/dev/null | tr '\n' ' '))"

    echo "- **Config file:** $has_cfg"
    [ -n "$ev_reg$ev_add" ] && echo "- **Events handled:** ${ev_reg}${ev_add}"
    [ -n "$ev_trig_s" ] && echo "- **Server events triggered:** $ev_trig_s"
    [ -n "$ev_trig_c" ] && echo "- **Client events triggered:** $ev_trig_c"
    [ -n "$exp_def" ] && echo "- **Exports defined:** $exp_def"
    [ -n "$exp_use" ] && echo "- **Exports used:** $exp_use"
    [ -n "$cbs" ] && echo "- **Callbacks registered:** $cbs"
    [ -n "$cmds" ] && echo "- **Commands:** $cmds"
    [ -n "$tables" ] && echo "- **DB tables referenced:** $tables"
    [ -n "$natives" ] && echo "- **Top raw native hashes (count):** $natives"
    echo
  done
} > "$OUT"

echo "Wrote $OUT (${#MANIFESTS[@]} resources)"
