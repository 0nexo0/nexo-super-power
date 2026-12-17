local price = 50
RegisterCommand('buy', function()
    TriggerServerEvent('bad_res:server:buy', 'bread', price)
end)
CreateThread(function()
    while true do
        Wait(0)
        local h = GetHashKey('p_bread')
        TriggerServerEvent('bad_res:server:ping')
    end
end)
CreateThread(function()
    while true do
        local x = 1
    end
end)
