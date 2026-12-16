--[[--
Apps: mini-app launcher for KOReader.

An app is a regular plugin whose _meta.lua has `kapp = true`. Optional fields:
  kapp_order   number used for ordering (lower first)
  kapp_version version text
  kapp_author  author
  kapp_icon    icon file inside the plugin folder (svg or png)
To open it, the launcher calls `onKAppLaunch()` on the plugin instance.

With SimpleUI installed, the screen opens inside its interface (top bar and
tab bar visible) through its BarInjection API, and "K-Apps" becomes available
as a tab.
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local InputDialog = require("ui/widget/inputdialog")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Screen = Device.screen

local ES = require("kapps_es")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate an English source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local SCREEN_NAME = "kapps_screen"
local ACTION_ID = "kapps_open"
local PINNED_KEY = "kapps_pinned"
local PREFS_KEY = "kapps_prefs"
local NEW_DAYS = 14
local MONTHS = { "ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic" }
local MONTHS_EN = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- ── Preferences ──────────────────────────────────────────────────────────

local function getPrefs()
    local p = G_reader_settings:readSetting(PREFS_KEY) or {}
    return {
        sort = p.sort or "default",        -- default | name | recent
        columns = p.columns or 4,          -- 3 | 4
        show_version = p.show_version == true,
    }
end

local function setPref(key, value)
    local p = G_reader_settings:readSetting(PREFS_KEY) or {}
    p[key] = value
    G_reader_settings:saveSetting(PREFS_KEY, p)
end

local function getPinned()
    return G_reader_settings:readSetting(PINNED_KEY) or {}
end

local function isPinned(name)
    for _k, n in ipairs(getPinned()) do
        if n == name then return true end
    end
    return false
end

local function setPinned(name, pinned)
    local list = {}
    for _k, n in ipairs(getPinned()) do
        if n ~= name then list[#list + 1] = n end
    end
    if pinned then list[#list + 1] = name end
    G_reader_settings:saveSetting(PINNED_KEY, list)
end

-- Name and description in the active language (decided at display time).
local function appTitle(app)
    if not isSpanish() and app.title_en and app.title_en ~= "" then return app.title_en end
    return app.title
end

local function appDesc(app)
    if not isSpanish() and app.description_en and app.description_en ~= "" then return app.description_en end
    return app.description
end

local function formatDate(ts)
    if not ts then return nil end
    local t = os.date("*t", ts)
    return string.format("%d %s %d", t.day, (isSpanish() and MONTHS or MONTHS_EN)[t.month], t.year)
end

-- ── Data ─────────────────────────────────────────────────────────────────

local function scanApps(launcher_dir)
    local apps, seen = {}, {}
    for _k, root in ipairs({ "plugins", DataStorage:getDataDir() .. "/plugins" }) do
        if lfs.attributes(root, "mode") == "directory" then
            for entry in lfs.dir(root) do
                local dir = root .. "/" .. entry
                if entry:match("%.koplugin$") and not seen[entry] then
                    seen[entry] = true
                    local ok, meta = pcall(dofile, dir .. "/_meta.lua")
                    if ok and type(meta) == "table" and meta.kapp then
                        local name = entry:gsub("%.koplugin$", "")
                        local icon = meta.kapp_icon and (dir .. "/" .. meta.kapp_icon)
                        if not (icon and lfs.attributes(icon, "mode") == "file") then
                            icon = launcher_dir .. "/icons/app.svg"
                        end
                        apps[#apps + 1] = {
                            name = name,
                            dir = dir,
                            title = meta.fullname or name,
                            description = meta.description,
                            title_en = meta.kapp_name_en,
                            description_en = meta.kapp_description_en,
                            version = meta.kapp_version,
                            author = meta.kapp_author,
                            icon = icon,
                            order = tonumber(meta.kapp_order) or 100,
                            installed = lfs.attributes(dir, "change") or 0,
                            pinned = isPinned(name),
                        }
                    elseif not ok then
                        logger.warn("kapps: could not read", dir, meta)
                    end
                end
            end
        end
    end
    return apps
end

local function filterAndSort(apps, filter, query, sort)
    local q = query and query ~= "" and query:lower() or nil
    local since = os.time() - NEW_DAYS * 86400
    local out = {}
    for _k, app in ipairs(apps) do
        local keep = true
        if filter == "pinned" then keep = app.pinned
        elseif filter == "new" then keep = app.installed >= since end
        if keep and q then
            local haystack = (appTitle(app) .. " " .. (appDesc(app) or "") .. " " .. (app.author or "")):lower()
            keep = haystack:find(q, 1, true) ~= nil
        end
        if keep then out[#out + 1] = app end
    end
    table.sort(out, function(a, b)
        if a.pinned ~= b.pinned then return a.pinned end
        if sort == "recent" and a.installed ~= b.installed then return a.installed > b.installed end
        if sort == "default" and a.order ~= b.order then return a.order < b.order end
        return appTitle(a):lower() < appTitle(b):lower()
    end)
    return out
end

-- ── Widgets ───────────────────────────────────────────────────────────────

local UIK = require("kapps_ui")
local px = UIK.px

-- Home-screen cell: icon tile and name, like a phone. Tap opens, hold shows details.
local function appCell(app, w, h, show_version, on_tap, on_hold)
    local theme = UIK.theme()
    local tile = math.min(w - px(20), px(w >= px(160) and 96 or 80), h - px(show_version and 56 or 40))
    local ratio = (theme.icon or 54) / 88
    local ring = app.pinned and Screen:scaleBySize(3) or 0
    local icon = ImageWidget:new{ file = app.icon, width = math.floor(tile * ratio), height = math.floor(tile * ratio),
        is_icon = true, alpha = true }
    local badge = FrameContainer:new{
        padding = 0, margin = 0, bordersize = ring, color = Blitbuffer.COLOR_BLACK,
        radius = UIK.radius(math.floor(tile / 4.5)), background = UIK.FILL,
        CenterContainer:new{ dimen = Geom:new{ w = tile - 2 * ring, h = tile - 2 * ring }, icon },
    }
    local group = VerticalGroup:new{ align = "center", badge, VerticalSpan:new{ width = px(8) },
        UIK.text(appTitle(app), w >= px(160) and 16 or 15, w - px(6), true),
    }
    if show_version and app.version then
        group[#group + 1] = UIK.text("v" .. app.version, 13, w - px(6), false, UIK.muted())
    end
    return UIK.tap(CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, group },
        function() on_tap(app) end, function() on_hold(app) end)
end

-- ── Screen ──────────────────────────────────────────────────────────────

local AppsScreen = InputContainer:extend{
    name = SCREEN_NAME,
    covers_fullscreen = true,
    launcher = nil,
}

function AppsScreen:onSwipe(_arg, ges)
    if self.detail then return false end
    local step = ges.direction == "west" and 1 or ges.direction == "east" and -1
    if not step then return false end
    local page = self.page + step
    if page >= 1 and page <= self.pages then
        self.page = page
        self:refresh()
    end
    return true
end

function AppsScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events.Swipe = { GestureRange:new{ ges = "swipe", range = self.dimen } }
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.filter = "all"
    self.query = ""
    self.page = 1
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        self:buildContent(),
    }
    self[1] = self.body
end

-- Usable height: between SimpleUI's top bar and tab bar, if present.
function AppsScreen:contentHeight()
    return UIK.contentHeight(self.launcher.with_bars)
end

function AppsScreen:refresh()
    self.body[1] = self:buildContent()
    UIManager:setDirty(self, "ui")
end

-- Search field: a gray pill that opens the keyboard; shows the query and a clear button.
function AppsScreen:searchBar(w)
    local h = px(44)
    local searching = self.query ~= ""
    local row = HorizontalGroup:new{ align = "center",
        HorizontalSpan:new{ width = px(14) }, UIK.icon("appbar.search", px(24)), HorizontalSpan:new{ width = px(10) },
        UIK.text(searching and self.query or _("Search apps"), 16, w - px(110), searching,
            searching and Blitbuffer.COLOR_BLACK or UIK.muted()),
    }
    -- The search target stops where the clear button starts, so both taps work.
    local field = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
        FrameContainer:new{
            padding = 0, margin = 0, bordersize = 0, radius = UIK.radius(math.floor(h / 2)), background = UIK.FILL,
            LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, row },
        },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h },
            UIK.tap(UIK.box(w - (searching and h or 0), h, UIK.vspace(0)), function() self:askSearch() end) },
    }
    if searching then
        field[3] = RightContainer:new{ dimen = Geom:new{ w = w, h = h },
            UIK.iconButton("close", function() self.query = ""; self.page = 1; self:refresh() end, h) }
    end
    return field
