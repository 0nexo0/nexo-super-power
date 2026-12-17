CreateThread(function()
    while true do
        local sleep = 1000
        if #(GetEntityCoords(PlayerPedId()) - Config.ShopCoords) < 10.0 then sleep = 0 end
        Wait(sleep)
    end
end)
RegisterCommand('shop', function() TriggerServerEvent('good_res:server:buy', 'bread', 1) end)
