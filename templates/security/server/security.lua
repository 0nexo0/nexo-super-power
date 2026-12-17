-- =====================================================================================
-- NXSecurity — server-side security layer for one RedM / VORP / RSG / FiveM resource
-- Template from the redm-vorp plugin (v2.0.0). Copy into <resource>/server/security.lua.
--
-- fxmanifest.lua load order (server side):
--     server_scripts {
--         'config/server.lua',     -- ServerConfig.Security (server-only, never shared/client)
--         'server/security.lua',   -- this file
--         'server/*.lua' ...       -- your handlers, which use NXSecurity
--     }
--
-- Framework-agnostic on purpose: it only uses CFX server runtime functions
-- (RegisterNetEvent, AddEventHandler, RegisterCommand, GetPlayerName, GetPlayerIdentifiers,
--  IsPlayerAceAllowed, GetPlayerPed, GetEntityCoords, DropPlayer, PerformHttpRequest,
--  GetGameTimer, CreateThread, Wait, json) — see https://docs.fivem.net/docs/ .
-- Framework lookups (VORP / RSG character id, job, gang) are plugged in through
-- NXSecurity.SetCharacterResolver() and the per-event `permission` / `validate` functions,
-- written with APIs verified for the installed framework version.
--
-- What it does NOT do: it cannot identify a cheat executor, it cannot protect other
-- resources, and it never bans automatically. A rejected request is evidence, not proof.
-- =====================================================================================

NXSecurity = NXSecurity or {}
local S = NXSecurity
local RESOURCE = GetCurrentResourceName()

-- ---------------------------------------------------------------- configuration
local DEFAULTS = {
    Enabled = true,
    Debug = false,
    DefaultRateLimit = { max = 10, window = 10000 },   -- calls per window (ms), per player per event
    RiskDecayPerMinute = 5,
    AlertThreshold = 50,           -- risk score that sends an admin alert
    AlertCooldownMs = 300000,      -- one alert per player per 5 min
    KickThreshold = 0,             -- 0 = never kick automatically (recommended default)
    KickMessage = 'Disconnected by server security. Contact staff if you think this is a mistake.',
    ConsoleLogIntervalMs = 5000,   -- same player+event+reason printed at most once per interval
    LogIdentifiers = { 'license', 'license2', 'discord', 'steam', 'fivem' }, -- 'ip' is never logged unless added here
    Weights = {
        invalid_payload = 10, rate_limit = 5, cooldown = 2, busy = 1, permission = 15,
        distance = 10, state = 10, replay = 15, honeypot = 40, error = 0,
    },
    Discord = { Enabled = false, Webhook = '', Username = 'Server Security', MinIntervalMs = 2000, MaxQueue = 50 },
    Database = { Enabled = false, Table = 'security_logs' },
}

local function deepMerge(base, over)
    local out = {}
    for k, v in pairs(base) do
        if type(v) == 'table' then out[k] = deepMerge(v, {}) else out[k] = v end
    end
    if type(over) == 'table' then
        for k, v in pairs(over) do
            if type(v) == 'table' and type(out[k]) == 'table' and #v == 0 and next(out[k]) ~= nil and #out[k] == 0 then
                out[k] = deepMerge(out[k], v)
            else
                out[k] = v
            end
        end
    end
    return out
end

local cfg = deepMerge(DEFAULTS, ServerConfig and ServerConfig.Security)
S.Config = cfg

local function now() return GetGameTimer() end

-- ---------------------------------------------------------------- state
local rate      = {}  -- rate[src][event] = { start = ms, count = n }
local lastOk    = {}  -- lastOk[src][event] = ms of last accepted call (cooldowns)
local inFlight  = {}  -- inFlight[src][event] = true while a handler runs (async double-submit guard)
local risk      = {}  -- risk[src] = { score = n, at = ms, alertedAt = ms }
local onceKeys  = {}  -- onceKeys[key] = expiry ms
local tokens    = {}  -- tokens[src][purpose] = { value = str, exp = ms }
local logGate   = {}  -- logGate[key] = { at = ms, suppressed = n }
local discordQ  = {}
local charResolver = nil

local function bucket(t, src)
    local b = t[src]
    if not b then b = {}; t[src] = b end
    return b
