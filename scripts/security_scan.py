#!/usr/bin/env python3
"""
security_scan.py — static security + performance scanner for RedM / VORP / RSG / FiveM resources.
Part of the redm-vorp plugin. Heuristic: every finding is a lead to review, not proof.

Usage:
  security_scan.py <path> [<path> ...]            scan resources under the paths (dirs or files)
  security_scan.py --file <file.lua>              scan one file in the context of its resource (hook mode)
Options:
  --min-severity {critical,high,medium,low,info}  hide findings below this (default: low)
  --fail-on {critical,high,medium,low,never}      exit 1 if any finding at/above this (default: high)
  --format {text,md,json}                         output format (default: text)
Suppress one finding: put `-- nx-ignore SEC010: reason` (or just `-- nx-ignore`) on that line or the line above.
Exit codes: 0 ok, 1 findings at/above --fail-on, 2 usage error.
"""
import argparse
import bisect
import json
import os
import re
import sys

SEV_ORDER = {"critical": 4, "high": 3, "medium": 2, "low": 1, "info": 0}
SKIP_DIRS = {".git", "node_modules", ".redm-backups", ".nexocheat-backups", "stream", "__pycache__"}

SENSITIVE_CALLS = (
    "addCurrency|removeCurrency|setCurrency|addMoney|removeMoney|AddMoney|RemoveMoney|SetMoney|setMoney|"
    "addItem|AddItem|subItem|removeItem|RemoveItem|giveItem|GiveItem|addWeapon|createWeapon|giveWeapon|"
    "addXp|addXP|AddXP|AddXp|setJob|SetJob|setJobGrade|SetJobGrade|setGroup|SetGroup|SetGang|setGang|setRank|"
    "SetPlayerRoutingBucket|addGold|removeGold|addRol|removeRol"
)
RE_SENSITIVE = re.compile(r"\b(" + SENSITIVE_CALLS + r")\s*\(")
RE_SQL_CALL = re.compile(
    r"(MySQL\s*\.\s*(?:Async\s*\.\s*|Sync\s*\.\s*)?\w+(?:\s*\.\s*await)?|exports\s*\.\s*(?:oxmysql|ghmattimysql)\s*:\s*\w+|"
    r"exports\s*\[\s*__S\d+__\s*\]\s*:\s*\w+)\s*\(")
RE_SQL_WORD = re.compile(r"\b(SELECT|INSERT|UPDATE|DELETE|REPLACE)\b", re.I)
RE_WEBHOOK = re.compile(r"https://(?:canary\.|ptb\.)?discord(?:app)?\.com/api/webhooks/\d+/[\w-]+")
RE_SECRET_ASSIGN = re.compile(
    r"\b(\w*(?:password|passwd|secret|api_?key|webhook|bot_?token|auth_?token|access_?token)\w*)\s*=\s*__S(\d+)__", re.I)
RE_YIELD = re.compile(r"\b(?:Citizen\s*\.\s*)?Wait\s*\(|\.\s*await\s*\(|Citizen\s*\.\s*Await\s*\(|\bAwait\s*\(")
RE_CLIENT_AUTH_ARG = re.compile(r"\b\w*(price|reward|amount|money|cost|payout|salary|xp|gold|cash)\w*\b", re.I)
KEYWORD_OPEN = {"function", "do", "if", "repeat"}
KEYWORD_CLOSE = {"end", "until"}
RE_WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
RE_LONG_OPEN = re.compile(r"\[(=*)\[")


# ------------------------------------------------------------------ Lua stripping
def strip_lua(src):
    """Remove comments, replace string literals by __S<n>__ tokens (newlines preserved).
    Returns (code, strings) where strings[n] = literal text."""
    out, strings = [], []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == "-" and src.startswith("--", i):
            m = RE_LONG_OPEN.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                end = src.find(close, m.end())
                end = n if end == -1 else end + len(close)
                out.append("\n" * src.count("\n", i, end))
                i = end
            else:
                j = src.find("\n", i)
                i = n if j == -1 else j
            continue
        if c in "\"'`":
            j = i + 1
            while j < n:
                ch = src[j]
                if ch == "\\" and c != "`":
                    j += 2
                    continue
                if ch == c or ch == "\n":
                    break
                j += 1
            lit = src[i + 1:j]
            strings.append(lit)
            out.append("__S%d__" % (len(strings) - 1) + "\n" * lit.count("\n"))
            i = j + 1 if j < n and src[j] == c else j
            continue
        if c == "[":
            m = RE_LONG_OPEN.match(src, i)
            if m:
                close = "]" + m.group(1) + "]"
                end = src.find(close, m.end())
                end_lit = n if end == -1 else end
                lit = src[m.end():end_lit]
                strings.append(lit)
                out.append("__S%d__" % (len(strings) - 1) + "\n" * lit.count("\n"))
                i = n if end == -1 else end + len(close)
                continue
        out.append(c)
        i += 1
    return "".join(out), strings


