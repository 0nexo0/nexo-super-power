# Backup and Rollback Safety

## Before edits
1. Inspect Git status.
2. If the worktree is clean, use a dedicated branch or checkpoint commit when practical.
3. If the worktree contains user changes, do not reset, stash, or overwrite them.
4. Always make a timestamped copy at `<workspace root>/.redm-backups/<resource>/<YYYYMMDD-HHMMSS>/`, outside the deployed resource tree when possible, and make sure `.redm-backups/` is git-ignored.
5. Record changed file paths and SHA-256 hashes in `MANIFEST.txt` inside the backup. Never record secret values.
6. Keep backups until the user chooses to remove them. The plugin's scanner, map and lint scripts skip `.redm-backups/` (and the old `.nexocheat-backups/`).

## Rollback
- Identify the exact resource and backup timestamp.
- Show the files and scope that would be restored.
- Ask for explicit confirmation.
- Prefer restoring only files changed by the Nexocheat run.
- Preserve files created or modified by the user after the backup unless the user explicitly approves overwriting them.
- Never use broad destructive Git commands automatically.
- If the backup is incomplete or ambiguous, stop rather than guessing.
