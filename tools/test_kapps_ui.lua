-- Run from the repository root with LuaJIT. Checks the pure layout helpers of kapps_ui.
local stub = setmetatable({}, { __index = function(t, k) return function() return t end end })
package.loaded.device = { screen = { scaleBySize = function(_self, v) return v end } }
setmetatable(package.loaded, { __index = function(_t, name)
    if name:match("^ui/") or name:match("^ffi/") then return stub end
end })
G_reader_settings = { readSetting = function() return nil end }
package.path = "kapps.koplugin/?.lua;" .. package.path
local UI = require("kapps_ui")

local function same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
        if a[i][1] ~= b[i][1] or a[i][2] ~= b[i][2] then return false end
    end
    return true
end

-- Everything fits on one page.
assert(same(UI.paginate({ 10, 20, 30 }, 100), { { 1, 3 } }))
-- Items flow to the next page when the current one is full.
assert(same(UI.paginate({ 40, 40, 40, 40 }, 100), { { 1, 2 }, { 3, 4 } }))
-- An item taller than a page still gets a page of its own.
assert(same(UI.paginate({ 30, 150, 30 }, 100), { { 1, 1 }, { 2, 2 }, { 3, 3 } }))
-- No items: one empty page.
assert(same(UI.paginate({}, 100), { { 1, 0 } }))
-- Square corners from K-Studio remove every radius.
assert(UI.radius(12) == 12)
G_reader_settings.readSetting = function(_self, key) if key == "kapps_style" then return { square = true } end end
assert(UI.radius(12) == 0)
print("kapps_ui tests passed")
