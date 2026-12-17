# CHANGELOG format (Keep a Changelog + SemVer)

Add to the `## [Unreleased]` section at the top. One bullet per change, prefixed by resource:

```markdown
## [Unreleased]
### Added
- `vorp_fishing`: sell prompt at Saint Denis market (server-validated price). (#ticket)
### Changed
- `vorp_stables`: horse spawn distance now `Config.SpawnDistance`.
### Fixed
- `vorp_bank`: withdraw allowed negative amounts — now rejected server-side.
### Removed
### Security
### Database
- `ALTER TABLE ... ` (include migration file path)
```

When releasing: rename `[Unreleased]` → `[x.y.z] - YYYY-MM-DD` and add a fresh `[Unreleased]`.
Bump: MAJOR = breaking events/exports/DB, MINOR = new feature, PATCH = fix.