class LuaFile:
    def __init__(self, path, rel, text):
        self.path, self.rel, self.text = path, rel, text
        self.code, self.strings = strip_lua(text)
        self.line_starts = [0] + [m.end() for m in re.finditer("\n", self.code)]
        self.src_lines = text.split("\n")
        self.words = [(m.start(), m.group()) for m in RE_WORD.finditer(self.code)]
        self.word_pos = [w[0] for w in self.words]

    def line_of(self, pos):
        return bisect.bisect_right(self.line_starts, pos)

    def lit(self, token):
        m = re.fullmatch(r"\s*__S(\d+)__\s*", token or "")
        return self.strings[int(m.group(1))] if m else None

    def block_end(self, kw_pos):
        """Given the position of an opening keyword (function/do/if/repeat/while), return pos after its matching end."""
        k = bisect.bisect_left(self.word_pos, kw_pos)
        depth = 0
        for idx in range(k, len(self.words)):
            pos, w = self.words[idx]
            if w in KEYWORD_OPEN:
                depth += 1
            elif w in KEYWORD_CLOSE:
                depth -= 1
                if depth == 0:
                    return pos + len(w)
        return len(self.code)

    def paren_end(self, open_pos):
        depth = 0
        for j in range(open_pos, len(self.code)):
            ch = self.code[j]
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    return j
        return len(self.code) - 1

    def split_args(self, open_pos):
        """Split the call args starting at '(' into [(start, end)], honouring brackets and Lua blocks."""
        close = self.paren_end(open_pos)
        args, start, depth, block = [], open_pos + 1, 0, 0
        j = open_pos + 1
        while j < close:
            ch = self.code[j]
            if ch.isalpha() or ch == "_":
                m = RE_WORD.match(self.code, j)
                w = m.group()
                if w in KEYWORD_OPEN:
                    block += 1
                elif w in KEYWORD_CLOSE:
                    block -= 1
                j = m.end()
                continue
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
            elif ch == "," and depth == 0 and block == 0:
                args.append((start, j))
                start = j + 1
            j += 1
        if self.code[start:close].strip():
            args.append((start, close))
        return args, close

    def suppressed(self, line, code):
        for ln in (line, line - 1):
            if 1 <= ln <= len(self.src_lines):
                m = re.search(r"nx-ignore(?:\s+([A-Z0-9, ]+))?", self.src_lines[ln - 1])
                if m and (not m.group(1) or code in m.group(1)):
                    return True
        return False


# ------------------------------------------------------------------ manifest
def parse_manifest(res_dir, mpath):
    with open(mpath, encoding="utf-8", errors="replace") as fh:
        code, strings = strip_lua(fh.read())
    sides = {"client": [], "server": [], "shared": [], "files": [], "ui_page": [], "escrow_ignore": []}
    key_map = {"client_script": "client", "client_scripts": "client", "server_script": "server",
               "server_scripts": "server", "shared_script": "shared", "shared_scripts": "shared",
               "file": "files", "files": "files", "ui_page": "ui_page", "escrow_ignore": "escrow_ignore"}
    for m in re.finditer(r"\b(client_scripts?|server_scripts?|shared_scripts?|files?|ui_page|escrow_ignore)\b\s*(\{|\(|__S\d+__)", code):
        key = key_map[m.group(1)]
        if m.group(2) in "{(":
            closer = "}" if m.group(2) == "{" else ")"
            end = code.find(closer, m.end())
            body = code[m.end():end if end != -1 else len(code)]
            toks = re.findall(r"__S(\d+)__", body)
        else:
            toks = [re.search(r"\d+", m.group(2)).group()]
        line = code.count("\n", 0, m.start()) + 1
        for t in toks:
            sides[key].append((strings[int(t)], line))
    return sides


