-- Compile every Lua declared in the resource manifest, without executing the resource.
local root = ""
local files = {
    "open77.lua",
    "config.lua",
    "server/util.lua",
    "server/storage.lua",
    "server/inventory.lua",
    "server/weapons.lua",
    "server/stash.lua",
    "server/catalogue.lua",
    "server/actions.lua",
    "server/commands.lua",
    "server/main.lua",
    "server/version.lua",
    "client/main.lua",
    "client/modules/catalogue.lua",
    "client/modules/locale.lua",
    "client/modules/target.lua",
    "client/modules/ui.lua",
    "client/modules/grid.lua",
    "client/modules/stash_grid.lua",
    "client/modules/layout.lua",
    "client/modules/preferences.lua",
}

describe("inventory Lua syntax", function()
    for _, path in ipairs(files) do
        it("compiles " .. path, function()
            local chunk, err = loadfile(root .. path)
            assert.is_function(chunk, err)
        end)
    end
end)
