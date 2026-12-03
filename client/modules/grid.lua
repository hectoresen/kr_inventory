-- RmlUi presentation. All server intents and dialogs belong to the OPX adapter.
local Locale = assert(require('client.modules.locale'))
local Layout = assert(require('client.modules.layout'))
local Prefs = assert(require('client.modules.preferences'))
local Grid = {}
local MAX_CELLS = 200 -- upstream Inv.Rows cap; fixed-length model avoids RmlUi removal warnings.
local handle, opened, current, selected, on_action, on_close, closed_at
local positions, character_key, drag, suppress_until = {}, nil, nil, 0
local panel_position, restore_token = nil, 0
local search_text, search_query, search_focused = '', '', false
local quick_until = 0
local hotbar, hotbar_key = {}, nil
local function hotbar_enabled() return Config and Config.hotbar == true end
local WINDOW_KEY = 'kr_inventory:window:v1'
local icons = {
    water = 'M9 2 H15 V6 L18 9 V21 L15 23 H9 L6 21 V9 L9 6 Z M9 6 H15 M7 12 H17 M7 18 H17',
    bread = 'M3 9 Q3 3 12 3 Q21 3 21 9 V17 Q21 21 17 21 H7 Q3 21 3 17 Z M8 5 L6 10 M13 5 L11 10 M18 6 L16 11',
    card = 'M2 5 H22 V19 H2 Z M5 15 Q8 10 11 15 M8 8 A2 2 0 1 0 8 12 A2 2 0 1 0 8 8 M14 9 H19 M14 12 H19 M14 15 H18',
    weapon = 'M2 5 H22 V10 H12 L9 19 H4 L7 10 H2 Z M12 10 V14 H16 V10',
    box = 'M3 7 L12 2 L21 7 V17 L12 22 L3 17 Z M3 7 L12 12 L21 7 M12 12 V22',
}

function Grid.icon_for(item, weapon, instance)
    if item == 'water' or item == 'bread' then return item end
    if item == 'id_card' then return 'card' end
    if weapon then return 'weapon' end
    return instance and 'card' or 'box'
end

local function icon_markup(name)
    return ('<path view-box="0 0 24 24" d="%s"/>'):format(icons[name] or icons.box)
end

-- Presentation only. Resolve files by registered item ID, never metadata paths or remote URLs.
local art_cache = {}
local function item_image(row)
    if not row or not Config or Config.itemArt ~= true then return '' end
    local item = row.item
    if type(item) ~= 'string' or not item:match('^[a-z0-9_]+$') or #item > 96 then return '' end
    if art_cache[item] ~= nil then return art_cache[item] end
    local path = 'ui/item-icons/' .. item .. '.png'
    local ok, data = false, nil
    -- Locale already uses this resource-relative API; retain compatibility with the alternate loader.
    if Open77 and Open77.resource and type(Open77.resource.readFile) == 'function' then
        ok, data = pcall(Open77.resource.readFile, path)
    end
    if (not ok or type(data) ~= 'string') and type(LoadResourceFile) == 'function'
        and type(GetCurrentResourceName) == 'function' then
        ok, data = pcall(function() return LoadResourceFile(GetCurrentResourceName(), path) end)
    end
    -- PNG signature check prevents choosing empty/non-PNG files; decoder validity is a runtime test.
    local image = ok and type(data) == 'string' and #data > 8
        and data:sub(1, 8) == '\137PNG\r\n\26\n' and ('/' .. path) or ''
    art_cache[item] = image
    return image
end

local function find_row(key)
    for _, row in ipairs(current and current.rows or {}) do
        if row.key == key then return row end
    end
end

-- Case/accent insensitive for the supported English and Spanish locales.
local accents = { ['á']='a', ['é']='e', ['í']='i', ['ó']='o', ['ú']='u', ['ü']='u', ['ñ']='n',
    ['Á']='a', ['É']='e', ['Í']='i', ['Ó']='o', ['Ú']='u', ['Ü']='u', ['Ñ']='n' }
