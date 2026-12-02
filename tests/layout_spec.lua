local Layout = assert(loadfile(
    "client/modules/layout.lua"))()

local rows = {
    { key = "a", label = "Water", weight_g = 1000 },
    { key = "b", label = "Bread", weight_g = 200 },
    { key = "c", label = "Coffee", weight_g = 300 },
}

describe("visual slot layout", function()
    it("reconciles duplicates, obsolete keys and invalid slots", function()
        local slots, positions = Layout.reconcile(rows, { a = 40, b = 40, c = 201, gone = 2 }, 40)
        assert.same({ a = 40, b = 1, c = 2 }, positions)
        assert.are.equal("a", slots[40].key)
        assert.is_nil(positions.gone)
    end)

    it("moves only existing keys and does not change item data", function()
        local positions = { a = 1, b = 2, c = 3 }
        assert.same({ a = 2, b = 1, c = 3 }, Layout.move(rows, positions, 40, "a", 2))
        assert.same({ a = 40, b = 2, c = 3 }, Layout.move(rows, positions, 40, "a", 40))
        assert.is_nil(Layout.move(rows, positions, 40, "missing", 2))
        assert.is_nil(Layout.move(rows, positions, 40, "a", 41))
        assert.is_nil(Layout.move(rows, positions, 40, "a", 2.5))
        assert.same({ a = 1, b = 2, c = 3 }, positions)
    end)

    it("sorts by descending total weight or ascending name", function()
        assert.same({ a = 1, c = 2, b = 3 }, Layout.sort(rows, "weight"))
        assert.same({ b = 1, c = 2, a = 3 }, Layout.sort(rows, "name"))
        assert.is_nil(Layout.sort(rows, "unknown"))
        assert.are.equal("a", rows[1].key)
    end)
end
