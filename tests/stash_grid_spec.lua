local function setup(fail)
    local state = { events = {}, sent = {}, timers = {}, closes = 0 }
    local doc = {}
    function doc:onModel(event, fn) state.events[event] = fn end
    function doc:on(event, fn) state.events[event] = fn end
    function doc:merge(_, model) state.model = model end
    function doc:show() state.visible = true end
    function doc:hide() state.visible = false end
    function doc:focus() state.focused = true end
    function doc:blur() state.focused = false end
    local env = {
        require = function() return { t = function(key) return key end } end,
        Open77 = { ui = { create = function()
            if fail then return nil, 'unavailable' end
            return doc
        end } },
        SetTimeout = function(_, fn) state.timers[#state.timers + 1] = fn end,
    }
    setmetatable(env, { __index = _G })
    local grid = assert(loadfile('client/modules/stash_grid.lua', 't', env))()
    local function show(name, box, pockets)
        return grid.show(name, name, box, pockets, 'box summary', 'pocket summary',
            function(action, row, amount, token)
                state.sent[#state.sent + 1] = { action, row.key, amount, token }
            end,
            function() state.closes = state.closes + 1 end)
    end
    return grid, state, show
end

local function row(count, instance)
    return { key = instance or 'stack:water', label = 'Water', count = count, detail = 'Water', instance = instance }
end

describe('experimental stash grid', function()
    it('keeps identical stack IDs in distinct containers and uses server snapshots', function()
        local grid, s, show = setup()
        assert.is_true(show('test', { row(2) }, { row(8) }))
        s.events.select_item('p:stack:water')
        s.events.adjust_quantity('half')
        assert.are.equal('4', s.model.quantity)
        s.events.transfer()
        assert.same({ 'put', 'stack:water', 4, 1 }, s.sent[1])
        assert.are.equal('8', s.model.pockets[1].count)
        assert.are.equal('2', s.model.box[1].count)
        s.events.transfer()
        assert.are.equal(1, #s.sent)
        assert.is_true(show('test', { row(6) }, { row(4) }))
        assert.is_true(s.model.pending)
        grid.result('test', 99, true)
        assert.is_true(s.model.pending)
        grid.result('test', 1, true)
        assert.is_false(s.model.pending)
        s.events.select_item('s:stack:water')
        s.events.adjust_quantity('all')
        s.events.transfer()
        assert.same({ 'take', 'stack:water', 6, 2 }, s.sent[2])
    end)

    it('keeps timeout locked until matching acknowledgement or close', function()
        local grid, s, show = setup()
        assert.is_true(show('test', {}, { row(5) }))
        s.events.select_item('p:stack:water')
        s.events.transfer()
        s.timers[1]()
        assert.are.equal('stash_timeout', s.model.status)
        assert.is_false(s.model.can_transfer)
        s.events.transfer()
        assert.are.equal(1, #s.sent)
        grid.result('test', 1, false, 'busy')
        assert.is_true(s.model.can_transfer)
        assert.are.equal('stash_refused', s.model.status)
        s.events.transfer()
        grid.result('test', 2, false, 'too_far')
        assert.is_false(grid.is_open())
    end)

    it('limits unique instances to one and ignores nonexistent selections', function()
        local grid, s, show = setup()
        assert.is_true(show('test', {}, { row(8, 'unique-id') }))
        s.events.select_item('p:missing')
        assert.is_false(s.model.has_selection)
        s.events.select_item('p:unique-id')
        s.events.adjust_quantity('all')
        assert.are.equal('1', s.model.quantity)
        s.events.transfer()
        assert.same({ 'put', 'unique-id', 1, 1 }, s.sent[1])
        grid.close(true)
        grid.close(true)
        assert.are.equal(1, s.closes)
        assert.is_false(s.visible)
    end)

    it('reports a document failure for the original menu fallback', function()
        local grid, s, show = setup(true)
        local ok, why = show('test', {}, {})
        assert.is_false(ok)
        assert.are.equal('unavailable', why)
        assert.is_false(grid.is_open())
        assert.are.equal(0, s.closes)
    end)
end)
