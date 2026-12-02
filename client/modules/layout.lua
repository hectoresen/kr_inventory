-- Pure presentation layout. A slot is not an authoritative inventory location.
local Layout = {}

local function valid_slot(value, capacity)
    local n = type(value) == 'number' and math.tointeger(value)
    return n and n >= 1 and n <= capacity and n or nil
end

function Layout.reconcile(rows, saved, capacity)
    local slots, positions = {}, {}
    saved = type(saved) == 'table' and saved or {}
    for _, row in ipairs(rows) do
        local slot = valid_slot(saved[row.key], capacity)
        if slot and not slots[slot] then
            slots[slot], positions[row.key] = row, slot
        end
    end
    local next_slot = 1
    for _, row in ipairs(rows) do
        if not positions[row.key] then
            while next_slot <= capacity and slots[next_slot] do next_slot = next_slot + 1 end
            if next_slot <= capacity then
                slots[next_slot], positions[row.key] = row, next_slot
            end
        end
    end
    return slots, positions
end

function Layout.same(a, b)
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end

function Layout.move(rows, saved, capacity, key, destination)
    destination = valid_slot(destination, capacity)
    if not destination then return nil end
    local slots, positions = Layout.reconcile(rows, saved, capacity)
    local origin = positions[key]
    if not origin or origin == destination then return nil end
    local other = slots[destination]
    positions[key] = destination
    if other then positions[other.key] = origin end
    return positions
end

function Layout.sort(rows, mode)
    if mode ~= 'name' and mode ~= 'weight' then return nil end
    local ordered = {}
    for i, row in ipairs(rows) do ordered[i] = row end
    table.sort(ordered, function(a, b)
        if mode == 'weight' then
            local aw, bw = tonumber(a.weight_g) or 0, tonumber(b.weight_g) or 0
            if aw ~= bw then return aw > bw end
        end
        local an, bn = tostring(a.label):lower(), tostring(b.label):lower()
        if an ~= bn then return an < bn end
        return a.key < b.key
    end)
    local positions = {}
    for i, row in ipairs(ordered) do positions[row.key] = i end
    return positions
end

return Layout
