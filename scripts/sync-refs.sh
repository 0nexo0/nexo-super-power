#!/usr/bin/env bash
# Shallow-clone / update the approved GitHub reference sources into a local cache so Claude can grep exact values.
# Usage: sync-refs.sh [--with-decomp] [--all-vorp]
#   REDM_REFS_DIR  cache dir (default: ~/.cache/redm-vorp-refs)
# --with-decomp  also pulls decompiled game scripts (large: several hundred MB).
# --all-vorp     also clones every public repo of the VORPCORE GitHub org (github.com/orgs/VORPCORE/repositories).
set -uo pipefail

DIR="${REDM_REFS_DIR:-$HOME/.cache/redm-vorp-refs}"
mkdir -p "$DIR" "$DIR/vorpcore"
command -v git >/dev/null || { echo "git is required" >&2; exit 1; }

REPOS=(
  # name                         url
  "RDR3natives                   https://github.com/VORPCORE/RDR3natives"
  "rdr3-nativedb-data            https://github.com/alloc8or/rdr3-nativedb-data"
  "rdr3_discoveries              https://github.com/femga/rdr3_discoveries"
  "RDR3-Native-Flags-And-Enums   https://github.com/Halen84/RDR3-Native-Flags-And-Enums"
  "vorp_core                     https://github.com/VORPCORE/vorp_core"
  "vorp_inventory                https://github.com/VORPCORE/vorp_inventory-v2"
  "vorp_character                https://github.com/VORPCORE/vorp_character"
  "vorp_menu                     https://github.com/VORPCORE/vorp_menu"
  "vorp_lib                      https://github.com/VORPCORE/vorp_lib"
  "rsg-core                      https://github.com/Rexshack-RedM/rsg-core"
  "rsg-inventory                 https://github.com/Rexshack-RedM/rsg-inventory"
  "RedM-Compendium               https://github.com/oakfen/RedM-Compendium"
)
WITH_DECOMP=0; ALL_VORP=0
for a in "$@"; do
  case "$a" in
    --with-decomp) WITH_DECOMP=1 ;;
    --all-vorp) ALL_VORP=1 ;;
    *) echo "unknown option: $a (use --with-decomp / --all-vorp)" >&2; exit 2 ;;
  esac
done
if [ $WITH_DECOMP -eq 1 ]; then
  REPOS+=("rdr2-scripts-decompiled       https://github.com/outsider31000/rdr2-scripts-decompiled")
  REPOS+=("RDR3-Decompiled-Scripts       https://github.com/Halen84/RDR3-Decompiled-Scripts")
fi
if [ $ALL_VORP -eq 1 ]; then
  PY="$(command -v python3 || command -v python || true)"
  if [ -z "$PY" ] || ! command -v curl >/dev/null; then
    echo "--all-vorp needs python3 and curl — skipped" >&2
  else
    page=1
    while :; do
      json="$(curl -fsSL "https://api.github.com/orgs/VORPCORE/repos?per_page=100&page=$page&type=public" 2>/dev/null)" || { echo "GitHub API unreachable or rate-limited — --all-vorp partial" >&2; break; }
      mapfile -t names < <(printf '%s' "$json" | "$PY" -I -c 'import json,sys
for r in json.load(sys.stdin):
    if not r.get("archived") and not r.get("fork"): print(r["name"], r["clone_url"])')
      [ ${#names[@]} -eq 0 ] && break
      known=" $(printf '%s\n' "${REPOS[@]}" | awk '{print tolower($2)}' | sed -E 's/\.git$//' | tr '\n' ' ') "
      for n in "${names[@]}"; do
        nm="${n%% *}"; url="${n#* }"; key="$(printf '%s' "${url%.git}" | tr '[:upper:]' '[:lower:]')"
        case "$known" in *" $key "*) continue ;; esac
        REPOS+=("vorpcore/$nm $url")
      done
      page=$((page+1)); [ $page -gt 5 ] && break
    done
  fi
fi

ok=0; fail=0
for line in "${REPOS[@]}"; do
  read -r name url <<<"$line"
  dest="$DIR/$name"
  if [ -d "$dest/.git" ]; then
    if git -C "$dest" fetch --depth 1 -q origin && git -C "$dest" reset --hard -q FETCH_HEAD; then
      echo "updated  $name ($(git -C "$dest" log -1 --format=%cs))"; ok=$((ok+1))
    else echo "FAILED   $name (update)" >&2; fail=$((fail+1)); fi
  else
    if git clone --depth 1 -q "$url" "$dest"; then
      echo "cloned   $name ($(git -C "$dest" log -1 --format=%cs))"; ok=$((ok+1))
    else echo "FAILED   $name ($url)" >&2; fail=$((fail+1)); fi
  fi
done

{
  echo "# redm-vorp reference cache"
  echo "synced: $(date -u +'%Y-%m-%d %H:%M UTC')"
  for d in "$DIR"/*/ "$DIR"/vorpcore/*/; do
    [ -d "$d/.git" ] || continue
    d="${d%/}"
    echo "- ${d#$DIR/}: $(git -C "$d" log -1 --format='%h %cs') $(git -C "$d" remote get-url origin)"
  done
} > "$DIR/SYNCED.md"

echo
echo "Cache: $DIR  ($ok ok, $fail failed) — details in $DIR/SYNCED.md"
echo "Note: the VORP/RSG repos here are the LATEST release. The versions installed on your server (resources/) still win."
[ $fail -eq 0 ]