def glob_to_regex(pattern):
    """CFX-style glob: '**/' any depth (incl. none), '**' anything, '*' within one folder, '?' one char."""
    out, i = [], 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out.append("(?:.*/)?")
            i += 3
        elif pattern.startswith("**", i):
            out.append(".*")
            i += 2
        elif pattern[i] == "*":
            out.append("[^/]*")
            i += 1
        elif pattern[i] == "?":
            out.append("[^/]")
            i += 1
        else:
            out.append(re.escape(pattern[i]))
            i += 1
    return re.compile("".join(out) + r"\Z")


def expand(res_dir, pattern):
    if pattern.startswith("@"):
        return None
    pattern = pattern.replace("\\", "/")
    if pattern.startswith("./"):
        pattern = pattern[2:]
    if not any(ch in pattern for ch in "*?"):
        p = os.path.join(res_dir, pattern)
        return [os.path.normpath(p)] if os.path.isfile(p) else []
    rx = glob_to_regex(pattern)
    found = []
    for root, dirs, files in os.walk(res_dir):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
        for f in files:
            rel = os.path.relpath(os.path.join(root, f), res_dir).replace("\\", "/")
            if rx.match(rel):
                found.append(os.path.normpath(os.path.join(root, f)))
    return sorted(found)


# ------------------------------------------------------------------ scanner
class Scanner:
    def __init__(self):
        self.findings = []
        self.global_client_triggers = set()
        self.global_server_handlers = set()
        self.global_internal_triggers = set()
        self.res_net_names = set()
        self.pending_internal = []

    def add(self, sev, code, lf_or_path, line, msg):
        if isinstance(lf_or_path, LuaFile):
            if lf_or_path.suppressed(line, code):
                return
            path = lf_or_path.rel
        else:
            path = lf_or_path
        self.findings.append({"severity": sev, "code": code, "file": path, "line": line, "message": msg})

    # -------------------------------------------------------------- per resource
    def scan_resource(self, res_dir, root_for_rel):
        name = os.path.basename(os.path.normpath(res_dir))
        manifest = None
        for mf in ("fxmanifest.lua", "__resource.lua"):
            if os.path.isfile(os.path.join(res_dir, mf)):
                manifest = os.path.join(res_dir, mf)
                break
        rel = lambda p: os.path.relpath(p, root_for_rel).replace("\\", "/")
        side_of = {}  # abs path -> set of sides
        if manifest:
            sides = parse_manifest(res_dir, manifest)
            seen = {}
            for side in ("shared", "client", "server", "files"):
                for pat, line in sides[side]:
                    paths = expand(res_dir, pat)
                    if paths is None:
                        continue
                    if not paths:
                        sev = "medium" if any(ch in pat for ch in "*?[") else "high"
                        self.add(sev, "MAN001", rel(manifest), line, "manifest entry matches no file on disk: %s" % pat)
                    is_glob = any(ch in pat for ch in "*?")
                    for p in paths:
                        side_of.setdefault(p, set()).add(side)
                        if side != "files" and p.endswith(".lua"):
                            if p in seen:
                                prev_side, prev_glob = seen[p]
                                if prev_side != side and {prev_side, side} != {"client", "server"}:
                                    self.add("medium", "MAN002", rel(manifest), line,
                                             "%s is loaded both as %s and %s script" % (rel(p), prev_side, side))
                                elif prev_side == side and (is_glob or prev_glob):
                                    self.add("low", "MAN003", rel(manifest), line,
                                             "%s is listed explicitly and also matched by a glob — fine if intentional for load order" % rel(p))
                                elif prev_side == side:
                                    self.add("medium", "MAN002", rel(manifest), line, "%s is listed twice" % rel(p))
                            else:
                                seen[p] = (side, is_glob)
            for pat, line in sides["ui_page"]:
                for p in expand(res_dir, pat) or []:
                    side_of.setdefault(p, set()).add("files")

        lua_files = []
        for root, dirs, files in os.walk(res_dir):
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
            # nested resources are scanned on their own
            if root != res_dir and (os.path.isfile(os.path.join(root, "fxmanifest.lua")) or os.path.isfile(os.path.join(root, "__resource.lua"))):
                dirs[:] = []
                continue
            for f in files:
                p = os.path.normpath(os.path.join(root, f))
                if f.endswith(".lua"):
                    lua_files.append(p)
                elif "files" in side_of.get(p, set()) and f.endswith((".js", ".html", ".htm", ".json", ".txt", ".cfg")):
                    self.scan_client_text(p, rel(p))

        loaded = []
        for p in lua_files:
            if os.path.basename(p) in ("fxmanifest.lua", "__resource.lua") and os.path.dirname(p) == os.path.normpath(res_dir):
                continue
            sides = side_of.get(p)
            if not sides:
                low = p.replace("\\", "/").lower()
                if "/client/" in low or os.path.basename(low).startswith(("cl_", "client")):
                    sides = {"client"}
                elif "/server/" in low or os.path.basename(low).startswith(("sv_", "server")):
                    sides = {"server"}
                else:
                    sides = {"unknown"}
            try:
                with open(p, encoding="utf-8", errors="replace") as fh:
                    lf = LuaFile(p, rel(p), fh.read())
            except OSError:
                continue
            loaded.append((lf, sides))
        # pass 1: names registered as network events anywhere in this resource (server side)
        res_net = set()
        for lf, sides in loaded:
            if sides & {"server", "shared", "unknown"}:
                for m in re.finditer(r"\b(RegisterNetEvent|RegisterServerEvent)\s*\(\s*__S(\d+)__", lf.code):
                    res_net.add(lf.strings[int(m.group(2))])
        self.res_net_names = res_net
        # pass 2: checks
        for lf, sides in loaded:
            self.scan_lua(lf, sides, name, res_dir)

    # -------------------------------------------------------------- client-delivered non-Lua
    def scan_client_text(self, path, relp):
        try:
            with open(path, encoding="utf-8", errors="replace") as fh:
                text = fh.read()
        except OSError:
            return
        for m in RE_WEBHOOK.finditer(text):
            self.add("critical", "SEC001", relp, text.count("\n", 0, m.start()) + 1,
                     "Discord webhook URL in a client-downloadable file — rotate it and move it server-side")

    # -------------------------------------------------------------- Lua checks
    def scan_lua(self, lf, sides, res_name, res_dir):
        client_visible = bool(sides & {"client", "shared", "files"})
        server_side = bool(sides & {"server", "shared"}) or sides == {"unknown"}
        code = lf.code

        # SEC001/SEC002 secrets
        for idx, s in enumerate(lf.strings):
            if RE_WEBHOOK.search(s):
                line = self._line_of_string(lf, idx)
                if client_visible:
                    self.add("critical", "SEC001", lf, line, "Discord webhook URL in a client-visible file — rotate it and move it to config/server.lua via a convar")
                else:
                    self.add("medium", "SEC002", lf, line, "hard-coded webhook URL in server code — read it from a convar so it is not committed")
        for m in RE_SECRET_ASSIGN.finditer(code):
            val = lf.strings[int(m.group(2))]
            if re.fullmatch(r"\S{8,}", val) and not re.search(r"(REPLACE|CHANGE|YOUR_|xxx|example|placeholder)", val, re.I) and not val.startswith(("http://", "https://")):
                line = lf.line_of(m.start())
                if client_visible:
                    self.add("critical", "SEC001", lf, line, "secret-looking value '%s' in a client-visible file" % m.group(1))
                else:
                    self.add("medium", "SEC002", lf, line, "secret-looking literal '%s' in server code — use a convar" % m.group(1))
        if client_visible and re.search(r"(^|/)(config/server|server_config|sv_config|config_server)\.lua$", lf.rel.lower()):
            self.add("high", "SEC070", lf, 1, "server-only config file is loaded by client/shared/files — move it to server_scripts only")

        # SQL concatenation (any side)
        for m in RE_SQL_CALL.finditer(code):
            args, _ = lf.split_args(m.end() - 1)
            if not args:
                continue
            a0 = code[args[0][0]:args[0][1]]
            lits = [lf.strings[int(t)] for t in re.findall(r"__S(\d+)__", a0)]
            if not any(RE_SQL_WORD.search(x) for x in lits):
                continue
            line = lf.line_of(m.start())
            if ".." in a0:
                operands = [o.strip() for o in a0.split("..")]
                dynamic = [o for o in operands if not re.fullmatch(r"\(?\s*__S\d+__\s*\)?", o)]
                if dynamic and all(re.match(r"table\s*\.\s*concat\s*\(", o) for o in dynamic):
                    self.add("low", "SEC032", lf, line, "SQL with a concatenated placeholder list — make sure only '?' fragments / fixed column names are concatenated")
                else:
                    self.add("high", "SEC030", lf, line, "SQL built by string concatenation — use ? placeholders (oxmysql)")
            elif re.search(r"format\s*\(", a0) and any("%s" in x or "%d" in x for x in lits):
                self.add("medium", "SEC031", lf, line, "SQL built with string.format — only safe for fixed identifiers; use ? for values")

        if server_side:
            self.scan_server_handlers(lf, res_name)
            self.scan_commands(lf)
        if "client" in sides or "shared" in sides:
            self.scan_client_triggers(lf)
        self.scan_perf(lf, client_side=("client" in sides or "shared" in sides))

        # layout (low): Lua at resource root other than manifest
        if os.path.dirname(os.path.normpath(lf.path)) == os.path.normpath(res_dir):
            self.add("low", "LAY001", lf.rel, 1, "Lua file at resource root — standard layout keeps Lua in server/ client/ config/ shared/ (locale folders allowed)")

    def _line_of_string(self, lf, idx):
        pos = lf.code.find("__S%d__" % idx)
        return lf.line_of(pos) if pos >= 0 else 1

    def scan_server_handlers(self, lf, res_name):
        code = lf.code
        net_names = self.res_net_names
        self.global_server_handlers |= net_names
        for m in re.finditer(r"\bTriggerEvent\s*\(\s*__S(\d+)__", code):
            self.global_internal_triggers.add(lf.strings[int(m.group(1))])

        pat = re.compile(r"\b(RegisterNetEvent|RegisterServerEvent|AddEventHandler|RegisterProtectedEvent)\s*\(")
        for m in pat.finditer(code):
            args, _ = lf.split_args(m.end() - 1)
            if len(args) < 2:
                continue
            ev = lf.lit(code[args[0][0]:args[0][1]])
            if ev is None:
                continue
            fn_arg = args[-1] if m.group(1) == "RegisterProtectedEvent" else args[1]
            fn_text = code[fn_arg[0]:fn_arg[1]]
            fm = re.match(r"\s*function\s*\(([^)]*)\)", fn_text)
            if not fm:
                continue
            protected = m.group(1) == "RegisterProtectedEvent"
            is_net = protected or m.group(1) in ("RegisterNetEvent", "RegisterServerEvent") or ev in net_names
            if not is_net:
                continue
            params = [p.strip() for p in fm.group(1).split(",") if p.strip() and p.strip() != "..."]
            if protected and params:
                params = params[1:]  # first param is the server-provided src
            body_start = fn_arg[0] + fm.end()
            body_end = lf.block_end(fn_arg[0] + fn_text.find("function"))
            body = code[body_start:body_end]
            self.check_handler_body(lf, ev, params, body, body_start, protected)
            if m.group(1) == "RegisterNetEvent":
                self.pending_internal.append((lf, ev, lf.line_of(m.start()), res_name))

    def check_handler_body(self, lf, ev, params, body, base, protected):
        code = lf.code
        for sm in RE_SENSITIVE.finditer(body):
            open_pos = base + sm.end() - 1
            args, close = lf.split_args(open_pos)
            arg_text = code[open_pos:close]
            hit = [p for p in params if re.search(r"\b%s\b" % re.escape(p), arg_text)]
            if not hit:
                continue
            line = lf.line_of(base + sm.start())
            if protected:
                self.add("low", "SEC010", lf, line,
                         "%s(): client value %s reaches %s — schema-validated; confirm the player may choose it" % (ev, ", ".join(hit), sm.group(1)))
                continue
            validated = any(re.search(
                r"(tonumber\s*\(\s*{0}\b|math\.\w+\s*\(\s*{0}\b|\b{0}\s*[<>]=?|type\s*\(\s*{0}\s*\)|\[\s*{0}\s*\]|\b{0}\s*[=~]=|[=~]=\s*{0}\b|NXSecurity\.|\bV\.\w+\s*\()"
                .format(re.escape(p)), body) for p in hit)
            sev = "medium" if validated else "high"
            self.add(sev, "SEC010", lf, line,
                     "net event '%s': client-supplied %s flows into %s() — derive it server-side or validate type/range/ownership"
                     % (ev, ", ".join(hit), sm.group(1)))
        for qm in RE_SQL_CALL.finditer(body):
            open_pos = base + qm.end() - 1
            args, close = lf.split_args(open_pos)
            if len(args) < 2:
                continue
            arg_text = code[args[1][0]:close]
            lits = " ".join(lf.strings[int(t)] for t in re.findall(r"__S(\d+)__", code[args[0][0]:args[0][1]]))
            if not re.search(r"\b(INSERT|UPDATE|DELETE|REPLACE)\b", lits, re.I):
                continue
            hit = [p for p in params if re.search(r"\b%s\b" % re.escape(p), arg_text)]
            if hit and not protected:
                self.add("medium", "SEC011", lf, lf.line_of(base + qm.start()),
                         "net event '%s': client value %s written to the database — validate it first" % (ev, ", ".join(hit)))
        y = RE_YIELD.search(body)
        if y:
            after = body[y.end():]
            sm = re.search(r"\bsource\b", after)
            if sm:
                self.add("medium", "SEC013", lf, lf.line_of(base + y.end() + sm.start()),
                         "net event '%s': `source` read after a yield (Wait/await) — capture `local src = source` at the top" % ev)
        if not protected:
            for p in params:
                if re.fullmatch(r"(?i)(target\w*|player\w*|serverid|server_id|tsrc|targetsrc|pid|id)", p):
                    if re.search(r"\b(TriggerClientEvent|getUser|GetPlayer|GetPlayerPed|DropPlayer)\s*\([^)]*\b%s\b" % re.escape(p), body):
                        self.add("medium", "SEC012", lf, lf.line_of(base),
                                 "net event '%s': client chooses target '%s' — verify relationship/distance server-side" % (ev, p))
                        break

    def scan_commands(self, lf):
        code = lf.code
        for m in re.finditer(r"(?<![\w.:])RegisterCommand\s*\(", code):
            args, _ = lf.split_args(m.end() - 1)
            if len(args) < 2:
                continue
            fn_text = code[args[1][0]:args[1][1]]
            if not re.match(r"\s*function\b", fn_text):
                continue
            restricted = len(args) >= 3 and code[args[2][0]:args[2][1]].strip() == "true"
            guarded = re.search(r"IsPlayerAceAllowed|\b(source|src|s|playerId|_source)\s*[~=]=\s*0\b|HasAce|isAdmin|IsAdmin|getGroup|group\s*==", fn_text)
            if not restricted and not guarded and RE_SENSITIVE.search(fn_text):
                self.add("high", "SEC020", lf, lf.line_of(m.start()),
                         "command '%s' changes money/items/jobs without a permission check — console-only (source == 0) or ACE check"
                         % (lf.lit(code[args[0][0]:args[0][1]]) or "?"))

    def scan_client_triggers(self, lf):
        code = lf.code
        for m in re.finditer(r"\bTriggerServerEvent\s*\(", code):
            args, _ = lf.split_args(m.end() - 1)
            if not args:
                continue
            ev = lf.lit(code[args[0][0]:args[0][1]])
            if ev:
                self.global_client_triggers.add(ev)
            rest = " ".join(code[a:b] for a, b in args[1:])
            rest_clean = re.sub(r"__S\d+__", "", rest)
            hit = RE_CLIENT_AUTH_ARG.search(rest_clean)
            if hit:
                self.add("medium", "SEC050", lf, lf.line_of(m.start()),
                         "client sends '%s' to '%s' — the server must derive prices/rewards/amounts itself" % (hit.group(0), ev or "?"))

    def scan_perf(self, lf, client_side):
        code = lf.code
        for m in re.finditer(r"\bwhile\s+true\s+do\b", code):
            do_pos = m.end() - 2
            end = lf.block_end(do_pos)
            body = code[m.end():end]
            line = lf.line_of(m.start())
            waits = re.findall(r"\b(?:Citizen\s*\.\s*)?Wait\s*\(\s*([^)]*)\)", body)
            if not waits and not re.search(r"\.await\b|Citizen\.Await|\bbreak\b|\breturn\b", body):
                self.add("high", "PERF002", lf, line, "infinite loop without Wait() — freezes the resource/server")
                continue
            if waits and all(w.strip() in ("0", "") for w in waits):
                sev = "medium" if client_side else "high"
                self.add(sev, "PERF001", lf, line, "loop runs every frame (Wait(0) only) — use a distance/state based sleep")
            if re.search(r"\b(GetHashKey|joaat)\s*\(\s*__S\d+__\s*\)", body):
                self.add("low", "PERF003", lf, line, "hash computed inside a loop — compute once outside or use a backtick hash")
            if re.search(r"\b(?:Citizen\s*\.\s*)?CreateThread\s*\(", body):
                self.add("medium", "PERF004", lf, line, "thread created inside a loop — possible thread leak")
            if client_side and re.search(r"\bTriggerServerEvent\s*\(", body) and waits and all(re.fullmatch(r"\s*\d+\s*", w) and int(w) < 500 for w in waits):
                self.add("medium", "PERF005", lf, line, "TriggerServerEvent inside a fast loop — network spam; send on change only")

    def finish(self):
        for lf, ev, line, res in self.pending_internal:
            if ev in self.global_internal_triggers and ev not in self.global_client_triggers:
                self.add("medium", "SEC040", lf, line,
                         "'%s' is triggered only server-side (in the scanned code) but registered with RegisterNetEvent — "
                         "if no client of any resource sends it, use AddEventHandler so clients cannot call it" % ev)


