local resource = 'client/modules/'
local Layout = assert(loadfile(resource .. 'layout.lua'))()

local function load_grid(fail_create, saved, art, hotbar)
    saved = saved or {}
    local state = { actions = {}, events = {}, closes = 0, visible = false, focused = false, time = 0 }
    local doc = {}
    function doc:onModel(name, callback) state.events[name] = callback end
    function doc:on(name, selector, callback)
        if type(selector) == "function" then state.events[name] = selector
        else state.events[name .. ":" .. selector] = callback end
    end
    function doc:watch() end
    function doc:class() end
    function doc:state() return { width = 1920, height = 1080 } end
    function doc:rect() return { x = 500, y = 250, width = 900, height = 550 } end
    function doc:style(selector, values)
        if selector == '#drag-ghost' then state.ghost_style = values else state.style = values end
    end
    function doc:merge(_, model)
        state.model = state.model or {}
        for k, v in pairs(model) do state.model[k] = v end
    end
    function doc:set(_, key, value) state.model[key] = value end
    function doc:show() state.visible = true end
    function doc:hide() state.visible = false end
    function doc:focus() state.focused = true end
    function doc:blur() state.focused = false end
    local env = {
        Config = { itemArt = art ~= nil and art.enabled == true, hotbar = hotbar == true },
        GetCurrentResourceName = function() return "kr_inventory" end,
        LoadResourceFile = function(resource, path)
            assert(resource == "kr_inventory")
            return art and art.files and art.files[path]
        end,
        require = function(name)
            if name == "client.modules.layout" then return Layout end
            if name == "client.modules.preferences" then
                return {
                    read = function(key) return saved[key] or {} end,
                    write = function(key, data) if key then saved[key] = data end end,
                }
            end
            return { t = function(key) return key end, weight = tostring }
        end,
        SetTimeout = function(_, callback) callback() end,
        GetGameTimer = function() return state.time end,
        Open77 = { ui = { create = function()
            if fail_create then return nil, "unavailable" end
            return doc
        end } },
    }
    setmetatable(env, { __index = _G })
    local grid = assert(loadfile("client/modules/grid.lua",
        "t", env))()
    local function show(rows, used)
        return grid.show(rows, { slots = 40, used = used, weightG = 500, capacityG = 30000 }, "500", true,
            function(key, action) state.actions[#state.actions + 1] = { key, action } end,
            function() state.closes = state.closes + 1 end, "CID1")
    end
    return grid, state, show
end

local function row(key, label, weight)
    return { key = key, label = label, detail = "500 g", count = "2", icon = "water", can_use = true,
        weight_g = weight or 500 }
end

describe("KR Inventory grid", function()
    it("renders 40 slots without manufacturing items and selects by identity", function()
        local grid, s, show = load_grid()
        assert.is_true(show({ row("stack:water", "Agua"), row("instance:1", "Tarjeta") }, 2))
        assert.is_true(grid.is_open())
        assert.is_true(s.visible)
        assert.is_true(s.focused)
        assert.are.equal("2 / 40", s.model.slots)
        assert.is_true(s.model.cells[40].visible)
        assert.is_false(s.model.cells[41].visible)
        assert.is_false(s.model.cells[3].occupied)
        assert.are.equal("500", s.model.cells[1].weight)
        assert.are.equal("", s.model.cells[3].weight)
        s.events.select_item("instance:1")
        s.events.action("inspect")
        assert.same({ "instance:1", "inspect" }, s.actions[1])
        assert.is_true(show({ row("instance:1", "Tarjeta"), row("stack:water", "Agua") }, 2))
        assert.are.equal("instance:1", s.model.selected)
        assert.is_true(show({ row("stack:water", "Agua") }, 1))
        assert.are.equal("stack:water", s.model.selected)
        assert.is_true(show({}, 0))
        assert.is_false(s.model.has_item)
        s.events.action("use")
        assert.are.equal(1, #s.actions)
    end)

    it("uses local art for slots, details and drag; missing and unsafe IDs use vectors", function()
        local art = { enabled = true, files = { ["ui/item-icons/water.png"] = "\137PNG\r\n\26\nsynthetic" } }
        local _, s, show = load_grid(false, {}, art)
        local water, missing, unsafe = row("a", "Water"), row("b", "Missing"), row("c", "Unsafe")
        water.item, missing.item, unsafe.item = "water", "missing", "../water"
        assert.is_true(show({ water, missing, unsafe }, 3))
        assert.is_true(s.model.cells[1].has_image)
        assert.are.equal("/ui/item-icons/water.png", s.model.item_image)
        assert.is_false(s.model.cells[2].has_image)
        assert.is_false(s.model.cells[3].has_image)
        s.events.select_item("b")
        assert.is_false(s.model.item_has_image)
        s.events["mousedown:.cell"]({ id = "slot-1", button = 0, mouse_x = 10, mouse_y = 10 })
        s.events.mousemove({ id = "slot-2", mouse_x = 30, mouse_y = 30 })
        assert.is_true(s.model.ghost_has_image)
        assert.are.equal("/ui/item-icons/water.png", s.model.ghost_image)
    end)

    it("retains vector art when the experimental option is disabled", function()
        local _, s, show = load_grid(false, {}, { enabled = false, files = { ["ui/item-icons/water.png"] = "\137PNG\r\n\26\nsynthetic" } })
        local water = row("a", "Water")
        water.item = "water"
        assert.is_true(show({ water }, 1))
        assert.is_false(s.model.cells[1].has_image)
        assert.is_false(s.model.item_has_image)
        assert.is_truthy(s.model.cells[1].icon:find("<path", 1, true))
    end)

    it("filters by localized label or item id without rewriting positions", function()
        local saved = {}
        local _, s, show = load_grid(false, saved)
        local coffee, water = row("a", "Café"), row("b", "Agua")
        coffee.item, water.item = "coffee", "water"
        assert.is_true(show({ coffee, water }, 2))
        s.events["change:#inventory-search"]({ value = "CAFE" })
        assert.is_true(s.model.cells[1].visible)
        assert.is_false(s.model.cells[2].visible)
        assert.are.equal("1", s.model.matches_count)
        s.events["mousedown:.cell"]({ id = "slot-1", button = 0, mouse_x = 10, mouse_y = 10 })
        s.events.mousemove({ id = "slot-2", mouse_x = 30, mouse_y = 30 })
        s.events["mouseup:.cell"]({ id = "slot-2", button = 0 })
        assert.same({ a = 1, b = 2 }, saved["kr_inventory:slots:v1:CID1"])
        s.events["change:#inventory-search"]({ value = "water" })
        assert.are.equal("b", s.model.selected)
        s.events["change:#inventory-search"]({ value = "[" })
        assert.is_true(s.model.no_results)
        assert.is_false(s.model.has_item)
        s.events.action("use")
        assert.are.equal(0, #s.actions)
        s.events.clear_search()
        assert.is_true(s.model.cells[1].visible)
        assert.is_true(s.model.cells[2].visible)
        assert.same({ a = 1, b = 2 }, saved["kr_inventory:slots:v1:CID1"])
    end)

    it("does not close while typing i into the search field", function()
        local grid, s, show = load_grid()
        assert.is_true(show({}, 0))
        s.events["focus:#inventory-search"]({})
        assert.is_true(grid.is_search_focused())
        s.events.keydown({ key = "i" })
        assert.is_true(grid.is_open())
        s.events["blur:#inventory-search"]({})
        assert.is_false(grid.is_search_focused())
        s.events.keydown({ key = "escape" })
        assert.is_false(grid.is_open())
    end)

    it("right-click selects and double-click requests only a safe existing action", function()
        local _, s, show = load_grid()
        local consumable, weapon, inert = row("a", "Water"), row("b", "Pistol"), row("c", "Document")
        weapon.can_equip, weapon.can_use, inert.can_use = true, false, false
        assert.is_true(show({ consumable, weapon, inert }, 3))
        s.events["mousedown:.cell"]({ id = "slot-2", button = 1 })
        assert.are.equal("b", s.model.selected)
        assert.are.equal(0, #s.actions)
        s.events["dblclick:.cell"]({ id = "slot-2", button = 0 })
        assert.same({ "b", "equip" }, s.actions[1])
        s.events["dblclick:.cell"]({ id = "slot-1", button = 0 })
        assert.are.equal(1, #s.actions)
        s.time = 400
        s.events["dblclick:.cell"]({ id = "slot-1", button = 0 })
        assert.same({ "a", "use" }, s.actions[2])
        s.time = 800
        s.events["dblclick:.cell"]({ id = "slot-3", button = 0 })
        assert.are.equal(2, #s.actions)
    end)

    it("assigns per-character quick slots and resolves the current snapshot", function()
        local saved = {}
        local _, s, show = load_grid(false, saved, nil, true)
        assert.is_true(show({ row("stack:water", "Water"), row("stack:bread", "Bread") }, 2))
        s.events.hotbar_assign("1")
        assert.are.equal("Water", s.model.hotbar[1].label)
        s.events.hotbar_assign("2")
        assert.is_false(s.model.hotbar[1].assigned)
        assert.are.equal("stack:water", saved["kr_inventory:hotbar:v1:CID1"]["2"])
        s.events.keydown({ key = "2" })
        assert.same({ "stack:water", "use" }, s.actions[1])
        s.events.keydown({ key = "2" })
        assert.are.equal(1, #s.actions)
        assert.is_true(show({ row("stack:bread", "Bread") }, 1))
        s.time = 500
        s.events.hotbar_use("2")
        assert.are.equal(1, #s.actions)
        assert.is_false(s.model.hotbar[2].available)
        local _, restored, reconnect = load_grid(false, saved, nil, true)
        assert.is_true(reconnect({ row("stack:water", "Water") }, 1))
        assert.is_true(restored.model.hotbar[2].available)
        restored.events.hotbar_clear("2")
        assert.is_false(restored.model.hotbar[2].assigned)
    end)

    it("updates cash and releases focus once on closure", function()
        local grid, s, show = load_grid()
        assert.is_true(show({}, 0))
        grid.set_cash("250")
        assert.are.equal("250", s.model.cash)
        s.events.action("cash")
        assert.same({ "", "cash" }, s.actions[1])
        s.events.keydown({ key = "escape" })
        grid.close(true)
        assert.is_false(grid.is_open())
        assert.is_false(s.visible)
        assert.is_false(s.focused)
        assert.are.equal(1, s.closes)
        assert.is_true(grid.just_closed())
        s.time = 201
        assert.is_false(grid.just_closed())
    end)

    it("moves to empty slots, swaps occupied slots, and restores after reconnect", function()
        local saved = {}
        local _, s, show = load_grid(false, saved)
        local rows = { row("a", "Water", 100), row("b", "Bread", 500) }
        assert.is_true(show(rows, 2))
        s.events["mousedown:.cell"]({ id = "slot-1", button = 0, mouse_x = 10, mouse_y = 10 })
        s.events.mousemove({ id = "slot-40", mouse_x = 30, mouse_y = 30 })
        assert.is_true(s.model.ghost_visible)
        assert.are.equal("Water", s.model.ghost_label)
        assert.are.equal("100", s.model.ghost_weight)
        assert.is_table(s.ghost_style)
        s.events["mouseup:.cell"]({ id = "slot-40", button = 0 })
        assert.is_false(s.model.ghost_visible)
        assert.are.equal("a", s.model.cells[40].key)
        assert.is_false(s.model.cells[1].occupied)
        s.time = 200
        s.events["mousedown:.cell"]({ id = "slot-40", button = 0, mouse_x = 10, mouse_y = 10 })
        s.events.mousemove({ id = "slot-2", mouse_x = 30, mouse_y = 30 })
        s.events["mouseup:.cell"]({ id = "slot-2", button = 0 })
        assert.are.equal("a", s.model.cells[2].key)
        assert.are.equal("b", s.model.cells[40].key)
        local _, restored, reconnect = load_grid(false, saved)
        assert.is_true(reconnect(rows, 2))
        assert.are.equal("a", restored.model.cells[2].key)
        assert.are.equal("b", restored.model.cells[40].key)
        restored.events.sort("weight")
        assert.are.equal("b", restored.model.cells[1].key)
        assert.are.equal("a", restored.model.cells[2].key)
        restored.events.sort("name")
        assert.are.equal("b", restored.model.cells[1].key)
        assert.are.equal("a", restored.model.cells[2].key)
    end)

    it("persists a clamped window position without treating actions as drag handles", function()
        local saved = {}
        local _, s, show = load_grid(false, saved)
        assert.is_true(show({}, 0))
        assert.is_nil(s.events["mousedown:#panel"])
        assert.is_nil(s.events["mousedown:#content"])
        for _, control in ipairs({ "close-button", "sort-name", "sort-weight" }) do
            local zone = control == "close-button" and "#heading" or "#foot"
            s.events["mousedown:" .. zone]({ targetId = control, button = 0, mouse_x = 550, mouse_y = 300 })
            s.events.mousemove({ mouse_x = 1800, mouse_y = 1000 })
            s.events.mouseup({ button = 0 })
            assert.is_nil(saved["kr_inventory:window:v1"])
        end
        s.events["mousedown:.cell"]({ id = "slot-10", button = 0, mouse_x = 550, mouse_y = 300 })
        s.events.mousemove({ mouse_x = 1800, mouse_y = 1000 })
        s.events.mouseup({ button = 0 })
        assert.is_nil(saved["kr_inventory:window:v1"])
        for _, zone in ipairs({ "#heading", "#header-rule", "#footer-rule", "#foot" }) do
            assert.is_function(s.events["mousedown:" .. zone])
        end
        s.events["mousedown:#foot"]({ targetId = "foot", button = 0, mouse_x = 550, mouse_y = 300 })
        s.events.mousemove({ mouse_x = 3000, mouse_y = 2000 })
        s.events.mouseup({ button = 0 })
        assert.same({ x = 1, y = 1 }, saved["kr_inventory:window:v1"])
        local _, restored, reconnect = load_grid(false, saved)
        assert.is_true(reconnect({}, 0))
        assert.are.equal("53.12500%", restored.style.left)
        assert.are.equal("49.07407%", restored.style.top)
    end)

    it("hides preview on cancellation and omits unknown weight", function()
        local grid, s, show = load_grid()
        local item = row("unknown", "Unknown")
        item.weight_g = nil
        assert.is_true(show({ item }, 1))
        assert.are.equal("", s.model.cells[1].weight)
        s.events["mousedown:.cell"]({ id = "slot-1", button = 0, mouse_x = 10, mouse_y = 10 })
        s.events.mousemove({ id = "slot-2", mouse_x = 30, mouse_y = 30 })
        assert.is_true(s.model.ghost_visible)
        grid.close(true)
        assert.is_false(s.model.ghost_visible)
    end)

    it("reports an unavailable document for the native fallback", function()
        local grid, s, show = load_grid(true)
        local ok, why = show({}, 0)
        assert.is_false(ok)
        assert.are.equal("unavailable", why)
        assert.is_false(grid.is_open())
        assert.is_false(s.focused)
    end)
end)
