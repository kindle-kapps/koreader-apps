-- Run from the repository root with LuaJIT. Checks the pure layout helpers of kapps_ui.
local stub = setmetatable({}, { __index = function(t, k) return function() return t end end })
package.loaded.device = {
    screen = { scaleBySize = function(_self, v) return v end, getWidth = function() return 600 end,
        getHeight = function() return 800 end },
    hasKeys = function() return true end, input = { group = { Back = { "Back" } } },
}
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
-- A zero-height item does not let the next one share a full page.
assert(same(UI.paginate({ 0, 150 }, 100), { { 1, 1 }, { 2, 2 } }))
-- No items: one empty page.
assert(same(UI.paginate({}, 100), { { 1, 0 } }))
-- Square corners from K-Studio remove every radius.
assert(UI.radius(12) == 12)
G_reader_settings.readSetting = function(_self, key) if key == "kapps_style" then return { square = true } end end
assert(UI.radius(12) == 0)
-- Section labels uppercase accented letters too.
assert(UI.upper("Lo más leído, año") == "LO MÁS LEÍDO, AÑO")

-- Panel: entries keep their own kind, and Back leaves a sub-view before closing.
local closed
local Class = {}
function Class:extend(o) o = o or {}; o.__index = o; return setmetatable(o, { __index = self }) end
function Class:new(o) return setmetatable(o or {}, self) end
Class.__index = Class
package.loaded["ui/widget/container/inputcontainer"] = Class
package.loaded["ui/uimanager"] = { close = function(_self, w) closed = w end }
local Panel = require("kapps_panel")
assert(Panel.version >= 2 and Panel.ui == UI)
local p = Panel:new{ rows = {}, ges_events = {}, key_events = {} }
-- On devices with keys, Back is bound to GoBack.
p:init()
assert(p.key_events.GoBack and p.key_events.GoBack[1][1][1] == "Back")
local spec = { title = "Reading", value = "50%" }
p:item(spec)
p:hero(spec)
assert(p.rows[1].kind == "item" and p.rows[2].kind == "hero" and p.rows[2].spec == spec and spec.kind == nil)
local backs = 0
p:back(function() backs = backs + 1; p.on_back = nil end)
assert(p:onGoBack() and backs == 1 and not closed)
assert(p:onGoBack() and closed == p)
print("kapps_ui tests passed")
