#!/usr/bin/env bash
# Stop hook: if Lua/SQL/NUI/manifest files changed in the git working tree (tracked or untracked)
# but CHANGELOG.md did not, block Claude from finishing once and ask it to update the changelog.
input="$(cat)"
# Avoid loops: if we already blocked once this turn, let it stop.
printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# -uall lists files inside new folders; strip status columns, rename arrows and quotes.
changed="$(git status --porcelain -uall 2>/dev/null | sed -E 's/^.{3}//; s/^.* -> //; s/^"(.*)"$/\1/')"
code_changed="$(printf '%s\n' "$changed" | grep -vE '(^|/)\.(redm|nexocheat)-backups/' | grep -E '\.(lua|sql|js|html|css)$' | head -20)"
[ -z "$code_changed" ] && exit 0

if ! printf '%s\n' "$changed" | grep -qE '(^|/)CHANGELOG\.md$'; then
  {
    echo "CHANGELOG guard: code changed but CHANGELOG.md was not updated."
    echo "Changed files:"; printf '%s\n' "$code_changed" | sed 's/^/  - /'
    echo "Add entries under '## [Unreleased]' (Added/Changed/Fixed/Removed/Security/Database), each prefixed with the resource name, then finish."
    echo "If these changes were already present before this session and you did not touch them, say so to the user instead."
  } >&2
  exit 2
fi
exit 0
