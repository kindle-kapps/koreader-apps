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
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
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
local IconButton = require("ui/widget/iconbutton")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local InputDialog = require("ui/widget/inputdialog")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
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
    local lang = G_reader_settings:readSetting("language") or "en"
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
        columns = p.columns or 3,          -- 3 | 4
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

local function svgIcon(file, size)
    return ImageWidget:new{
        file = file, width = size, height = size,
        is_icon = true, alpha = true,
    }
end

-- One grid cell: icon, name and a small line.
local AppCell = InputContainer:extend{
    app = nil, width = nil, height = nil, show_version = true,
    on_tap = nil, on_hold = nil,
}

local function px(n) return Screen:scaleBySize(n) end

local captions = {
    kapphoy = "PC monitor",
    kappprensa = "News and magazines",
    kappreposo = "Sleep screen",
    kappcalc = "Calculator",
    kappmines = "Minesweeper",
    kappdoom = "Action game",
    kappbattery = "Battery and CPU",
    kappwrapped = "Year in books",
    kappdesk = "Daily overview",
    kappstorage = "File manager",
    kapptransfer = "Send books",
    kappbackup = "Backups",
    kapptodo = "Tasks and habits",
    kappcalendar = "Calendar",
    kappquotes = "Highlights",
    kapprandom = "Pick a book",
    kappdiagnostics = "Device tests",
    kapplogs = "System logs",
    kappfonts = "Typefaces",
    kappclipboard = "Clipboard",
    kapppet = "Reading pet",
    kappmagic = "Cards and decks",
    kappstudio = "Themes and icons",
}

function AppCell:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
        Hold = { GestureRange:new{ ges = "hold", range = function() return self.dimen end } },
    }
    local theme = G_reader_settings:readSetting("kapps_style") or {}
    local compact = self.width < px(155)
    local border = self.app.pinned and Size.border.thick or Size.border.thin
    local w, h = self.width - 2 * border, self.height - 2 * border
    local sub = captions[self.app.name] and _(captions[self.app.name]) or self.app.author or ""
    if self.show_version and self.app.version then sub = "v" .. self.app.version end
    local text = VerticalGroup:new{
        align = "center",
        TextWidget:new{
            text = appTitle(self.app), face = Font:getFace("cfont", compact and 15 or 18),
            bold = true, max_width = w - px(8),
        },
        VerticalSpan:new{ width = px(2) },
        TextWidget:new{
            text = sub, face = Font:getFace("cfont", compact and 13 or 15),
            max_width = w - px(8),
            fgcolor = theme.contrast and Blitbuffer.COLOR_BLACK or Blitbuffer.Color8(85),
        },
    }
    local tile = math.min(px(compact and 72 or 88), h - text:getSize().h - px(22))
    local icon = math.min(px(theme.icon or (compact and 46 or 58)), tile - px(8))
    local pinned = self.app.pinned
    local badge = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0,
        radius = theme.square and 0 or math.floor(tile / 4),
        background = pinned and Blitbuffer.COLOR_BLACK or Blitbuffer.Color8(238),
        CenterContainer:new{
            dimen = Geom:new{ w = tile, h = tile },
            svgIcon(self.app.icon, icon),
        },
    }
    if pinned then
        badge.background = Blitbuffer.COLOR_WHITE
        badge.invert = true
    end
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = border,
        color = (pinned or theme.contrast) and Blitbuffer.COLOR_BLACK or Blitbuffer.Color8(187),
        radius = theme.square and 0 or Size.radius.window,
        CenterContainer:new{
            dimen = Geom:new{ w = w, h = h },
            VerticalGroup:new{ align = "center", badge, VerticalSpan:new{ width = px(9) }, text },
        },
    }
end

function AppCell:onTap() self.on_tap(self.app); return true end
function AppCell:onHold() self.on_hold(self.app); return true end

local Chip = InputContainer:extend{}
function Chip:init()
    self.dimen = Geom:new{ w = self.width, h = px(42) }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
    }
    local b = Size.border.thin
    self[1] = FrameContainer:new{
        bordersize = b, padding = 0, margin = 0, radius = Size.radius.button,
        color = self.selected and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY,
        background = self.selected and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE,
        CenterContainer:new{
            dimen = Geom:new{ w = self.width - 2 * b, h = self.dimen.h - 2 * b },
            TextWidget:new{
                text = self.text, face = Font:getFace("cfont", 16), bold = true,
                max_width = self.width - px(10),
                fgcolor = self.selected and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK,
            },
        },
    }
end

function Chip:onTap() self.callback(); return true end

local function chip(text, selected, callback, width)
    return Chip:new{ text = text, selected = selected, callback = callback, width = width }
end

-- ── Screen ──────────────────────────────────────────────────────────────

local AppsScreen = InputContainer:extend{
    name = SCREEN_NAME,
    covers_fullscreen = true,
    launcher = nil,
}

