---
description: Security-update existing resources (alias of the nexocheat skill) — one, several or --all
argument-hint: <ResourceName...|--all> [--audit|--fix|--verify|--rollback]
---
Use the `nexocheat` skill of this plugin with these arguments: $ARGUMENTS

If no arguments were given, run `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.py <resources_dir> --format md --fail-on never`
(resources dir from CODEBASE_MAP.md, else `./resources`), show the ranked results, and ask which resources to harden.
