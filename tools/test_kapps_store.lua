-- Run from the repository root with LuaJIT. Checks the store's one action per app
-- and its ⋯ menu, with KOReader modules stubbed out.
local stub = setmetatable({}, { __index = function(t, k) return function() return t end end })
local Class = {}
function Class:extend(o) o = o or {}; o.__index = o; return setmetatable(o, { __index = self }) end
function Class:new(o) return setmetatable(o or {}, self) end
Class.__index = Class
local closed
local known = {
    device = { screen = { scaleBySize = function(_self, v) return v end } },
    ["ui/widget/container/inputcontainer"] = Class,
    ["ui/uimanager"] = { close = function(_self, w) closed = w end },
    datastorage = { getDataDir = function() return "data" end },
}
setmetatable(package.loaded, { __index = function(_t, name)
    if known[name] then return known[name] end
    if not name:match("^kapps") then return stub end
end })
G_reader_settings = { readSetting = function(_self, key) if key == "kapps_language" then return "en" end end }
package.path = "kapps.koplugin/?.lua;" .. package.path
local Store = require("kapps_store")

local opened, deleting, installing, loads
local store = Store:new{
    installed = {
        kappold = { id = "kappold", version = "1.0" },
        kappnew = { id = "kappnew", version = "2.0" },
        kapps = { id = "kapps", version = "2.0" },
    },
    catalog = {},
    launcher = {
        openApp = function(_self, item) opened = item end,
        confirmDelete = function(_self, _screen, item) deleting = item end,
    },
}
function store:install(app) installing = app.id end
function store:load() loads = true end

-- Not installed: Install, in a quiet pill.
local text, callback, strong = store:primaryAction{ id = "kappnone", version = "1.0" }
assert(text == "Install" and not strong)
callback()
assert(installing == "kappnone")
-- An older copy installed: Update, in the black pill.
text, callback, strong = store:primaryAction{ id = "kappold", version = "1.1" }
assert(text == "Update" and strong)
callback()
assert(installing == "kappold")
-- Up to date: Open closes the store and opens the app from the launcher.
text, callback = store:primaryAction{ id = "kappnew", version = "2.0" }
assert(text == "Open")
callback()
assert(closed == store and opened == store.installed.kappnew)
-- The launcher itself cannot be opened from the store.
assert(store:primaryAction{ id = "kapps", version = "2.0" } == nil)

-- Tapping a row (outside its pill) opens the app's details.
local UI = require("kapps_ui")
local row
UI.row = function(spec) row = spec; return {} end
UI.pill = function(text, callback) return { text = text, callback = callback } end
local refreshed
function store:refresh() refreshed = true end
store.launcher.path = "kapps.koplugin"
store:row({ id = "kappnew", version = "2.0", name_en = "New" }, 400)
assert(row.title == "New" and row.trailing.text == "Open" and not store.detail)
row.on_tap()
assert(store.detail == "kappnew" and refreshed)
store.detail = nil

-- ⋯ menu: Refresh on the lists, Uninstall in an installed app's details.
local items = store:menu()
assert(#items == 1 and items[1].text == "Refresh the list")
items[1].callback()
assert(loads)
store.catalog.kappnew = { id = "kappnew" }
row.on_tap()
items = store:menu()
assert(items[1].text == "Uninstall")
items[1].callback()
assert(deleting == store.installed.kappnew)
-- The launcher's details never offer Uninstall.
store.catalog.kapps = { id = "kapps" }
store.detail = "kapps"
assert(store:menu()[1].text == "Refresh the list")
print("kapps_store tests passed")
