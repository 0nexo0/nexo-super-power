-- config/server.lua — SERVER ONLY. List this file ONLY under server_scripts in fxmanifest.lua.
-- Never put it in shared_scripts, client_scripts or files {}. Never commit real secrets:
-- read them from a convar set in a git-ignored cfg (e.g. `set myres_webhook "https://..."`).

ServerConfig = ServerConfig or {}

ServerConfig.Security = {
    Enabled = true,
    Debug = false,

    DefaultRateLimit = { max = 10, window = 10000 },   -- per player, per event
    RiskDecayPerMinute = 5,
    AlertThreshold = 50,
    KickThreshold = 0,            -- 0 = never kick automatically. Only raise this under an explicit server policy.

    -- 'ip' is deliberately not listed: IPs are sensitive personal data.
    LogIdentifiers = { 'license', 'license2', 'discord', 'steam', 'fivem' },

    Discord = {
        Enabled = false,
        Webhook = GetConvar('REPLACE_resource_security_webhook', ''),  -- convar name: rename per resource
        Username = 'Server Security',
        MinIntervalMs = 2000,
        MaxQueue = 50,
    },

    Database = {
        Enabled = false,          -- needs oxmysql + the migration in sql/security_logs.sql (apply manually)
        Table = 'security_logs',
    },
}
