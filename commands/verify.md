---
description: Audit Lua files for unverified APIs, natives, hashes, anims, scenarios, security holes and performance problems
argument-hint: <file or resource dir>
---
1. Run `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py $ARGUMENTS --format md --fail-on never` and `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lint-lua.sh $ARGUMENTS`.
2. Delegate identifier verification to the `vorp-verifier` agent for: $ARGUMENTS
3. Return:
   - identifier table: identifier | file:line | status (verified/version-mismatch/wrong/conflict/unverified) | source | fix
   - security + performance table from the scanner, each lead confirmed or dismissed after reading the code
   - lint result
Do not edit files unless the user asks. For full hardening suggest `/redm-vorp:nexocheat <resource>`.
