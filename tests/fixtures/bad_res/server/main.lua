local Core = exports.vorp_core:GetCore()
RegisterNetEvent('bad_res:server:buy', function(item, amount)
    local _source = source
    local user = Core.getUser(_source)
    local character = user.getUsedCharacter
    character.removeCurrency(0, amount)
    exports.vorp_inventory:addItem(_source, item, 1)
    MySQL.update('UPDATE characters SET money = money - ' .. amount .. ' WHERE id = ?', { 1 })
end)
RegisterNetEvent('bad_res:server:reward', function(qty)
    local n = tonumber(qty)
    if n > 0 and n < 5 then
        exports.vorp_inventory:addItem(source, 'gold', n)  -- nx-ignore SEC010: test suppression
    end
    Wait(100)
    print(source)
    MySQL.insert('INSERT INTO logs (v) VALUES (?)', { qty })
end)
RegisterNetEvent('bad_res:server:internal', function() end)
AddEventHandler('bad_res:server:giveTo', function(targetId) TriggerClientEvent('x', targetId) end)
RegisterNetEvent('bad_res:server:giveTo')
CreateThread(function() TriggerEvent('bad_res:server:internal') end)
RegisterCommand('givemoney', function(src, args)
    local user = Core.getUser(tonumber(args[1]))
    user.getUsedCharacter.addCurrency(0, tonumber(args[2]))
end)
RegisterCommand('tebexgive', function(src, args)
    if src ~= 0 then return end
    exports.vorp_inventory:addItem(tonumber(args[1]), 'horse', 1)
end)
local q = MySQL.query.await(("SELECT * FROM %s WHERE x = ?"):format('users'), { 1 })
local s = [[ a long
string with RegisterNetEvent('fake', function(amount) addCurrency(amount) end) ]]
CreateThread(function()
    while true do
        Wait(0)
    end
end)