local function normalize(value)
    return (tostring(value or ''):gsub('[\194-\244][\128-\191]+', accents):lower():match('^%s*(.-)%s*$'))
end

local function matches(row)
    if search_query == '' then return true end
    return row ~= nil and (normalize(row.label):find(search_query, 1, true) ~= nil
        or normalize(row.item):find(search_query, 1, true) ~= nil)
end

local function row_weight(row)
    local grams = row and row.weight_g
    if type(grams) ~= 'number' or grams < 0 or grams ~= grams or grams == math.huge then return '' end
    return Locale.weight(grams)
end

local function empty_cells()
    local cells = {}
    for i = 1, MAX_CELLS do
        cells[i] = { id = 'slot-' .. i, key = '', label = '', count = '', icon = '', image = '', has_image = false, weight = '', visible = false, occupied = false }
    end
    return cells
end

local function slot_capacity()
    local rows, v = current.rows, current.view
    return math.min(MAX_CELLS, math.max(#rows, math.floor(tonumber(v.slots) or 0)))
end

local function store_positions(next_positions)
    if not Layout.same(positions, next_positions) then
        positions = next_positions
        Prefs.write(character_key, positions)
    end
end

local function hotbar_cells()
    local cells = {}
    for i = 1, 5 do
        local key = hotbar[tostring(i)]
        local row = type(key) == 'string' and find_row(key) or nil
        cells[i] = { slot = tostring(i), label = row and row.label or '', count = row and row.count or '',
            assigned = type(key) == 'string', available = row ~= nil }
    end
    return cells
end

local function labels()
    local result = {}
    for _, key in ipairs({ 'grid_title', 'grid_objects', 'grid_weight', 'grid_selected', 'grid_cash',
        'grid_sort_weight', 'grid_sort_name', 'grid_close', 'grid_search', 'grid_clear_search', 'grid_no_results', 'grid_quick_hint', 'grid_filter_hint', 'hotbar_title', 'hotbar_hint', 'hotbar_assign', 'hotbar_clear', 'use', 'equip', 'unequip', 'show', 'give', 'inspect', 'drop' }) do
        result[key] = (key == 'grid_close' or key:match('^grid_search') or key == 'grid_clear_search' or key:match('_hint$') or key == 'grid_no_results') and Locale.t(key) or Locale.t(key):upper()
    end
    return result
end

local function render()
    local cells = empty_cells()
    local rows, v = current.rows, current.view
    local slots = slot_capacity()
    local arranged, next_positions = Layout.reconcile(rows, positions, slots)
    store_positions(next_positions)
    local matched = 0
    for i = 1, slots do
        local row = arranged[i]
        local image = item_image(row)
        local visible = search_query == '' or (row ~= nil and matches(row))
        if row and visible then matched = matched + 1 end
        cells[i] = {
            id = 'slot-' .. i, key = row and row.key or '', label = row and row.label or '', count = row and row.count or '',
            icon = row and icon_markup(row.icon) or '', image = image, has_image = image ~= '', weight = row_weight(row), visible = visible, occupied = row ~= nil,
        }
    end
    local row = find_row(selected)
    if not row or not matches(row) then
        row = nil
        for _, candidate in ipairs(rows) do if matches(candidate) then row = candidate; break end end
        selected = row and row.key or ''
    end
    local image = item_image(row)
    local capacity = tonumber(v.capacityG) or 0
    local fraction = capacity > 0 and math.max(0, math.min(100, (tonumber(v.weightG) or 0) * 100 / capacity)) or 0
    handle:merge('inventory', {
        cells = cells, t = labels(), selected = selected, has_item = row ~= nil,
        search_text = search_text, filtering = search_query ~= '', no_results = search_query ~= '' and matched == 0,
        matches_count = tostring(matched), hotbar_enabled = hotbar_enabled(), hotbar = hotbar_cells(),
        can_assign_hotbar = row ~= nil and (row.can_use == true or row.can_equip == true or row.can_unequip == true),
        item_label = row and row.label or Locale.t('empty'),
        item_detail = row and row.detail or '', item_description = row and row.description or '',
        item_icon = row and icon_markup(row.icon) or '', item_image = image, item_has_image = image ~= '', item_count = row and row.count or '',
        can_use = row ~= nil and row.can_use == true, can_equip = row ~= nil and row.can_equip == true,
        can_unequip = row ~= nil and row.can_unequip == true, can_show = row ~= nil and row.can_show == true,
        slots = ('%d / %d'):format(v.used or 0, v.slots or 0),
        weight = Locale.weight(v.weightG) .. ' / ' .. Locale.weight(v.capacityG),
        fill = ('%.2f%%'):format(fraction), cash = current.cash, has_cash = current.has_cash,
    })
end

-- Pointer input is presentation-only; never send slot moves to OPX.
local function slot_id(id)
    return type(id) == 'string' and tonumber(id:match('^slot%-(%d+)$')) or nil
end

local function target_id(e)
    return type(e.targetId) == 'string' and e.targetId ~= '' and e.targetId or e.id
end

local function is_control(id)
    return type(id) == 'string' and (id == 'close-button' or id == 'cash-button'
        or id == 'sort-weight' or id == 'sort-name' or id:match('^action%-') ~= nil)
end

local function clamp(value, lower, upper)
    return math.max(lower, math.min(upper, value))
end

local function finite(value)
    return type(value) == 'number' and value == value and value ~= math.huge and value ~= -math.huge
end

local function geometry()
    if not handle or not handle.state or not handle.rect then return nil end
    local state, rect = handle:state(), handle:rect('#panel')
    if not state or not rect or not finite(state.width) or not finite(state.height)
        or state.width <= 0 or state.height <= 0 or not finite(rect.width) or not finite(rect.height)
        or rect.width <= 0 or rect.height <= 0 or not finite(rect.x) or not finite(rect.y) then return nil end
    return state, rect
end

local function place_window(pos)
    if type(pos) ~= 'table' or not finite(pos.x) or not finite(pos.y) then return false end
    local state, rect = geometry()
    if not state then return false end
    local free_x, free_y = math.max(0, state.width - rect.width), math.max(0, state.height - rect.height)
    local x = clamp(pos.x, 0, 1) * free_x
    local y = clamp(pos.y, 0, 1) * free_y
    handle:style('#panel', { left = ('%.5f%%'):format(x * 100 / state.width),
        top = ('%.5f%%'):format(y * 100 / state.height), transform = 'none' })
    return true
end

local function restore_window()
    if type(panel_position) ~= 'table' or not finite(panel_position.x) or not finite(panel_position.y)
        or not SetTimeout then return end
    restore_token = restore_token + 1
    local token = restore_token
    local function attempt(n)
        if not opened or token ~= restore_token or drag then return end
        if not place_window(panel_position) and n < 20 then SetTimeout(50, function() attempt(n + 1) end) end
    end
    SetTimeout(50, function() attempt(1) end)
end

local function mark_slot(slot, name, enabled)
    if slot and handle and handle.class then handle:class('#slot-' .. slot, name, enabled) end
end

local function hide_ghost()
    if handle then pcall(function() handle:set('inventory', 'ghost_visible', false) end) end
end

-- The floating preview is purely cosmetic: never let UI failure prevent a slot move.
local function update_ghost(e)
    if not drag or drag.kind ~= 'item' then return end
    local row = find_row(drag.key)
    if not row then hide_ghost(); return end
    pcall(function()
        local state = handle:state()
        if not state or not finite(state.width) or not finite(state.height) or state.width <= 0 or state.height <= 0 then return end
        handle:style('#drag-ghost', {
            left = ('%.5f%%'):format(clamp(e.mouse_x / state.width * 100, 4, 96)),
            top = ('%.5f%%'):format(clamp(e.mouse_y / state.height * 100, 5, 95)),
        })
        if not drag.preview then
            local image = item_image(row)
            handle:merge('inventory', { ghost_visible = true, ghost_icon = icon_markup(row.icon),
                ghost_image = image, ghost_has_image = image ~= '',
                ghost_label = row.label, ghost_count = row.count, ghost_weight = row_weight(row) })
            drag.preview = true
        end
    end)
end

local function cancel_drag()
    if drag then
        if drag.kind == 'item' and drag.preview then hide_ghost() end
        mark_slot(drag.origin, 'drag-source', false)
        mark_slot(drag.hover, 'drag-target', false)
    end
    drag = nil
end

-- Window and item drags have separate, explicitly registered start zones.
local function valid_press(e)
    return opened and current and e.button == 0 and finite(e.mouse_x) and finite(e.mouse_y)
end

local function window_down(e)
    if not valid_press(e) or is_control(target_id(e)) then return end
    cancel_drag()
    local _, rect = geometry()
    if not rect then return end
    drag = { kind = 'panel', x = e.mouse_x, y = e.mouse_y, offset_x = e.mouse_x - rect.x,
        offset_y = e.mouse_y - rect.y }
end

local function item_down(e)
    if not valid_press(e) or search_query ~= '' then return end
    cancel_drag()
    local origin = slot_id(e.id) or slot_id(target_id(e))
    local arranged = Layout.reconcile(current.rows, positions, slot_capacity())
    if origin and arranged[origin] then
        drag = { kind = 'item', key = arranged[origin].key, origin = origin, x = e.mouse_x, y = e.mouse_y }
    end
end

local function pointer_move(e)
    if not opened or not drag or not finite(e.mouse_x) or not finite(e.mouse_y) then return end
    if not drag.moved then
        if math.abs(e.mouse_x - drag.x) + math.abs(e.mouse_y - drag.y) < 5 then return end
        drag.moved = true
        mark_slot(drag.origin, 'drag-source', true)
    end
    if drag.kind == 'item' then
        update_ghost(e)
        local hover = slot_id(target_id(e))
        if hover ~= drag.hover then
            mark_slot(drag.hover, 'drag-target', false)
            drag.hover = hover
            mark_slot(hover, 'drag-target', true)
        end
        return
    end
    local state, rect = geometry()
    if not state then return end
    local free_x, free_y = math.max(0, state.width - rect.width), math.max(0, state.height - rect.height)
    local x = clamp(e.mouse_x - drag.offset_x, 0, free_x)
    local y = clamp(e.mouse_y - drag.offset_y, 0, free_y)
    panel_position = { x = free_x > 0 and x / free_x or 0.5, y = free_y > 0 and y / free_y or 0.5 }
    place_window(panel_position)
end

local function pointer_up(e, destination)
    if not drag or e.button ~= 0 then return end
    local finished = drag
    cancel_drag()
    if not finished.moved or not opened or not current then return end
    suppress_until = GetGameTimer() + 180
    if finished.kind == 'panel' then
        if panel_position then Prefs.write(WINDOW_KEY, panel_position) end
        return
    end
    destination = destination or slot_id(target_id(e))
    local next_positions = Layout.move(current.rows, positions, slot_capacity(), finished.key, destination)
    if next_positions then
        selected = finished.key
        store_positions(next_positions)
        render()
        restore_window()
    end
end

local function can_click()
    return opened and not (drag and drag.moved) and GetGameTimer() >= suppress_until
end

local function hotbar_slot(value)
    local slot = tonumber(value)
    return slot and slot % 1 == 0 and slot >= 1 and slot <= 5 and tostring(math.floor(slot)) or nil
end

local function assign_hotbar(value)
    if not hotbar_enabled() or not hotbar_key or not can_click() then return end
    local slot, row = hotbar_slot(value), find_row(selected)
    if not slot or not row or not matches(row) or not (row.can_use or row.can_equip or row.can_unequip) then return end
    for k, key in pairs(hotbar) do if key == row.key then hotbar[k] = nil end end
    hotbar[slot] = row.key
    Prefs.write(hotbar_key, hotbar)
    render(); restore_window()
end

local function clear_hotbar(value)
    if not hotbar_enabled() or not hotbar_key or not can_click() then return end
    local slot = hotbar_slot(value)
    if not slot then return end
    hotbar[slot] = nil
    Prefs.write(hotbar_key, hotbar)
    render(); restore_window()
end

local function use_hotbar(value)
    if not hotbar_enabled() or not can_click() or search_focused or not on_action or GetGameTimer() < quick_until then return end
    local slot = hotbar_slot(value)
    local row = slot and find_row(hotbar[slot])
    if not row then return end
    local action = row.can_equip == true and 'equip' or (row.can_unequip ~= true and row.can_use == true and 'use' or nil)
    if action then quick_until = GetGameTimer() + 350; on_action(row.key, action) end
end

local function select_cell(e, quick)
    if not can_click() or not current then return end
    local slot = slot_id(e.id) or slot_id(target_id(e))
    if not slot then return end
    local arranged = Layout.reconcile(current.rows, positions, slot_capacity())
    local row = arranged[slot]
    if not row or not matches(row) then return end
    selected = row.key
    render(); restore_window()
    if not quick or not on_action or GetGameTimer() < quick_until then return end
    -- Never destroy, give or toggle unequip on a shortcut. All intents use the existing adapter.
    local action = row.can_equip == true and 'equip' or (row.can_unequip ~= true and row.can_use == true and 'use' or nil)
    if action then quick_until = GetGameTimer() + 350; on_action(row.key, action) end
end

function Grid.is_search_focused()
    return opened == true and search_focused
end

function Grid.is_open()
    return opened == true
end

function Grid.just_closed()
    return closed_at ~= nil and GetGameTimer() - closed_at < 200
end

function Grid.close(notify)
    if not opened then return end
    if drag and drag.kind == 'panel' and drag.moved and panel_position then
        Prefs.write(WINDOW_KEY, panel_position)
    end
    cancel_drag()
    restore_token = restore_token + 1
    opened, current, selected = false, nil, nil
    search_text, search_query, search_focused = '', '', false
    closed_at = GetGameTimer()
    if handle then
        pcall(function() handle:blur() end)
        pcall(function() handle:hide() end)
    end
    if notify and on_close then on_close() end
end

local function ensure_document()
    if handle then return true end
    local doc, why = Open77.ui.create({
        document = 'ui/inventory.rml', layer = 'menu', visible = false,
        models = { inventory = {
            cells = empty_cells(), t = labels(), selected = '', has_item = false,
            search_text = '', filtering = false, no_results = false, matches_count = '0', hotbar_enabled = false, hotbar = hotbar_cells(), can_assign_hotbar = false, item_label = '', item_detail = '',
            item_description = '', item_icon = '', item_image = '', item_has_image = false, item_count = '', can_use = false, can_equip = false,
            can_unequip = false, can_show = false, slots = '', weight = '', fill = '0%', cash = '', has_cash = false,
            ghost_visible = false, ghost_icon = '', ghost_image = '', ghost_has_image = false, ghost_label = '', ghost_count = '', ghost_weight = '',
        } },
        events = { inventory = { 'select_item', 'action', 'close', 'sort', 'clear_search', 'hotbar_assign', 'hotbar_clear', 'hotbar_use' } },
    })
    if not doc then return false, why end
    doc:onModel('select_item', function(key)
        local row = find_row(key)
        if can_click() and row and matches(row) then selected = key; render(); restore_window() end
    end)
    doc:onModel('action', function(action)
        if not can_click() or not on_action then return end
        local row = find_row(selected)
        if action == 'cash' or (row and matches(row)) then on_action(selected, action) end
    end)
    doc:onModel('close', function() if can_click() then Grid.close(true) end end)
    doc:onModel('sort', function(mode)
        if not can_click() or not current then return end
        local next_positions = Layout.sort(current.rows, mode)
        if next_positions then store_positions(next_positions); render(); restore_window() end
    end)
    local function set_search(value)
        if not opened or not current or type(value) ~= 'string' then return end
        -- Native text input limits length; ignore malformed oversized events instead of cutting UTF-8.
        if #value > 512 then return end
        if value == search_text then return end
        cancel_drag()
        search_text, search_query = value, normalize(value)
        render(); restore_window()
    end
    doc:on('change', '#inventory-search', function(e) set_search(e.value) end)
    doc:onModel('clear_search', function() set_search('') end)
    doc:onModel('hotbar_assign', assign_hotbar)
    doc:onModel('hotbar_clear', clear_hotbar)
    doc:onModel('hotbar_use', use_hotbar)
    doc:on('focus', '#inventory-search', function() search_focused = true end)
    doc:on('blur', '#inventory-search', function() search_focused = false end)
    doc:on('keydown', function(e)
        if e.key == 'escape' or (e.key == 'i' and not search_focused and e.targetId ~= 'inventory-search' and e.id ~= 'inventory-search') then Grid.close(true)
        elseif not search_focused and e.targetId ~= 'inventory-search' and e.id ~= 'inventory-search' then use_hotbar(e.key) end
    end)
    doc:on('dblclick', '.cell', function(e)
        if e.button == 0 then select_cell(e, true) end
    end)
    doc:on('mousedown', '.cell', function(e)
        if e.button == 1 then select_cell(e, false) else item_down(e) end
    end)
    handle = doc
    if doc.watch then doc:watch('#panel') end
    doc:on('mousedown', '#heading', window_down)
    doc:on('mousedown', '#header-rule', window_down)
    doc:on('mousedown', '#footer-rule', window_down)
    doc:on('mousedown', '#foot', window_down)
    doc:on('mousemove', pointer_move)
    -- Delegated mouseup gives the cell id even when its child was hit. Global fallback also handles releases outside.
    doc:on('mouseup', '.cell', function(e) pointer_up(e, slot_id(e.id)) end)
    doc:on('mouseup', function(e)
        if not drag then return end
        local pending = drag
        SetTimeout(0, function() if drag == pending then pointer_up(e) end end)
    end)
    if doc.onEvent then doc:onEvent('focus', function(name)
        if name == 'blur' then
            search_focused = false
            if drag and drag.kind == 'panel' and drag.moved and panel_position then
                Prefs.write(WINDOW_KEY, panel_position)
            end
            cancel_drag()
        end
    end) end
    return true
end

function Grid.show(rows, view, cash, has_cash, action_cb, close_cb, citizen_id)
    local ok, result, why = pcall(function()
        local ready, reason = ensure_document()
        if not ready then return false, reason end
        local key = type(citizen_id) == 'string' and citizen_id ~= '' and #citizen_id <= 96
            and ('kr_inventory:slots:v1:' .. citizen_id) or nil
        if character_key ~= key or not opened then
            character_key = key
            positions = Prefs.read(key)
            hotbar_key = key and ('kr_inventory:hotbar:v1:' .. citizen_id) or nil
            hotbar = {}
            local saved = Prefs.read(hotbar_key)
            for i = 1, 5 do
                local slot = tostring(i)
                local value = saved[slot]
                if type(value) == 'string' and #value <= 128 then hotbar[slot] = value end
            end
            search_text, search_query, search_focused = '', '', false
            quick_until = 0
        end
        if not opened then panel_position = Prefs.read(WINDOW_KEY); suppress_until = 0 end
        current = { rows = rows, view = view, cash = cash, has_cash = has_cash }
        on_action, on_close = action_cb, close_cb
        render()
        if not opened then
            opened = true
            handle:show()
            handle:focus({ keyboard = true, cursor = true })
        end
        restore_window()
        return true
    end)
    if not ok or not result then
        Grid.close(false)
        if handle then
            pcall(function() handle:blur() end)
            pcall(function() handle:hide() end)
        end
        return false, ok and why or result
    end
    return true
end

function Grid.set_cash(cash)
    if not opened or not current then return end
    current.cash = cash
    handle:set('inventory', 'cash', cash)
end

return Grid
