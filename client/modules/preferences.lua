-- Local preferences only: never used for server actions or inventory authority.
local Prefs = {}
local memory, warned = {}, false

local function warn(reason)
    if warned then return end
    warned = true
    print('[KR Inventory] local preference storage unavailable: ' .. tostring(reason))
end

function Prefs.read(key)
    if not key then return {} end
    if memory[key] then return memory[key] end
    local ok, value, why = pcall(function() return Open77.kvp.get(key) end)
    if not ok or (value == nil and why ~= nil) then warn(ok and why or value) end
    if ok and type(value) == 'string' then
        local decoded, data = pcall(Open77.json.decode, value)
        if decoded and type(data) == 'table' then
            memory[key] = data
            return data
        end
    end
    return {}
end

function Prefs.write(key, data)
    if not key then return end
    memory[key] = data
    local ok, accepted, why = pcall(function()
        local encoded = Open77.json.encode(data)
        return Open77.kvp.set(key, encoded)
    end)
    if not ok or accepted ~= true then warn(ok and why or accepted) end
end

return Prefs
