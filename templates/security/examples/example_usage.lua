-- Example only — shows how a handler uses NXSecurity. Do NOT copy framework calls from here:
-- every VORP / RSG call must be verified for the installed version (see vorp-patterns.md / rsg-patterns.md)
-- and written with a source tag, or left as TODO(verify).

-- 1) Client sends only intent: which shop item and how many. Price comes from server config.
NXSecurity.RegisterProtectedEvent('myres:server:buyItem', {
    rateLimit = { max = 5, window = 10000 },
    cooldown = 1000,
    schema = {
        NXSecurity.V.enum({ 'bread', 'water' }),        -- item key must exist in server config
        NXSecurity.V.int(1, 10),                        -- quantity
    },
    near = function(src, args)
        return Config.ShopCoords, 5.0                    -- public shop coords from config/shared.lua
    end,
}, function(src, itemKey, quantity)
    local price = ServerConfig.Prices[itemKey] * quantity  -- never trust a client price
    -- TODO(verify): remove money with the installed framework API and CHECK its return value
    -- TODO(verify): add the item; if that fails, refund — never leave a partial mutation
end)

-- 2) Server-issued token for a two-step flow (start -> finish), so "finish" can't be replayed or skipped.
NXSecurity.RegisterProtectedEvent('myres:server:startJob', { cooldown = 5000 }, function(src)
    local token = NXSecurity.IssueToken(src, 'job', 10 * 60 * 1000)
    TriggerClientEvent('myres:client:jobStarted', src, token)
end)

NXSecurity.RegisterProtectedEvent('myres:server:finishJob', {
    schema = { NXSecurity.V.string(64, '^%x+$') },
    validate = function(src, args)
        return NXSecurity.ConsumeToken(src, 'job', args[1]), 'no active job / token mismatch'
    end,
}, function(src)
    local reward = ServerConfig.JobReward                -- server-side value
    -- TODO(verify): pay `reward` with the installed framework API
end)

-- 3) Honeypot: nothing in the resource may ever trigger this. Telemetry only.
NXSecurity.RegisterHoneypot('myres:server:adminGiveMoney')

-- 4) Console-only command (e.g. Tebex delivery).
NXSecurity.RegisterCommand('myres_deliver', { consoleOnly = true }, function(src, args)
    local tx = args[2]
    if not NXSecurity.ClaimOnce('tebex:' .. tostring(tx), 7 * 24 * 3600 * 1000) then return end
    -- in-memory claim stops quick resends; also store tx in the DB with a UNIQUE key for restarts
end)
