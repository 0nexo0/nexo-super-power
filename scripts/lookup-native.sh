#!/usr/bin/env bash
# Look up an RDR3 native by name (or part of it) or by hash in the locally synced native DBs.
# Usage: lookup-native.sh <NAME | partial_name | 0xHASH> [max_results]
# Searches: VORPCORE/RDR3natives (rdr3natives.com data) and alloc8or/rdr3-nativedb-data.
# Run sync-refs.sh first.
set -uo pipefail
Q="${1:-}"; MAX="${2:-15}"
[ -z "$Q" ] && { echo "usage: lookup-native.sh <NAME|0xHASH> [max]" >&2; exit 1; }
DIR="${REDM_REFS_DIR:-$HOME/.cache/redm-vorp-refs}"

FILES=()
[ -f "$DIR/RDR3natives/rdr3natives.json" ]            && FILES+=("rdr3natives=$DIR/RDR3natives/rdr3natives.json")
[ -f "$DIR/rdr3-nativedb-data/natives.json" ]          && FILES+=("nativedb=$DIR/rdr3-nativedb-data/natives.json")
[ ${#FILES[@]} -eq 0 ] && { echo "No native DBs in $DIR — run: bash \${CLAUDE_PLUGIN_ROOT}/scripts/sync-refs.sh" >&2; exit 2; }

PY="$(command -v python3 || command -v python || true)"
if [ -z "$PY" ]; then
  echo "python3 not found — falling back to grep (less precise):" >&2
  for f in "${FILES[@]}"; do grep -n -i -m "$MAX" -- "$Q" "${f#*=}" | sed "s|^|[${f%%=*}] |"; done
  exit 0
fi

"$PY" -I - "$Q" "$MAX" "${FILES[@]}" <<'PY'
import json, sys
q, mx, files = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
qu = q.upper()
is_hash = qu.startswith("0X")
found = 0
for spec in files:
    tag, path = spec.split("=", 1)
    try:
        data = json.load(open(path, encoding="utf-8"))
    except Exception as e:
        print(f"[{tag}] could not read {path}: {e}"); continue
    hits = []
    for ns, natives in data.items():
        if not isinstance(natives, dict): continue
        for h, n in natives.items():
            name = (n.get("name") or "")
            if is_hash:
                if h.upper() == qu or str(n.get("jhash", "")).upper() == qu: hits.append((ns, h, n))
            elif qu == name.upper() or qu in name.upper():
                hits.append((ns, h, n))
    hits.sort(key=lambda x: (x[2].get("name","").upper() != qu, x[2].get("name","")))
    for ns, h, n in hits[:mx]:
        params = ", ".join(f"{p.get('type','?')} {p.get('name','?')}" for p in n.get("params", []))
        print(f"[{tag}] {ns}::{n.get('name') or '(unnamed)'}  {h}")
        print(f"        {n.get('return_type', n.get('results','?'))} ({params})   build={n.get('build','?')}")
        c = (n.get("comment") or n.get("description") or "").strip().replace("\n", " ")
        if c: print(f"        note: {c[:300]}")
    if len(hits) > mx: print(f"[{tag}] ... {len(hits)-mx} more (narrow the query)")
    found += len(hits)
if not found:
    print(f"NOT FOUND: {q} — treat as unverified. Do not guess a hash.")
    sys.exit(3)
PY
