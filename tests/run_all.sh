#!/usr/bin/env bash
# Self-test for the plugin: Lua module tests, scanner expectations on fixtures, hook behaviour.
# Usage: bash tests/run_all.sh        (from anywhere; needs python3 + lua5.4/luac)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0
ok()  { echo "PASS $*"; }
bad() { echo "FAIL $*"; fail=1; }

# 1. security module unit tests
LUA="$(command -v lua5.4 || command -v lua || true)"
if [ -n "$LUA" ]; then
  "$LUA" "$ROOT/tests/security_module_test.lua" "$ROOT" && ok "security module" || bad "security module"
else
  echo "SKIP security module (no lua5.4)"
fi

# 2. fixtures: build a temp resources tree with the template copied into good_res
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/resources/[test]" "$T/resources/.redm-backups/bad_res/1"
cp -r "$ROOT/tests/fixtures/bad_res" "$ROOT/tests/fixtures/good_res" "$T/resources/[test]/"
cp "$ROOT/templates/security/server/security.lua" "$T/resources/[test]/good_res/server/security.lua"
cp "$ROOT/templates/security/config/server.lua" "$T/resources/[test]/good_res/config/server.lua"
cp "$ROOT/tests/fixtures/bad_res/fxmanifest.lua" "$T/resources/.redm-backups/bad_res/1/"

counts="$(python3 -I "$ROOT/scripts/security_scan.py" "$T/resources" --format json --fail-on never | python3 -I -c 'import json,sys; c=json.load(sys.stdin)["counts"]; print(c["critical"], c["high"])')"
[ "$counts" = "3 7" ] && ok "scanner fixture counts (critical high = $counts)" || bad "scanner fixture counts: got '$counts', want '3 7'"
python3 -I "$ROOT/scripts/security_scan.py" "$T/resources/[test]/good_res" --min-severity high >/dev/null && ok "good_res has no high findings" || bad "good_res has high findings"

# 3. hooks
out="$(printf '{"tool_input":{"file_path":"%s"}}' "$T/resources/[test]/bad_res/server/main.lua" | bash "$ROOT/scripts/post-edit.sh" 2>&1)"; rc=$?
[ $rc -eq 2 ] && echo "$out" | grep -q SEC030 && ok "post-edit reports bad file (exit 2)" || bad "post-edit on bad file (rc=$rc)"
printf '{"tool_input":{"file_path":"%s"}}' "$T/resources/[test]/good_res/server/main.lua" | bash "$ROOT/scripts/post-edit.sh" >/dev/null 2>&1 && ok "post-edit quiet on good file" || bad "post-edit on good file"
bash "$ROOT/scripts/map-codebase.sh" "$T/resources" "$T/MAP.md" >/dev/null && grep -q "Resources found: 2" "$T/MAP.md" && ok "map skips backups" || bad "map-codebase"

G="$T/git"; mkdir -p "$G"; (cd "$G" && git init -q && git config user.email t@t && git config user.name t && echo x > CHANGELOG.md && git add . && git commit -qm i && mkdir -p "a b" && echo 'print(1)' > "a b/x.lua")
echo '{}' | CLAUDE_PROJECT_DIR="$G" bash "$ROOT/scripts/changelog-guard.sh" 2>/dev/null; [ $? -eq 2 ] && ok "changelog guard blocks" || bad "changelog guard"
echo '{"stop_hook_active": true}' | CLAUDE_PROJECT_DIR="$G" bash "$ROOT/scripts/changelog-guard.sh" && ok "changelog guard no loop" || bad "changelog guard loop"

bash "$ROOT/scripts/lint-lua.sh" "$ROOT/templates" >/dev/null && ok "templates lint" || bad "templates lint"
[ $fail -eq 0 ] && echo "ALL PASSED" || echo "SOME TESTS FAILED"
exit $fail