# ------------------------------------------------------------------ discovery / main
def find_resources(path):
    path = os.path.abspath(path)
    if os.path.isfile(path):
        path = os.path.dirname(path)
    out = []
    for root, dirs, files in os.walk(path):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
        if "fxmanifest.lua" in files or "__resource.lua" in files:
            out.append(root)
    return out


def resource_of(file_path):
    d = os.path.dirname(os.path.abspath(file_path))
    while True:
        if os.path.isfile(os.path.join(d, "fxmanifest.lua")) or os.path.isfile(os.path.join(d, "__resource.lua")):
            return d
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent


def main(argv=None):
    ap = argparse.ArgumentParser(description="RedM/FiveM resource security + performance scanner")
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--file")
    ap.add_argument("--min-severity", default="low", choices=list(SEV_ORDER))
    ap.add_argument("--fail-on", default="high", choices=list(SEV_ORDER) + ["never"])
    ap.add_argument("--format", default="text", choices=["text", "md", "json"])
    a = ap.parse_args(argv)
    if not a.paths and not a.file:
        ap.print_usage(sys.stderr)
        return 2

    sc = Scanner()
    only_file = None
    if a.file:
        res = resource_of(a.file)
        if not res:
            return 0  # not inside a resource: nothing to check
        only_file = os.path.relpath(os.path.abspath(a.file), os.path.dirname(res)).replace("\\", "/")
        sc.scan_resource(res, os.path.dirname(res))
        manifest_edit = os.path.basename(a.file) in ("fxmanifest.lua", "__resource.lua")
        sc.findings = [f for f in sc.findings if f["file"] == only_file or (manifest_edit and f["code"].startswith(("MAN", "SEC070")))]
    else:
        resources = []
        for p in a.paths:
            if not os.path.exists(p):
                print("path not found: %s" % p, file=sys.stderr)
                return 2
            resources += find_resources(p)
        resources = sorted(set(resources))
        base = os.path.commonpath([os.path.dirname(r) for r in resources]) if resources else os.getcwd()
        for r in resources:
            sc.scan_resource(r, base)
        sc.finish()

    minimum = SEV_ORDER[a.min_severity]
    shown = [f for f in sc.findings if SEV_ORDER[f["severity"]] >= minimum]
    shown.sort(key=lambda f: (-SEV_ORDER[f["severity"]], f["file"], f["line"]))
    counts = {s: sum(1 for f in sc.findings if f["severity"] == s) for s in SEV_ORDER}

    if a.format == "json":
        print(json.dumps({"counts": counts, "findings": shown}, indent=2))
    elif a.format == "md":
        print("| Severity | Code | File:line | Finding |\n|---|---|---|---|")
        for f in shown:
            print("| %s | %s | `%s:%d` | %s |" % (f["severity"], f["code"], f["file"], f["line"], f["message"].replace("|", "\\|")))
        print("\nCounts: " + ", ".join("%s %d" % (k, v) for k, v in counts.items()))
    else:
        for f in shown:
            print("%-8s %-7s %s:%d  %s" % (f["severity"].upper(), f["code"], f["file"], f["line"], f["message"]))
        if not a.file:
            print("-- %s" % ", ".join("%s %d" % (k, v) for k, v in counts.items()))

    if a.fail_on == "never":
        return 0
    threshold = SEV_ORDER[a.fail_on]
    return 1 if any(SEV_ORDER[f["severity"]] >= threshold for f in sc.findings) else 0


if __name__ == "__main__":
    sys.exit(main())
