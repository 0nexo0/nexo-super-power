NXSecurity.RegisterProtectedEvent('good_res:server:buy', {
    schema = { NXSecurity.V.enum({ 'bread' }), NXSecurity.V.int(1, 10) },
    near = function() return Config.ShopCoords, 5.0 end,
}, function(src, item, qty)
    exports.vorp_inventory:addItem(src, item, qty)
end)
NXSecurity.RegisterHoneypot('good_res:server:adminGive')
NXSecurity.RegisterCommand('good_deliver', { consoleOnly = true }, function(src, args)
    exports.vorp_inventory:addItem(tonumber(args[1]), 'bread', 1)
end)