end

-- ---------------------------------------------------------------- validators
local V = {}
S.V = V

local function isFinite(n) return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge end

function V.int(min, max)
    return function(v)
        if not isFinite(v) then return false, 'not a finite number' end
        local i = math.tointeger(v)
        if not i then return false, 'not an integer' end
        if (min and i < min) or (max and i > max) then return false, 'out of range' end
        return true, i
    end
end

function V.number(min, max)
    return function(v)
        if not isFinite(v) then return false, 'not a finite number' end
        if (min and v < min) or (max and v > max) then return false, 'out of range' end
        return true, v
    end
end

-- maxLen is required on purpose: unbounded strings are a spam / memory vector.
function V.string(maxLen, pattern, minLen)
    assert(type(maxLen) == 'number', 'V.string needs a maxLen')
    minLen = minLen or 1
    return function(v)
        if type(v) ~= 'string' then return false, 'not a string' end
        if #v < minLen or #v > maxLen then return false, 'bad length' end
        if v:find('[%z\1-\8\11\12\14-\31\127]') then return false, 'control characters' end
        if pattern and not v:match(pattern) then return false, 'bad format' end
        return true, v
    end
end

function V.enum(list)
    local set = {}
    for _, item in ipairs(list) do set[item] = true end
    return function(v)
        if set[v] then return true, v end
        return false, 'value not allowed'
    end
end

function V.bool()
    return function(v)
        if type(v) == 'boolean' then return true, v end
        return false, 'not a boolean'
    end
end

function V.optional(inner)
    return function(v)
        if v == nil then return true, nil end
        return inner(v)
    end
end

-- coords: vector3/vector4 or {x=,y=,z=}. Only for INPUT shape; never use client coords as proof.
function V.coords(maxAbs)
    maxAbs = maxAbs or 20000.0
    return function(v)
        local t = type(v)
        if t ~= 'vector3' and t ~= 'vector4' and t ~= 'table' then return false, 'not coords' end
        local x, y, z = v.x, v.y, v.z
        if not (isFinite(x) and isFinite(y) and isFinite(z)) then return false, 'bad coords' end
        if math.abs(x) > maxAbs or math.abs(y) > maxAbs or math.abs(z) > maxAbs then return false, 'coords out of range' end
        return true, v
    end
end

-- shape: { key = validator, ... }. Unknown keys are rejected (strict).
function V.table(shape)
    return function(v)
        if type(v) ~= 'table' then return false, 'not a table' end
        for k in pairs(v) do
            if shape[k] == nil then return false, 'unexpected key ' .. tostring(k) end
        end
        local out = {}
        for k, validator in pairs(shape) do
            local ok, val = validator(v[k])
            if not ok then return false, tostring(k) .. ': ' .. tostring(val) end
            out[k] = val
        end
        return true, out
    end
end

function V.array(itemValidator, maxLen)
    assert(type(maxLen) == 'number', 'V.array needs a maxLen')
    return function(v)
        if type(v) ~= 'table' then return false, 'not an array' end
        local n = #v
        if n > maxLen then return false, 'array too long' end
        for k in pairs(v) do
            if math.type(k) ~= 'integer' or k < 1 or k > n then return false, 'not a plain array' end
        end
        local out = {}
        for i = 1, n do
            local ok, val = itemValidator(v[i])
            if not ok then return false, ('[%d]: %s'):format(i, tostring(val)) end
            out[i] = val
        end
        return true, out
    end
end

-- ---------------------------------------------------------------- logging
local function sanitize(text, maxLen)
    text = tostring(text or '')
    text = text:gsub('[%z\1-\31\127]', ' ')
    text = text:gsub('@', '@\u{200B}')          -- defuse @everyone / role / user mentions
    text = text:gsub('`', "'")
    if #text > maxLen then text = text:sub(1, maxLen - 3) .. '...' end
    return text
end

