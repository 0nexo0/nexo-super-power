#!/usr/bin/env bash
# PostToolUse hook (Write|Edit|MultiEdit): lint the edited Lua file and run the security/perf scanner on it.
# Exit 2 = show stderr to Claude (Claude Code ignores stderr on exit 0). Never blocks anything else.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
input="$(cat)"

PY="$(command -v python3 || command -v python || true)"
if [ -n "$PY" ]; then
  f="$(printf '%s' "$input" | "$PY" -I -c 'import json,sys
try:
    d=json.load(sys.stdin); print((d.get("tool_input") or {}).get("file_path") or "")
except Exception:
    print("")')"
else
  f="$(printf '%s' "$input" | grep -oE '"file_path"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 | sed -E 's/.*"([^"]+)"$/\1/')"
fi

case "$f" in
  *.lua) ;;
  *) exit 0 ;;
esac
[ -f "$f" ] || exit 0
case "$f" in
  */.redm-backups/*|*/.nexocheat-backups/*) exit 0 ;;
esac

report=""
if ! lint_out="$(bash "$HERE/lint-lua.sh" "$f" 2>&1)"; then
  report+="Lua lint failed:"$'\n'"$lint_out"$'\n'
fi

if [ -n "$PY" ]; then
  scan_out="$("$PY" -I "$HERE/security_scan.py" --file "$f" --min-severity high --fail-on high 2>&1)"
  if [ $? -eq 1 ] && [ -n "$scan_out" ]; then
    report+="Security/performance scan (high+ only) for $f:"$'\n'"$scan_out"$'\n'
    report+="Fix these, or if a finding is a false positive add '-- nx-ignore <CODE>: <reason>' on that line and tell the user why."$'\n'
  fi
fi

if [ -n "$report" ]; then
  printf '%s' "$report" >&2
  exit 2
fi
exit 0
