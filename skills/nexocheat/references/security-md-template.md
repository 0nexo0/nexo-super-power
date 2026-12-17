# SECURITY.md template (Nexocheat)

Copy this skeleton to `<resource>/SECURITY.md` and fill it **only with facts from the real diff and verification**. Mark anything not done as ⏳ pending / ⚠️ partial / ❔ not verified. Never write secret values (webhooks, keys, passwords, tokens). Keep identifiers (event names, file paths, config keys) exactly as in the code, in both sections.

```markdown
# SECURITY — <ResourceName>

> Nexocheat security hardening · <YYYY-MM-DD> · version <x.y.z or "unknown">
> Backup: `<backup path>`

---

## සිංහල

### 1. සාරාංශය
<මොනවද වෙනස් කළේ, ඇයි — කෙටියෙන්.>

### 2. ෆෝල්ඩර ව්‍යුහය
<අලුත් ෆෝල්ඩර ගස (server/ · client/ · config/ · shared/).>

| පරණ path | අලුත් path | හේතුව |
|---|---|---|

### 3. එකතු කළ / වෙනස් කළ / ඉවත් කළ ෆයිල්
| ෆයිල් | වෙනස | හේතුව |
|---|---|---|

### 4. ආරක්ෂා කළ events / callbacks / commands
| Event | දිශාව | එකතු කළ පරීක්ෂාව | තත්ත්වය |
|---|---|---|---|

### 5. Server-side වලට ගෙනගිය logic සහ client එකේ ඉතුරු වූ code
### 6. Server-only config (`config/server.lua`) — ගෙනගිය settings වර්ග (අගයන් නොවේ)
### 7. Honeypot / canary events — හඳුනාගන්නේ මොනවද, log වෙන දේ, false-positive ආරක්ෂාව
### 8. Rate limits, payload / permission / distance පරීක්ෂා, replay ආරක්ෂාව, risk score
### 9. Discord සහ MySQL logging (SQL migration අවශ්‍ය නම් — apply කර නැත)
### 10. කළ පරීක්ෂණ සහ ප්‍රතිඵල (✔ / ✗ / ⏳ run කළේ නැත)
### 11. ඉතුරු අවදානම්, server owner කළ යුතු setup, pending වැඩ
### 12. වැදගත් සටහන
Server-side code සාමාන්‍යයෙන් game client එකට යන්නේ නැහැ, නමුත් server/host/source-control compromise එකකින් leak වෙන්න පුළුවන්. කිසිම anti-cheat පද්ධතියකට 100% ආරක්ෂාව සහතික කරන්න බැහැ.

### 13. වෙනස් කිරීම් ඉතිහාසය

---

## English

### 1. Summary
### 2. Folder structure
| Old path | New path | Reason |
|---|---|---|

### 3. Files added / modified / removed
| File | Change | Reason |
|---|---|---|

### 4. Protected events / callbacks / commands
| Event | Direction | Validation added | Status |
|---|---|---|---|

### 5. Logic moved server-side and client code kept (with reason)
### 6. Server-only config (`config/server.lua`) — kinds of settings moved (no values)
### 7. Honeypot / canary events — what they detect, evidence logged, false-positive safeguards
### 8. Rate limits, payload / permission / distance checks, replay protection, risk scoring
### 9. Discord and MySQL logging (SQL migration, if any — not applied)
### 10. Tests and verification (✔ / ✗ / ⏳ not run)
### 11. Remaining risks, server-owner setup steps, pending work
### 12. Important note
Server-side code is not normally sent to game clients, but it can still leak through a server, host or source-control compromise. No anti-cheat system guarantees 100% protection.

### 13. Change history
```

When `SECURITY.md` already exists: keep its history, add a new dated entry to section 13 in both languages, and update the other sections to describe the current state.
