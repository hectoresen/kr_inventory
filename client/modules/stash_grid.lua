-- Experimental NativeUI stash view. Only server snapshots change the displayed quantities.
local Locale = assert(require('client.modules.locale'))
local StashGrid = {}
local doc, session, nextToken = nil, nil, 0
local LIMIT = 200

local function cells(rows, prefix)
    local result, lookup = {}, {}
    for i = 1, LIMIT do
        local row = rows[i]
        local key = row and (prefix .. row.key) or ''
        result[i] = { key = key, label = row and row.label or '', count = row and tostring(row.count) or '',
            detail = row and row.detail or '', visible = row ~= nil }
        if row then lookup[key] = row end
    end
    return result, lookup
end

local function max_amount(row)
    if not row then return 1 end
    if row.instance then return 1 end
    return math.max(1, math.min(1000000, math.tointeger(tonumber(row.count)) or 1))
end

local function render()
    if not session then return end
    local s = session
    local row = s.lookup[s.selected]
    local max = max_amount(row)
    s.quantity = math.max(1, math.min(max, s.quantity))
    doc:merge('stash', {
        title = s.title, pockets = s.pockets, box = s.box, pockets_summary = s.pockets_summary,
        box_summary = s.box_summary, selected = s.selected, has_selection = row ~= nil,
        selected_label = row and row.label or Locale.t('empty'), selected_detail = row and row.detail or '',
        quantity = tostring(s.quantity), maximum = tostring(max), can_adjust = row ~= nil and max > 1 and not s.pending,
        can_transfer = row ~= nil and not s.pending, pending = s.pending ~= nil,
        status = s.status or '', action_label = Locale.t(s.selected:sub(1, 2) == 'p:' and 'stash_put' or 'stash_take'),
    })
end

function StashGrid.is_open() return session ~= nil end
function StashGrid.name() return session and session.name end

function StashGrid.close(notify)
    local s = session
    if not s then return end
    session = nil
    pcall(function() doc:blur() end)
    pcall(function() doc:hide() end)
    if notify and s.on_close then s.on_close() end
end

local function ensure_document()
    if doc then return true end
    local initial = { title = '', pockets = cells({}, 'p:'), box = cells({}, 's:'),
        pockets_summary = '', box_summary = '', selected = '', selected_label = '', selected_detail = '',
        has_selection = false, quantity = '1', maximum = '1', can_adjust = false, can_transfer = false,
        pending = false, status = '', action_label = '', t = {} }
    for _, key in ipairs({ 'grid_title', 'grid_close', 'stash_pockets', 'stash_container', 'grid_selected',
        'amount', 'stash_all', 'stash_half', 'stash_pending', 'stash_timeout', 'stash_hint' }) do
        initial.t[key] = Locale.t(key)
    end
    local handle, why = Open77.ui.create({ document = 'ui/stash.rml', layer = 'menu', visible = false,
        models = { stash = initial }, events = { stash = { 'select_item', 'adjust_quantity', 'transfer', 'close' } } })
    if not handle then return false, why end
    handle:onModel('select_item', function(key)
        if not session or session.pending or not session.lookup[key] then return end
        session.selected, session.quantity, session.status = key, 1, ''
        render()
    end)
    handle:onModel('adjust_quantity', function(mode)
        local s = session
        if not s or s.pending or not s.lookup[s.selected] then return end
        local max = max_amount(s.lookup[s.selected])
        if mode == 'one' then s.quantity = 1
        elseif mode == 'half' then s.quantity = math.max(1, math.floor(max / 2))
        elseif mode == 'all' then s.quantity = max
        elseif mode == 'plus' then s.quantity = math.min(max, s.quantity + 1)
        elseif mode == 'minus' then s.quantity = math.max(1, s.quantity - 1)
        else return end
        render()
    end)
    handle:onModel('transfer', function()
        local s = session
        local row = s and s.lookup[s.selected]
        if not row or s.pending then return end
        nextToken = nextToken % 2147483646 + 1
        local token = nextToken
        s.pending, s.status = token, Locale.t('stash_pending')
        render()
        SetTimeout(10000, function()
            if session == s and s.pending == token then
                -- Ambiguous outcome: do not retry automatically or unlock against stale data.
                s.status = Locale.t('stash_timeout')
                render()
            end
        end)
        s.on_transfer(s.selected:sub(1, 2) == 'p:' and 'put' or 'take', row, s.quantity, token)
    end)
    handle:onModel('close', function() StashGrid.close(true) end)
    handle:on('keydown', function(e)
        if e.key == 'escape' or e.key == 'i' then StashGrid.close(true) end
    end)
    doc = handle
    return true
end

function StashGrid.show(name, title, boxRows, pocketRows, boxSummary, pocketSummary, on_transfer, on_close)
    local ok, result, reason = pcall(function()
        local ready, why = ensure_document()
        if not ready then return false, why end
        local fresh = not session or session.name ~= name
        if fresh then session = { name = name, selected = '', quantity = 1 } end
        local s = session
        s.title, s.box_summary, s.pockets_summary = title, boxSummary, pocketSummary
        s.on_transfer, s.on_close = on_transfer, on_close
        local p, pm = cells(pocketRows, 'p:')
        local b, bm = cells(boxRows, 's:')
        for k, v in pairs(bm) do pm[k] = v end
        s.pockets, s.box, s.lookup = p, b, pm
        if not pm[s.selected] then s.selected, s.quantity = '', 1 end
        render()
        if fresh then doc:show(); doc:focus({ keyboard = true, cursor = true }) end
        return true
    end)
    if not ok or not result then
        StashGrid.close(false)
        return false, ok and reason or result
    end
    return true
end

function StashGrid.result(name, token, ok, why)
    local s = session
    if not s or s.name ~= name or s.pending ~= token then return end
    if not ok and (why == 'stash_closed' or why == 'too_far') then
        return StashGrid.close(false)
    end
    s.pending = nil
    s.status = ok and '' or Locale.t('stash_refused')
    render()
end

return StashGrid
