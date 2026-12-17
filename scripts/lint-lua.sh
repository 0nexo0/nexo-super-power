#!/usr/bin/env bash
# Syntax/lint check for Lua files. Usage: lint-lua.sh <file|dir> [...]
# Cfx Lua extensions are handled: backtick hashes are replaced before checking, and a syntax error on a line
# that uses compound assignment (+= -= ...) or safe navigation (?.) is reported as SKIP, not FAIL,
# because stock luac/luacheck can't parse those Cfx-only forms.
set -uo pipefail
[ $# -eq 0 ] && set -- .
mapfile -t FILES < <(for p in "$@"; do
  if [ -d "$p" ]; then
    find "$p" \( -name node_modules -o -name '.redm-backups' -o -name '.nexocheat-backups' -o -name '.git' \) -prune -o -name '*.lua' -print
  else
    echo "$p"
  fi
done)
[ ${#FILES[@]} -eq 0 ] && { echo "No .lua files."; exit 0; }

LUACHECK="$(command -v luacheck || true)"
LUAC="$(command -v luac5.4 || command -v luac || true)"
if [ -z "$LUACHECK" ] && [ -z "$LUAC" ]; then
  echo "WARNING: neither luacheck nor luac installed — could NOT verify syntax. Install: apt install lua5.4 (or luarocks install luacheck)." >&2
  exit 0
fi

rc=0
tmp="$(mktemp --suffix=.lua)"
trap 'rm -f "$tmp"' EXIT
for f in "${FILES[@]}"; do
  [ -f "$f" ] || { echo "FAIL $f: file not found"; rc=1; continue; }
  sed -E 's/`[^`]*`/0/g' "$f" > "$tmp"
  if [ -n "$LUACHECK" ]; then
    # RedM globals are unknown to luacheck: ignore global access/assign warnings (111/112/113), keep syntax + unused.
    out="$(luacheck --no-color --codes --std lua54 --ignore 111 112 113 -- "$tmp" 2>&1)"; code=$?
    out="${out//$tmp/$f}"
  else
    out="$("$LUAC" -p "$tmp" 2>&1)"; code=$?
    out="${out//$tmp/$f}"
  fi
  if [ $code -eq 0 ]; then
    echo "ok   $f"
    continue
  fi
  line="$(printf '%s\n' "$out" | grep -oE ":[0-9]+:" | head -1 | tr -d ':')"
  if [ -n "$line" ] && sed -n "${line}p" "$f" | grep -qE '([-+*/%^|&]|//|<<|>>|\.\.)=|\?\.'; then
    echo "SKIP $f:$line uses Cfx Lua syntax (compound assignment / safe navigation) that stock Lua can't check"
    continue
  fi
  if [ -n "$LUACHECK" ] && [ $code -eq 1 ]; then
    echo "WARN $f:"; printf '%s\n' "$out"   # luacheck exit 1 = warnings only
    continue
  fi
  echo "FAIL $f:"; printf '%s\n' "$out"
  rc=1
done
exit $rc