end

function AppsScreen:subtitle(count, shown)
    local n = self.filter == "all" and self.query == "" and count or shown
    local apps = n == 1 and _("1 app") or string.format(_("%d apps"), n)
    if self.filter == "pinned" then return string.format(_("Pinned · %s"), apps) end
    if self.filter == "new" then return string.format(_("New · %s"), apps) end
    return apps
end

function AppsScreen:buildContent()
    local w, h = Screen:getWidth(), self:contentHeight()
    local side = UIK.SIDE
    local inner_w = w - 2 * side
    local all = scanApps(self.launcher.path)
    local detail = self.detail
    if detail then
        for _k, app in ipairs(all) do if app.name == detail then return self:buildDetails(app, w, h) end end
        self.detail = nil
    end
    local prefs = getPrefs()
    local apps = filterAndSort(all, self.filter, self.query, prefs.sort)

    local header = UIK.header{
        title = "K-Apps", subtitle = self:subtitle(#all, #apps), width = inner_w,
        back = not self.launcher.with_bars and function() self:onClose() end or nil,
        action = { icon = "plus", callback = function() self.launcher:openStore(self) end },
        menu = function() self:showSettings() end,
    }
    local top = VerticalGroup:new{ align = "left", header, self:searchBar(inner_w), VerticalSpan:new{ width = px(12) } }

    -- Paginated grid.
    local footer_h = UIK.PAGER_H
    local grid_h = h - top:getSize().h - footer_h
    local cols = prefs.columns
    local cell_w = math.floor(inner_w / cols)
    local row_h = px(cols >= 4 and 136 or 160) + (prefs.show_version and px(14) or 0)
    local rows = math.max(1, math.floor(grid_h / row_h))
    local cell_h = math.floor(grid_h / rows)
    local per_page = rows * cols
    local pages = math.max(1, math.ceil(#apps / per_page))
    self.pages = pages
    self.page = math.min(math.max(1, self.page), pages)

    local grid = VerticalGroup:new{ align = "left" }
    if #apps == 0 then
        local msg, button
        if #all == 0 then
            msg = _("No apps installed yet.")
            button = { text = _("Add apps"), callback = function() self.launcher:openStore(self) end }
        elseif self.query ~= "" then
            msg = string.format(_("No app matches «%s»."), self.query)
        elseif self.filter == "pinned" then
            msg = _("You have no pinned apps.\n\nLong-press an app and choose «Pin to top».")
        else
            msg = string.format(_("No apps installed in the last %d days."), NEW_DAYS)
        end
        if self.filter ~= "all" then
            button = { text = _("Show all apps"), style = "secondary",
                callback = function() self.filter = "all"; self.page = 1; self:refresh() end }
        end
        grid[1] = UIK.empty(inner_w, grid_h, msg, self.launcher.path .. "/icons/apps.svg", button)
    else
        local first = (self.page - 1) * per_page + 1
        local row
        for i = first, math.min(#apps, first + per_page - 1) do
            if (i - first) % cols == 0 then
                row = HorizontalGroup:new{}
                grid[#grid + 1] = row
            end
            row[#row + 1] = appCell(apps[i], cell_w, cell_h, prefs.show_version,
                function(app) self.launcher:openApp(app) end,
                function(app) self:showDetails(app) end)
        end
    end

    -- Footer: page dots, or a hint when everything fits.
    local footer
    if pages > 1 then
        footer = UIK.pager(inner_w, self.page, pages, function(step)
            self.page = self.page + step
            self:refresh()
        end)
    else
        footer = UIK.box(inner_w, footer_h, UIK.text(#apps > 0 and _("Long-press an app to see its details") or " ",
            14, inner_w, false, UIK.muted()))
    end

    return FrameContainer:new{
        width = w, height = h,
        padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            top,
            grid,
            VerticalSpan:new{ width = math.max(0, grid_h - grid:getSize().h) },
            footer,
        },
    }
end

function AppsScreen:showDetails(app)
    self.detail = app.name
    self:refresh()
end

-- App details: like a phone's app info page.
function AppsScreen:buildDetails(app, w, h)
    local side = UIK.SIDE
    local inner = w - 2 * side
    local launcher = self.launcher
    local function back() self.detail = nil; self:refresh() end
    local header = UIK.header{ title = "", width = inner, back = back, menu = function()
        UIK.menu(appTitle(app), {
            { text = app.pinned and _("Unpin from top") or _("Pin to top"), callback = function()
                setPinned(app.name, not app.pinned)
                self:refresh()
            end },
            { text = _("Delete"), callback = function() launcher:confirmDelete(self, app) end },
        })
    end }
    local tile = px(88)
    local by = {}
    if app.author then by[#by + 1] = string.format(_("by %s"), app.author) end
    if app.version then by[#by + 1] = "v" .. app.version end
    local text_w = inner - tile - px(16)
    local identity = HorizontalGroup:new{ align = "center",
        UIK.tile(app.icon, tile, app.pinned),
        HorizontalSpan:new{ width = px(16) },
        VerticalGroup:new{ align = "left",
            UIK.text(appTitle(app), 24, text_w, true),
            UIK.text(table.concat(by, " · "), 15, text_w, false, UIK.muted()),
            app.pinned and UIK.text(_("Pinned app"), 15, text_w, true) or VerticalSpan:new{ width = 0 },
        },
    }
    local group = VerticalGroup:new{ align = "left", header, VerticalSpan:new{ width = px(8) }, identity,
        VerticalSpan:new{ width = px(20) },
        UIK.button(_("Open"), inner, function() back(); launcher:openApp(app) end),
        VerticalSpan:new{ width = px(8) },
    }
    local desc = appDesc(app)
    if desc and desc ~= "" then
        group[#group + 1] = UIK.section(_("About this app"), inner)
        group[#group + 1] = UIK.paragraph(desc, 17, inner)
        group[#group + 1] = VerticalSpan:new{ width = px(8) }
    end
    local date = formatDate(app.installed)
    if date then group[#group + 1] = UIK.row({ title = _("Installed on"), value = date, divider = false }, inner) end
    return FrameContainer:new{
        width = w, height = h, padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE, group,
    }
end

function AppsScreen:askSearch()
    local dialog
    dialog = InputDialog:new{
        title = _("Search apps"),
        input = self.query,
        input_hint = _("Name, description or author"),
        buttons = { {
            {
                text = _("Cancel"), id = "close",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = _("Search"), is_enter_default = true,
                callback = function()
                    self.query = (dialog:getInputText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
                    self.page = 1
                    UIManager:close(dialog)
                    self:refresh()
                end,
            },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function AppsScreen:showSettings()
    local prefs = getPrefs()
    local lang = G_reader_settings:readSetting("kapps_language") or "auto"
    local function apply(fn)
        return function() fn(); self.page = 1; self:refresh() end
    end
    local function pref(key, value) return apply(function() setPref(key, value) end) end
    local function filter(f) return apply(function() self.filter = f end) end
    local function language(v) return apply(function() G_reader_settings:saveSetting("kapps_language", v) end) end
    UIK.menu(_("Apps settings"), {
        { text = _("All apps"), checked = self.filter == "all", callback = filter("all") },
        { text = _("Pinned apps"), checked = self.filter == "pinned", callback = filter("pinned") },
        { text = string.format(_("Installed in the last %d days"), NEW_DAYS), checked = self.filter == "new", callback = filter("new") },
        { text = _("Recommended order"), checked = prefs.sort == "default", callback = pref("sort", "default") },
        { text = _("Alphabetical order"), checked = prefs.sort == "name", callback = pref("sort", "name") },
        { text = _("Recently installed first"), checked = prefs.sort == "recent", callback = pref("sort", "recent") },
        { text = _("3 columns"), checked = prefs.columns == 3, callback = pref("columns", 3) },
        { text = _("4 columns"), checked = prefs.columns == 4, callback = pref("columns", 4) },
        { text = _("Show version"), checked = prefs.show_version, callback = pref("show_version", not prefs.show_version) },
        { text = _("KOReader language"), checked = lang == "auto", callback = language("auto") },
        { text = "Español", checked = lang == "es", callback = language("es") },
        { text = "English", checked = lang == "en", callback = language("en") },
    })
end

function AppsScreen:onClose()
    if self.detail then
        self.detail = nil
        self:refresh()
        return true
    end
    UIManager:close(self)
    return true
end

-- ── Plugin ────────────────────────────────────────────────────────────────

local KApps = WidgetContainer:extend{
    name = "kapps",
    is_doc_only = false,
}

function KApps:init()
    Dispatcher:registerAction(ACTION_ID, {
        category = "none", event = "KAppsOpen", title = "K-Apps", general = true,
    })
    self.ui.menu:registerToMainMenu(self)
    -- Register now, not in nextTick: SimpleUI removes tabs whose action it does
    -- not know when it starts, and KOReader starts plugins in folder order
    -- (kapps before simpleui).
    self:registerWithSimpleUI()
end

function KApps:registerWithSimpleUI()
    local ok, QA = pcall(require, "features/sui_quickactions")
    if not (ok and type(QA) == "table" and QA.register) then return end
    QA.register{
        id = ACTION_ID,
        label = "K-Apps",
        icon = self.path .. "/icons/apps.svg",
        kind = "navigate",
        execute = function() self:onKAppsOpen() end,
    }
    local ok_ui, UI = pcall(require, "infra/sui_core")
    if ok_ui and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kapps",
            widget_name = SCREEN_NAME,
            active_action_id = ACTION_ID,
            is_pageable = false,
        }
        UI.BarInjection.register{
            id = "kapps_store",
            widget_name = "kapps_store_screen",
            active_action_id = ACTION_ID,
            is_pageable = false,
        }
        self.with_bars = true
    end
end

function KApps:addToMainMenu(menu_items)
    menu_items.kapps = {
        text = "K-Apps",
        sorting_hint = "tools",
        callback = function() self:onKAppsOpen() end,
    }
end

function KApps:onKAppsOpen()
    -- If already open (e.g. when tapping the tab again), do not duplicate it.
    if self.screen and UIManager:isWidgetShown(self.screen) then return true end
    -- Apply one pending Manager change while KOReader owns its live settings.
    local path=require("datastorage"):getSettingsDir().."/kapps-manager.json"
    local file=io.open(path,"rb")
    if file then
        local raw=file:read(4096)
        file:close()
        local ok,c=pcall(require("json").decode,raw)
        if ok and type(c)=="table" then
            if c.columns==3 or c.columns==4 then setPref("columns",c.columns) end
            if c.sort=="default" or c.sort=="name" or c.sort=="recent" then setPref("sort",c.sort) end
            if type(c.versions)=="boolean" then setPref("show_version",c.versions) end
            if c.language=="auto" or c.language=="es" or c.language=="en" then
                G_reader_settings:saveSetting("kapps_language",c.language)
            end
            os.remove(path)
        end
    end
    self.screen = AppsScreen:new{ launcher = self }
    UIManager:show(self.screen)
    return true
end

function KApps:openStore(screen)
    local StoreScreen = require("kapps_store")
    UIManager:show(StoreScreen:new{
        launcher = self,
        scan = function() return scanApps(self.path) end,
        on_close = function() screen:refresh() end,
    })
end

function KApps:openApp(app)
    local instance = self.ui[app.name]
    if not (instance and instance.onKAppLaunch) then
        UIManager:show(InfoMessage:new{
            text = string.format(_("«%s» is not enabled. Enable it in Plugin management and restart KOReader."), appTitle(app)),
        })
        return
    end
    local ok, err = pcall(instance.onKAppLaunch, instance)
    if not ok then
        logger.err("kapps: failed to open", app.name, err)
        UIManager:show(InfoMessage:new{ text = string.format(_("«%s» failed to open."), appTitle(app)) })
    end
end

function KApps:confirmDelete(screen, app)
    UIManager:show(ConfirmBox:new{
        text = string.format(_("Delete «%s»?\n\nIts folder will be removed from the Kindle. This cannot be undone."), appTitle(app)),
        ok_text = _("Delete"),
        ok_callback = function()
            local ok, err = pcall(ffiUtil.purgeDir, app.dir)
            if not ok or lfs.attributes(app.dir, "mode") then
                logger.err("kapps: could not delete", app.dir, err)
                UIManager:show(InfoMessage:new{ text = string.format(_("Could not delete «%s»."), appTitle(app)) })
                return
            end
            setPinned(app.name, false)
            screen:refresh()
            UIManager:askForRestart(string.format(_("«%s» has been deleted. Restart KOReader to finish removing it."), appTitle(app)))
        end,
    })
end

return KApps
