---
description: Debug a RedM/VORP issue from an error, log or symptom
argument-hint: <error text / symptom / resource>
---
Use the `redm-vorp-dev` skill and `references/debug-and-test.md`. Problem: $ARGUMENTS

1. Reproduce on paper: which side, which resource, file:line (grep the error text).
2. Read the code involved and anything it calls (follow events across resources using CODEBASE_MAP.md).
3. List hypotheses ranked by likelihood with the evidence for each. Verify any native/API involved against approved sources.
4. Propose the minimal fix. Apply it only after showing it (unless the user said "just fix it").
5. Lint, give test plan + expected console output, update CHANGELOG.md under Fixed.
