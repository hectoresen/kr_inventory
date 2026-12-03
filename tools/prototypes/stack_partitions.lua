-- Experimental pure model for stack partitions. NOT loaded by open77.lua.
-- The existing aggregate quantity remains authoritative until a full server migration.
-- A partition is { id = stable stack id, count = positive integer }; IDs are supplied by the caller.
local Partitions = {}

local function integer(value)
    return type(value) == 'number' and math.tointeger(value) or nil
end

function Partitions.validate(parts, expected)
    if type(parts) ~= 'table' or not integer(expected) or expected < 0 then return false end
    local seen, sum = {}, 0
    for i, part in ipairs(parts) do
        if type(part) ~= 'table' or type(part.id) ~= 'string' or #part.id < 1 or #part.id > 64
            or seen[part.id] or not integer(part.count) or part.count <= 0
            or part.count > expected - sum then return false end
        seen[part.id], sum = true, sum + part.count
    end
    for k in pairs(parts) do
        if not integer(k) or k < 1 or k > #parts then return false end
    end
    return sum == expected
end

local function copy(parts)
    local out = {}
    for i, p in ipairs(parts) do out[i] = { id = p.id, count = p.count } end
    return out
end

local function find(parts, id)
    for i, p in ipairs(parts) do if p.id == id then return i end end
end

-- A split consumes one additional slot. It never changes the aggregate count.
function Partitions.split(parts, expected, source, newId, count, freeSlots)
    if not Partitions.validate(parts, expected) then return nil, 'invalid_partitions' end
    if not integer(freeSlots) or freeSlots < 1 then return nil, 'no_slot' end
    local index = find(parts, source)
    if not index then return nil, 'not_found' end
    if type(newId) ~= 'string' or #newId == 0 or #newId > 64 or find(parts, newId) then return nil, 'invalid_id' end
    if not integer(count) or count < 1 or count >= parts[index].count then return nil, 'invalid_amount' end
    local out = copy(parts)
    out[index].count = out[index].count - count
    out[#out + 1] = { id = newId, count = count }
    return out
end

-- Both inputs must be partitions of the SAME non-unique item, checked by the caller.
-- Full merge frees a slot; partial merge preserves both IDs.
function Partitions.merge(parts, expected, source, target, count)
    if not Partitions.validate(parts, expected) then return nil, 'invalid_partitions' end
    local a, b = find(parts, source), find(parts, target)
    if not a or not b or a == b then return nil, 'invalid_target' end
    if not integer(count) or count < 1 or count > parts[a].count then return nil, 'invalid_amount' end
    local out = copy(parts)
    out[a].count = out[a].count - count
    out[b].count = out[b].count + count
    if out[a].count == 0 then table.remove(out, a) end
    return out
end

return Partitions
