-- Offline unit tests for templates/security/server/security.lua using mocked CFX functions.
-- Run: lua5.4 tests/security_module_test.lua <plugin_root>
local root = arg[1] or '.'

-- ------------------------------------------------------------ CFX mocks
local clock = 1000
local handlers, commands, http, dropped, prints = {}, {}, {}, {}, {}
local players = { [1] = 'Alice', [2] = 'Bob' }
local aces = { ['2'] = { ['group.admin'] = true } }
local pedPos = { [1] = { x = 0.0, y = 0.0, z = 0.0 }, [2] = { x = 100.0, y = 0.0, z = 0.0 } }
local threads = {}

function GetCurrentResourceName() return 'testres' end
function GetGameTimer() return clock end
function GetPlayerName(src) return players[src] end
function GetPlayerIdentifiers(src) return { 'license:abc' .. src, 'ip:1.2.3.4', 'discord:99' } end
function IsPlayerAceAllowed(src, ace) return aces[tostring(src)] and aces[tostring(src)][ace] or false end
function GetPlayerPed(src) return pedPos[src] and src or 0 end
function GetEntityCoords(ped) return pedPos[ped] end
function DropPlayer(src, msg) dropped[#dropped + 1] = { src = src, msg = msg } end
function PerformHttpRequest(url, cb, method, body, headers) http[#http + 1] = { url = url, body = body }; cb(204) end
function RegisterNetEvent(name, fn) handlers[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
function RegisterCommand(name, fn, restricted) commands[name] = fn end
function CreateThread(fn) threads[#threads + 1] = fn end
local waitCalls = 0
function Wait() waitCalls = waitCalls + 1; if waitCalls > 1 then error('stop-loop') end end
json = { encode = function(t) return 'json' end }
local realPrint = print
print = function(s) prints[#prints + 1] = s end

local function fire(name, src, ...)
    source = src
    return handlers[name](...)
end

ServerConfig = { Security = {
    DefaultRateLimit = { max = 3, window = 1000 },
    AlertThreshold = 30,
    Weights = { honeypot = 40 },
    Discord = { Enabled = true, Webhook = 'https://example.invalid/hook' },
} }

dofile(root .. '/templates/security/server/security.lua')
local S = NXSecurity

-- ------------------------------------------------------------ tiny test runner
local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1; realPrint('FAIL ' .. name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' expected ' .. tostring(b) .. ' got ' .. tostring(a), 2) end end

-- ------------------------------------------------------------ tests
test('config merge keeps defaults and overrides', function()
    eq(S.Config.DefaultRateLimit.max, 3)
    eq(S.Config.Weights.honeypot, 40)
    eq(S.Config.Weights.permission, 15, 'default weight kept')
    eq(S.Config.KickThreshold, 0)
    eq(#S.Config.LogIdentifiers, 5)
end)

test('validators', function()
    local V = S.V
    eq(select(1, V.int(1, 10)(5)), true)
    eq(select(2, V.int(1, 10)(5.0)), 5, 'float with integral value normalised')
    eq(math.type(select(2, V.int(1, 10)(5.0))), 'integer')
    eq(V.int(1, 10)(0/0), false, 'NaN')
    eq(V.int(1, 10)(math.huge), false, 'inf')
    eq(V.int(1, 10)(11), false, 'range')
    eq(V.int(1, 10)(2.5), false, 'fraction')
    eq(V.int(1, 10)('5'), false, 'string')
    eq(V.string(5)('abc'), true)
    eq(V.string(5)('abcdef'), false)
    eq(V.string(5)(''), false)
    eq(V.string(5, nil, 0)(''), true)
    eq(V.string(10)('a\0b'), false, 'control chars')
    eq(V.string(10, '^%x+$')('zz'), false)
    eq(V.enum({ 'a', 'b' })('b'), true)
    eq(V.enum({ 'a', 'b' })('c'), false)
    eq(V.optional(V.int(1, 2))(nil), true)
    eq(V.table({ a = V.int(1, 5) })({ a = 2 }), true)
    eq(V.table({ a = V.int(1, 5) })({ a = 2, b = 1 }), false, 'unexpected key')
    eq(V.array(V.int(1, 5), 3)({ 1, 2, 3 }), true)
    eq(V.array(V.int(1, 5), 2)({ 1, 2, 3 }), false, 'too long')
    eq(V.array(V.int(1, 5), 5)({ 1, 2, x = 3 }), false, 'not plain')
    eq(V.coords()({ x = 1.0, y = 2.0, z = 3.0 }), true)
    eq(V.coords()({ x = 1.0, y = 0/0, z = 3.0 }), false)
    eq(V.coords(100)({ x = 1000.0, y = 0.0, z = 0.0 }), false)
    eq(V.bool()(true), true)
    eq(V.bool()(1), false)
end)

test('protected event: valid call runs handler with normalised args', function()
    local got
    S.RegisterProtectedEvent('t:buy', { schema = { S.V.enum({ 'bread' }), S.V.int(1, 10) } }, function(src, item, qty)
        got = { src = src, item = item, qty = qty }
    end)
    fire('t:buy', 1, 'bread', 3.0)
    eq(got.src, 1); eq(got.item, 'bread'); eq(got.qty, 3); eq(math.type(got.qty), 'integer')
end)

test('protected event: bad payload / extra args / unknown source rejected', function()
    local calls = 0
    S.RegisterProtectedEvent('t:pay', { schema = { S.V.int(1, 100) }, rateLimit = false }, function() calls = calls + 1 end)
    fire('t:pay', 1, -5)
    fire('t:pay', 1, 5, 'extra')
    fire('t:pay', 99, 5)          -- not a connected player
    fire('t:pay', 0, 5)           -- console is not a valid net source
    eq(calls, 0)
    fire('t:pay', 1, 5)
    eq(calls, 1)
end)

test('rate limit per player per event, resets after window', function()
    local calls = 0
    S.RegisterProtectedEvent('t:spam', {}, function() calls = calls + 1 end)
    for _ = 1, 5 do fire('t:spam', 2) end
    eq(calls, 3, 'max 3 per window')
    fire('t:spam', 1)
    eq(calls, 4, 'other player unaffected')
    clock = clock + 1001
    fire('t:spam', 2)
    eq(calls, 5, 'window reset')
end)

test('cooldown counts only accepted calls', function()
    local calls = 0
    S.RegisterProtectedEvent('t:cd', { cooldown = 500, rateLimit = false }, function() calls = calls + 1 end)
    fire('t:cd', 1); fire('t:cd', 1)
    eq(calls, 1)
    clock = clock + 501
    fire('t:cd', 1)
    eq(calls, 2)
end)

test('ace, permission, near and validate checks', function()
    local calls = 0
    S.RegisterProtectedEvent('t:admin', { ace = 'group.admin', rateLimit = false }, function() calls = calls + 1 end)
    fire('t:admin', 1); eq(calls, 0)
    fire('t:admin', 2); eq(calls, 1)

    S.RegisterProtectedEvent('t:perm', { rateLimit = false, permission = function(src) return src == 1, 'not police' end }, function() calls = calls + 1 end)
    fire('t:perm', 2); eq(calls, 1)
    fire('t:perm', 1); eq(calls, 2)

    S.RegisterProtectedEvent('t:near', { rateLimit = false, near = function() return { x = 0.0, y = 0.0, z = 0.0 }, 5.0 end }, function() calls = calls + 1 end)
    fire('t:near', 2); eq(calls, 2, 'player 2 is 100m away')
    fire('t:near', 1); eq(calls, 3)

    S.RegisterProtectedEvent('t:val', { rateLimit = false, validate = function() error('boom') end }, function() calls = calls + 1 end)
    fire('t:val', 1); eq(calls, 3, 'erroring validate fails closed')
end)

test('handler error is caught and in-flight lock released', function()
    local n = 0
    S.RegisterProtectedEvent('t:err', { rateLimit = false }, function() n = n + 1; error('handler boom') end)
    fire('t:err', 1); fire('t:err', 1)
    eq(n, 2, 'second call not blocked as busy')
end)

test('exclusive lock blocks concurrent double submit', function()
    local co_handler
    local n = 0
    S.RegisterProtectedEvent('t:async', { rateLimit = false }, function(src)
        n = n + 1
        coroutine.yield()       -- simulates MySQL.await / Wait inside the handler
    end)
    local co = coroutine.create(function() fire('t:async', 1) end)
    coroutine.resume(co)        -- first call is now suspended inside the handler
    fire('t:async', 1)          -- second call while first in flight
    eq(n, 1, 'second call rejected while first in flight')
    coroutine.resume(co)        -- finish first
    fire('t:async', 1)
    eq(n, 2, 'allowed again after completion')
end)

test('ClaimOnce and tokens', function()
    eq(S.ClaimOnce('tx1', 1000), true)
    eq(S.ClaimOnce('tx1', 1000), false)
    clock = clock + 1001
    eq(S.ClaimOnce('tx1', 1000), true, 'expired key can be claimed again')
    local tk = S.IssueToken(1, 'job', 1000)
    eq(S.ConsumeToken(2, 'job', tk), false, 'other player')
    eq(S.ConsumeToken(1, 'job', 'wrong'), false, 'wrong value')
    eq(S.ConsumeToken(1, 'job', tk), false, 'token burnt by the wrong attempt')
    tk = S.IssueToken(1, 'job', 1000)
    eq(S.ConsumeToken(1, 'job', tk), true)
    eq(S.ConsumeToken(1, 'job', tk), false, 'single use')
    tk = S.IssueToken(1, 'job', 10)
    clock = clock + 11
    eq(S.ConsumeToken(1, 'job', tk), false, 'expired')
end)

test('honeypot flags, queues discord, never kicks with KickThreshold=0', function()
    S.RegisterHoneypot('t:honey')
    local before = S.GetRisk(1)
    fire('t:honey', 1, 'x', 'y')
    eq(S.GetRisk(1) >= before + 40, true, 'risk increased')
    eq(#dropped, 0, 'no automatic kick')
    waitCalls = 0
    pcall(threads[1])            -- one loop iteration: the 2nd Wait() raises 'stop-loop'
end)

test('discord flush sends sanitised json and never prints webhook url', function()
    eq(#http >= 1, true, 'webhook called')
    for _, line in ipairs(prints) do
        if tostring(line):find('example.invalid', 1, true) then error('webhook URL printed') end
    end
end)

test('ip identifiers are not logged by default', function()
    local e = S.Log('warn', 'test', 1, { event = 'x', reason = 'y' })
    for _, id in ipairs(e.ids) do if id:find('^ip:') then error('ip logged') end end
    eq(#e.ids, 2)
end)

test('log flood control suppresses repeats', function()
    local n0 = #prints
    for _ = 1, 20 do S.Log('warn', 'flood', 1, { event = 'e', reason = 'r' }) end
    eq(#prints - n0, 1)
end)

test('risk decays over time', function()
    local r = S.GetRisk(1)
    clock = clock + 60000 * 100
    eq(S.GetRisk(1), 0)
    eq(r > 0, true)
end)

test('console-only command rejects players', function()
    local ran = 0
    S.RegisterCommand('t_cmd', { consoleOnly = true }, function() ran = ran + 1 end)
    commands['t_cmd'](1, {}, '')
    eq(ran, 0)
    commands['t_cmd'](0, {}, '')
    eq(ran, 1)
end)

test('playerDropped clears state', function()
    S.IssueToken(1, 'p', 1000)
    fire('playerDropped', 1)
    eq(S.GetRisk(1), 0)
end)

test('auto kick only when KickThreshold > 0', function()
    S.Config.KickThreshold = 10
    S.Flag(2, 'honeypot', { event = 'x', reason = 'y' })
    eq(#dropped, 1)
    S.Config.KickThreshold = 0
end)

realPrint(('security module tests: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