function AppsScreen:onSwipe(_arg, ges)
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
    if self.launcher.with_bars then
        local ok, UI = pcall(require, "infra/sui_core")
        if ok and UI.getContentHeight then return UI.getContentHeight() end
    end
    return Screen:getHeight()
end

function AppsScreen:refresh()
    self.body[1] = self:buildContent()
    UIManager:setDirty(self, "ui")
end

function AppsScreen:buildContent()
    local w, h = Screen:getWidth(), self:contentHeight()
    local prefs = getPrefs()
    local side = px(16)
    local inner_w = w - 2 * side
    local all = scanApps(self.launcher.path)
    local apps = filterAndSort(all, self.filter, self.query, prefs.sort)

    -- Header: title and counter on the left; add, search and settings on the right.
    local icon_sz = Screen:scaleBySize(34)
    local actions = HorizontalGroup:new{ align = "center",
        chip(_("Store"), false, function() self.launcher:openStore(self) end, px(104)),
        HorizontalSpan:new{ width = px(10) },
        IconButton:new{
            icon = "appbar.search", width = icon_sz, height = icon_sz,
            padding = Size.padding.default,
            callback = function() self:askSearch() end,
        },
        IconButton:new{
            icon = "appbar.settings", width = icon_sz, height = icon_sz,
            padding = Size.padding.default,
            callback = function() self:showSettings() end,
        },
    }
    if not self.launcher.with_bars then
        actions[#actions + 1] = IconButton:new{
            icon = "close", width = icon_sz, height = icon_sz,
            padding = Size.padding.default,
            callback = function() self:onClose() end,
        }
    end
    local header_h = px(66)
    local count = #all
    local header = OverlapGroup:new{
        dimen = Geom:new{ w = inner_w, h = header_h },
        LeftContainer:new{
            dimen = Geom:new{ w = inner_w, h = header_h },
            VerticalGroup:new{
                align = "left",
                TextWidget:new{ text = "K-Apps", face = Font:getFace("cfont", 28), bold = true },
                TextWidget:new{
                    text = count == 1 and _("1 app installed") or string.format(_("%d apps installed"), count),
                    face = Font:getFace("x_smallinfofont"),
                    fgcolor = Blitbuffer.COLOR_DARK_GRAY,
                },
            },
        },
        RightContainer:new{ dimen = Geom:new{ w = inner_w, h = header_h }, actions },
    }

    -- Filters.
    local chip_w = math.floor((inner_w - 2 * Screen:scaleBySize(8)) / 3)
    local function setFilter(f)
        return function() self.filter = f; self.page = 1; self:refresh() end
    end
    local filters = HorizontalGroup:new{
        chip(_("All"), self.filter == "all", setFilter("all"), chip_w),
        HorizontalSpan:new{ width = Screen:scaleBySize(8) },
        chip(_("Pinned"), self.filter == "pinned", setFilter("pinned"), chip_w),
        HorizontalSpan:new{ width = Screen:scaleBySize(8) },
        chip(_("New"), self.filter == "new", setFilter("new"), chip_w),
    }

    local top = VerticalGroup:new{
        align = "left",
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        header,
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        filters,
    }
    if self.query ~= "" then
        top[#top + 1] = VerticalSpan:new{ width = Screen:scaleBySize(8) }
        top[#top + 1] = chip(string.format(_("Searching «%s»   ✕"), self.query), true, function()
            self.query = ""; self.page = 1; self:refresh()
        end, inner_w)
    end
    top[#top + 1] = VerticalSpan:new{ width = Screen:scaleBySize(10) }

    -- Paginated grid.
    local footer_h = Screen:scaleBySize(54)
    local grid_h = h - top:getSize().h - footer_h
    local cols = prefs.columns
    local gutter = px(10)
    local cell_w = math.floor((inner_w - gutter * (cols - 1)) / cols)
    local rows = math.max(1, math.floor((grid_h + gutter) / px(cols >= 4 and 143 or 158)))
    local cell_h = math.floor((grid_h - (rows - 1) * gutter) / rows)
    local per_page = rows * cols
    local pages = math.max(1, math.ceil(#apps / per_page))
    self.pages = pages
    self.page = math.min(math.max(1, self.page), pages)

    local grid = VerticalGroup:new{ align = "left" }
    if #apps == 0 then
        local msg
        if count == 0 then
            msg = _("No apps installed yet.\n\nCopy an app folder into koreader/plugins and restart KOReader.")
        elseif self.query ~= "" then
            msg = string.format(_("No app matches «%s»."), self.query)
        elseif self.filter == "pinned" then
            msg = _("You have no pinned apps.\n\nLong-press an app and choose «Pin to top».")
        else
            msg = string.format(_("No apps installed in the last %d days."), NEW_DAYS)
        end
        grid[1] = CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = grid_h },
            TextBoxWidget:new{
                text = msg, face = Font:getFace("cfont", 18),
                width = math.floor(inner_w * 0.85), alignment = "center",
            },
        }
    else
        local first = (self.page - 1) * per_page + 1
        local row
        for i = first, math.min(#apps, first + per_page - 1) do
            if (i - first) % cols == 0 then
                row = HorizontalGroup:new{}
                if #grid > 0 then grid[#grid + 1] = VerticalSpan:new{ width = gutter } end
                grid[#grid + 1] = row
            else
                row[#row + 1] = HorizontalSpan:new{ width = gutter }
            end
            row[#row + 1] = AppCell:new{
                app = apps[i], width = cell_w, height = cell_h,
                show_version = prefs.show_version,
                on_tap = function(app) self.launcher:openApp(app) end,
                on_hold = function(app) self.launcher:showDetails(self, app) end,
            }
        end
    end

    -- Footer: pages or a hint.
    local footer
    if pages > 1 then
        local nav_w = Screen:scaleBySize(64)
        footer = HorizontalGroup:new{
            Button:new{
                text = "‹", width = nav_w, bordersize = 0, text_font_size = 26,
                enabled = self.page > 1,
                callback = function() self.page = self.page - 1; self:refresh() end,
            },
            TextWidget:new{
                text = string.format("  %d / %d  ", self.page, pages),
                face = Font:getFace("smallinfofont"),
            },
            Button:new{
                text = "›", width = nav_w, bordersize = 0, text_font_size = 26,
                enabled = self.page < pages,
                callback = function() self.page = self.page + 1; self:refresh() end,
            },
        }
    else
        footer = TextWidget:new{
            text = #apps > 0 and _("Long-press an app to see its details") or " ",
            face = Font:getFace("x_smallinfofont"),
            fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        }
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
            CenterContainer:new{ dimen = Geom:new{ w = inner_w, h = footer_h }, footer },
        },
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
    local function mark(on, text) return (on and "✓ " or "    ") .. text end
    local dialog
    local function set(key, value)
        return function()
            setPref(key, value)
            UIManager:close(dialog)
            self.page = 1
            self:refresh()
        end
    end
    local lang = G_reader_settings:readSetting("kapps_language") or "auto"
    local function setLang(value)
        return function()
            G_reader_settings:saveSetting("kapps_language", value)
            UIManager:close(dialog)
            self.page = 1
            self:refresh()
        end
    end
    dialog = ButtonDialog:new{
        title = _("Apps settings"),
        title_align = "center",
        buttons = {
            { { text = mark(prefs.sort == "default", _("Recommended order")), align = "left", callback = set("sort", "default") } },
            { { text = mark(prefs.sort == "name", _("Alphabetical order")), align = "left", callback = set("sort", "name") } },
            { { text = mark(prefs.sort == "recent", _("Recently installed first")), align = "left", callback = set("sort", "recent") } },
            {
                { text = mark(prefs.columns == 3, _("3 columns")), callback = set("columns", 3) },
                { text = mark(prefs.columns == 4, _("4 columns")), callback = set("columns", 4) },
            },
            { { text = mark(lang == "auto", _("KOReader language")), align = "left", callback = setLang("auto") } },
            {
                { text = mark(lang == "es", "Español"), callback = setLang("es") },
                { text = mark(lang == "en", "English"), callback = setLang("en") },
            },
            { { text = mark(prefs.show_version, _("Show version")), align = "left", callback = set("show_version", not prefs.show_version) } },
        },
    }
    UIManager:show(dialog)
end

function AppsScreen:onClose()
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

function KApps:showDetails(screen, app)
    local lines = { appTitle(app), "" }
    local by = {}
    if app.version then by[#by + 1] = string.format(_("Version %s"), app.version) end
    if app.author then by[#by + 1] = string.format(_("by %s"), app.author) end
    if #by > 0 then lines[#lines + 1] = table.concat(by, " · ") end
    local date = formatDate(app.installed)
    if date then lines[#lines + 1] = string.format(_("Installed on %s"), date) end
    local desc = appDesc(app)
    if desc and desc ~= "" then
        lines[#lines + 1] = ""
        lines[#lines + 1] = desc
    end

    local dialog
    dialog = ButtonDialog:new{
        title = table.concat(lines, "\n"),
        title_align = "left",
        buttons = {
            { {
                text = _("Open"),
                callback = function()
                    UIManager:close(dialog)
                    self:openApp(app)
                end,
            } },
            {
                {
                    text = app.pinned and _("Unpin from top") or _("Pin to top"),
                    callback = function()
                        UIManager:close(dialog)
                        setPinned(app.name, not app.pinned)
                        screen:refresh()
                    end,
                },
                {
                    text = _("Delete"),
                    callback = function()
                        UIManager:close(dialog)
                        self:confirmDelete(screen, app)
                    end,
                },
            },
        },
    }
    UIManager:show(dialog)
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