local function identifiersOf(src)
    local out = {}
    local ok, ids = pcall(GetPlayerIdentifiers, src)
    if not ok or type(ids) ~= 'table' then return out end
    for _, id in ipairs(ids) do
        local prefix = tostring(id):match('^([%w_]+):')
        for _, allowed in ipairs(cfg.LogIdentifiers) do
            if prefix == allowed then out[#out + 1] = id break end
        end
    end
    return out
end

local function characterIdOf(src)
    if not charResolver then return nil end
    local ok, id = pcall(charResolver, src)
    if ok then return id end
    return nil
end

local function playerNameOf(src)
    local ok, name = pcall(GetPlayerName, src)
    if ok and name then return name end
    return '?'
end

local function queueDiscord(entry)
    local d = cfg.Discord
    if not d.Enabled or type(d.Webhook) ~= 'string' or d.Webhook == '' then return end
    if #discordQ >= d.MaxQueue then table.remove(discordQ, 1) end
    discordQ[#discordQ + 1] = entry
end

local function writeDatabase(entry)
    local db = cfg.Database
    if not db.Enabled then return end
    if type(db.Table) ~= 'string' or not db.Table:match('^[%w_]+$') then
        print(('^1[%s:security] Database.Table must match ^[%%w_]+$ — DB logging skipped^0'):format(RESOURCE))
        return
    end
    if type(MySQL) ~= 'table' or type(MySQL.insert) ~= 'function' then
        print(('^3[%s:security] Database logging enabled but oxmysql (@oxmysql/lib/MySQL.lua) is not loaded^0'):format(RESOURCE))
        return
    end
    local q = ('INSERT INTO `%s` (resource, kind, severity, src, player_name, identifiers, char_id, event_name, reason, risk, details) VALUES (?,?,?,?,?,?,?,?,?,?,?)'):format(db.Table)
    local ok, err = pcall(MySQL.insert, q, {
        RESOURCE, entry.kind, entry.severity, entry.src, entry.name, table.concat(entry.ids, ','),
        entry.charId and tostring(entry.charId) or nil, entry.event, entry.reason, entry.risk, entry.details,
    })
    if not ok then print(('^1[%s:security] DB log failed: %s^0'):format(RESOURCE, tostring(err))) end
end

-- severity: 'info' | 'warn' | 'alert'
function S.Log(severity, kind, src, info)
    info = info or {}
    local entry = {
        severity = severity, kind = kind, src = src,
        name = src and src > 0 and playerNameOf(src) or 'console',
        ids = src and src > 0 and identifiersOf(src) or {},
        charId = src and src > 0 and characterIdOf(src) or nil,
        event = info.event, reason = info.reason,
        risk = src and risk[src] and math.floor(risk[src].score) or 0,
        details = info.details and sanitize(info.details, 500) or nil,
    }

    local key = ('%s|%s|%s|%s'):format(tostring(src), kind, tostring(entry.event), tostring(entry.reason))
    local gate = logGate[key]
    local t = now()
    if gate and t - gate.at < cfg.ConsoleLogIntervalMs and severity ~= 'alert' then
        gate.suppressed = gate.suppressed + 1
        return entry
    end
    local suppressed = gate and gate.suppressed or 0
    logGate[key] = { at = t, suppressed = 0 }

    if severity ~= 'info' or cfg.Debug then
        local color = severity == 'alert' and '^1' or (severity == 'warn' and '^3' or '^5')
        print(('%s[%s:security] %s %s src=%s name=%s event=%s reason=%s risk=%s%s^0'):format(
            color, RESOURCE, severity:upper(), kind, tostring(src), entry.name, tostring(entry.event),
            tostring(entry.reason), tostring(entry.risk), suppressed > 0 and (' (+' .. suppressed .. ' suppressed)') or ''))
    end

    if severity == 'alert' or kind == 'honeypot' then queueDiscord(entry) end
    if severity ~= 'info' then writeDatabase(entry) end
    return entry
end

-- ---------------------------------------------------------------- risk scoring
local function decayed(src)
    local r = risk[src]
    local t = now()
    if not r then r = { score = 0, at = t, alertedAt = nil }; risk[src] = r return r end
    local minutes = (t - r.at) / 60000
    if minutes > 0 then
        r.score = math.max(0, r.score - minutes * cfg.RiskDecayPerMinute)
        r.at = t
    end
    return r
end

function S.GetRisk(src)
    if not risk[src] then return 0 end
    return decayed(src).score
end

-- Records a rejected / suspicious request. Never grants or removes anything.
function S.Flag(src, kind, info)
    info = info or {}
    if type(src) ~= 'number' or src <= 0 then return end
    local r = decayed(src)
    r.score = r.score + (cfg.Weights[kind] or 5)
    local t = now()
    local severity = 'warn'
    if r.score >= cfg.AlertThreshold and (not r.alertedAt or t - r.alertedAt >= cfg.AlertCooldownMs) then
        r.alertedAt = t
        severity = 'alert'
    end
    S.Log(severity, kind, src, info)
    if cfg.KickThreshold > 0 and r.score >= cfg.KickThreshold then
        S.Log('alert', 'auto_kick', src, { event = info.event, reason = 'risk >= KickThreshold' })
        DropPlayer(tostring(src), cfg.KickMessage)
    end
end

-- ---------------------------------------------------------------- primitives
local function isConnectedPlayer(src)
    local id = type(src) == 'number' and math.tointeger(src)
    if not id or id <= 0 then return false end
    local ok, name = pcall(GetPlayerName, id)
    return ok and name ~= nil
end

function S.IsConsole(src) return src == 0 end

function S.HasAce(src, ace)
    if src == 0 then return true end
    local ok, allowed = pcall(IsPlayerAceAllowed, tostring(src), ace)
    return ok and allowed == true
end

-- Server-side distance check (needs OneSync for remote player peds). Fails closed.
function S.IsNear(src, coords, maxDistance)
    if not coords or not isFinite(maxDistance) then return false end
    local ok, ped = pcall(GetPlayerPed, src)
    if not ok or not ped or ped == 0 then return false end
    local okC, pos = pcall(GetEntityCoords, ped)
    if not okC or not pos then return false end
    local dx, dy, dz = pos.x - coords.x, pos.y - coords.y, pos.z - coords.z
    return (dx * dx + dy * dy + dz * dz) <= maxDistance * maxDistance
end

-- One-time keys (purchase ids, payouts, job completions). Returns true only for the first claim.
function S.ClaimOnce(key, ttlMs)
    key = tostring(key)
    local t = now()
    local exp = onceKeys[key]
    if exp and exp > t then return false end
    onceKeys[key] = t + (ttlMs or 600000)
    return true
end

function S.ReleaseOnce(key) onceKeys[tostring(key)] = nil end

local tokenCounter = 0
-- Server-issued, single-use token bound to one player + purpose (e.g. start job -> finish job).
function S.IssueToken(src, purpose, ttlMs)
    tokenCounter = tokenCounter + 1
    local value = ('%x%x%x'):format(math.random(0, 0x7fffffff), tokenCounter, math.floor(now()) & 0xffffffff)
    bucket(tokens, src)[purpose] = { value = value, exp = now() + (ttlMs or 300000) }
    return value
end

function S.ConsumeToken(src, purpose, value)
    local b = tokens[src]
    local tk = b and b[purpose]
    if not tk then return false end
    b[purpose] = nil                       -- single use, even on mismatch
    return type(value) == 'string' and tk.value == value and tk.exp >= now()
end

function S.SetCharacterResolver(fn)
    assert(type(fn) == 'function', 'SetCharacterResolver needs a function(src) -> charId|nil')
    charResolver = fn
end

-- ---------------------------------------------------------------- the gate
-- opts:
--   rateLimit  = { max = n, window = ms } | false     (default cfg.DefaultRateLimit)
--   cooldown   = ms between ACCEPTED calls
--   schema     = { validator, validator, ... }         positional args; extra args rejected
--   ace        = 'group.admin'                         IsPlayerAceAllowed
--   permission = function(src, args) -> bool[, reason] framework job/gang/rank checks
--   near       = function(src, args) -> coords, maxDistance   server-side position check
--   validate   = function(src, args) -> bool[, reason] state / ownership checks
--   exclusive  = false to allow concurrent runs of the same event for one player (default true)
-- returns true, normalizedArgs  |  false, reason
function S.Check(src, eventName, opts, args)
    opts = opts or {}
    args = args or { n = 0 }
    if not cfg.Enabled then return true, args end

    if not isConnectedPlayer(src) then return false, 'invalid source' end

    if opts.exclusive ~= false and inFlight[src] and inFlight[src][eventName] then
        S.Flag(src, 'busy', { event = eventName, reason = 'request already in progress' })
        return false, 'busy'
    end

    local rl = opts.rateLimit
    if rl == nil then rl = cfg.DefaultRateLimit end
    if rl then
        local t = now()
        local b = bucket(rate, src)
        local w = b[eventName]
        if not w or t - w.start >= rl.window then
            w = { start = t, count = 0 }
            b[eventName] = w
        end
        w.count = w.count + 1
        if w.count > rl.max then
            S.Flag(src, 'rate_limit', { event = eventName, reason = 'too many calls',
                details = ('%d calls in %d ms (max %d)'):format(w.count, rl.window, rl.max) })
            return false, 'rate_limit'
        end
    end

    if opts.cooldown then
        local last = lastOk[src] and lastOk[src][eventName]
        if last and now() - last < opts.cooldown then
            S.Flag(src, 'cooldown', { event = eventName, reason = 'cooldown' })
            return false, 'cooldown'
        end
    end

    local normalized = { n = args.n or #args }
    if opts.schema then
        if normalized.n > #opts.schema then
            S.Flag(src, 'invalid_payload', { event = eventName, reason = 'too many arguments' })
            return false, 'invalid_payload'
        end
        for i, validator in ipairs(opts.schema) do
            local ok, value = validator(args[i])
            if not ok then
                S.Flag(src, 'invalid_payload', { event = eventName, reason = ('arg %d: %s'):format(i, tostring(value)) })
                return false, 'invalid_payload'
            end
            normalized[i] = value
        end
        normalized.n = #opts.schema
    else
        for i = 1, normalized.n do normalized[i] = args[i] end
    end

    if opts.ace and not S.HasAce(src, opts.ace) then
        S.Flag(src, 'permission', { event = eventName, reason = 'missing ace ' .. opts.ace })
        return false, 'permission'
    end

    local function runCheck(fn, kind)
        local ok, res, reason = pcall(fn, src, normalized)
        if not ok then
            S.Log('warn', 'error', src, { event = eventName, reason = kind .. ' check errored', details = res })
            return false, kind
        end
        if res ~= true then
            S.Flag(src, kind, { event = eventName, reason = reason or (kind .. ' check failed') })
            return false, kind
        end
        return true
    end

    if opts.permission then
        local ok, why = runCheck(opts.permission, 'permission')
        if not ok then return false, why end
    end

    if opts.near then
        local okN, coords, maxDistance = pcall(opts.near, src, normalized)
        if not okN or not coords or not S.IsNear(src, coords, maxDistance) then
            S.Flag(src, 'distance', { event = eventName, reason = 'too far or position unavailable' })
            return false, 'distance'
        end
    end

    if opts.validate then
        local ok, why = runCheck(opts.validate, 'state')
        if not ok then return false, why end
    end

    bucket(lastOk, src)[eventName] = now()
    return true, normalized
end

-- Network event that goes through the gate. Handler gets (src, arg1, arg2, ...).
-- Errors inside the handler are logged with a traceback; the in-flight lock is always released.
function S.RegisterProtectedEvent(eventName, opts, handler)
    assert(type(eventName) == 'string', 'event name must be a string')
    assert(type(handler) == 'function', 'handler must be a function')
    opts = opts or {}
    RegisterNetEvent(eventName, function(...)
        local src = source                     -- capture before any yield
        local ok, args = S.Check(src, eventName, opts, table.pack(...))
        if not ok then return end
        local exclusive = opts.exclusive ~= false
        if exclusive then bucket(inFlight, src)[eventName] = true end
        local okRun, err = xpcall(handler, debug.traceback, src, table.unpack(args, 1, args.n))
        if exclusive and inFlight[src] then inFlight[src][eventName] = nil end
        if not okRun then
            S.Log('warn', 'error', src, { event = eventName, reason = 'handler error', details = err })
            print(('^1[%s:security] handler error in %s: %s^0'):format(RESOURCE, eventName, tostring(err)))
        end
    end)
end

-- Decoy network event: records telemetry only. Never put business logic here.
function S.RegisterHoneypot(eventName)
    assert(type(eventName) == 'string', 'event name must be a string')
    RegisterNetEvent(eventName, function(...)
        local src = source
        S.Flag(src, 'honeypot', {
            event = eventName,
            reason = 'Honeypot triggered - suspicious, not conclusive proof',
            details = ('argc=%d'):format(select('#', ...)),
        })
    end)
end

-- Command with server-side permission checks. opts: consoleOnly, ace, rateLimit.
function S.RegisterCommand(name, opts, handler)
    opts = opts or {}
    RegisterCommand(name, function(src, cmdArgs, raw)
        if opts.consoleOnly and src ~= 0 then
            S.Flag(src, 'permission', { event = 'command:' .. name, reason = 'console-only command' })
            return
        end
        if src ~= 0 then
            if opts.ace and not S.HasAce(src, opts.ace) then
                S.Flag(src, 'permission', { event = 'command:' .. name, reason = 'missing ace ' .. opts.ace })
                return
            end
            local ok = S.Check(src, 'command:' .. name, { rateLimit = opts.rateLimit, exclusive = false }, { n = 0 })
            if not ok then return end
        end
        local okRun, err = xpcall(handler, debug.traceback, src, cmdArgs, raw)
        if not okRun then print(('^1[%s:security] command %s error: %s^0'):format(RESOURCE, name, tostring(err))) end
    end, false)
end

-- ---------------------------------------------------------------- housekeeping
AddEventHandler('playerDropped', function()
    local src = source
    rate[src], lastOk[src], inFlight[src], risk[src], tokens[src] = nil, nil, nil, nil, nil
end)

local function flushDiscord()
    local d = cfg.Discord
    if #discordQ == 0 or not d.Enabled or d.Webhook == '' then return end
    local embeds = {}
    while #discordQ > 0 and #embeds < 10 do
        local e = table.remove(discordQ, 1)
        local fields = {
            { name = 'Player', value = sanitize(('%s (id %s)'):format(e.name, tostring(e.src)), 200), inline = true },
            { name = 'Risk', value = tostring(e.risk), inline = true },
            { name = 'Event', value = sanitize(e.event or '-', 200), inline = false },
            { name = 'Reason', value = sanitize(e.reason or '-', 500), inline = false },
        }
        if #e.ids > 0 then fields[#fields + 1] = { name = 'Identifiers', value = sanitize(table.concat(e.ids, '\n'), 1000), inline = false } end
        if e.charId then fields[#fields + 1] = { name = 'Character', value = sanitize(e.charId, 100), inline = true } end
        embeds[#embeds + 1] = {
            title = sanitize(('[%s] %s — %s'):format(RESOURCE, e.severity:upper(), e.kind), 250),
            description = e.kind == 'honeypot' and 'Honeypot triggered — suspicious, not conclusive proof. Review before acting.' or 'Rejected request — review before acting.',
            color = e.severity == 'alert' and 15158332 or 15105570,
            fields = fields,
        }
    end
    local body = json.encode({ username = sanitize(d.Username, 80), embeds = embeds })
    PerformHttpRequest(d.Webhook, function(status)
        if status < 200 or status >= 300 then
            print(('^3[%s:security] Discord webhook returned HTTP %s (URL not printed)^0'):format(RESOURCE, tostring(status)))
        end
    end, 'POST', body, { ['Content-Type'] = 'application/json' })
end

CreateThread(function()
    local sweepAt = now()
    while true do
        Wait(math.max(500, tonumber(cfg.Discord.MinIntervalMs) or 2000))
        flushDiscord()
        local t = now()
        if t - sweepAt >= 60000 then
            sweepAt = t
            for k, exp in pairs(onceKeys) do if exp <= t then onceKeys[k] = nil end end
            for k, g in pairs(logGate) do if t - g.at > 60000 then logGate[k] = nil end end
            for src, b in pairs(tokens) do
                for p, tk in pairs(b) do if tk.exp < t then b[p] = nil end end
                if next(b) == nil then tokens[src] = nil end
            end
        end
    end
end)

if cfg.Discord.Enabled and (type(cfg.Discord.Webhook) ~= 'string' or cfg.Discord.Webhook == '') then
    print(('^3[%s:security] Discord logging enabled but no webhook set in config/server.lua^0'):format(RESOURCE))
end
