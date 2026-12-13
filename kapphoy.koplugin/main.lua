--[[--
Today: daily summary screen for the Apps launcher.
Data: clock, battery, last book (DocSettings) and time read today
(statistics.sqlite3 from the statistics plugin, read-only).
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local DocSettings = require("docsettings")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local ProgressWidget = require("ui/widget/progresswidget")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Screen = Device.screen

local ES = require("kapphoy_es")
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

local DAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local MONTHS = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
    "agosto", "septiembre", "octubre", "noviembre", "diciembre" }
local DAYS_EN = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS_EN = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }

local function todayStats()
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not lfs.attributes(db, "mode") then return nil end
    local t = os.date("*t")
    local midnight = os.time{ year = t.year, month = t.month, day = t.day, hour = 0 }
    local ok, seconds, pages = pcall(function()
        local SQ3 = require("lua-ljsqlite3/init")
        local conn = SQ3.open(db)
        local where = string.format(" FROM page_stat_data WHERE start_time >= %d", midnight)
        local s = conn:rowexec("SELECT COALESCE(SUM(duration), 0)" .. where)
        local p = conn:rowexec("SELECT COUNT(*)" .. where)
        conn:close()
        return tonumber(s) or 0, tonumber(p) or 0
    end)
    if not ok then
        logger.warn("kapphoy: statistics not available", seconds)
        return nil
    end
    return seconds, pages
end

local function currentBook(ui)
    local file, settings
    if ui.document and ui.doc_settings then
        file, settings = ui.document.file, ui.doc_settings
    else
        file = G_reader_settings:readSetting("lastfile")
        if not (file and lfs.attributes(file, "mode") == "file") then
            -- The last file may have been moved or deleted: use the newest one in the history.
            file = nil
            local ok, hist = pcall(function() return require("readhistory").hist end)
            for _k, e in ipairs(ok and hist or {}) do
                if e.file and lfs.attributes(e.file, "mode") == "file" then file = e.file; break end
            end
            if not file then return nil end
        end
        settings = DocSettings:open(file)
    end
    local props = settings:readSetting("doc_props") or {}
    local title = props.title
    if not title or title == "" then
        title = file:match("([^/]+)$"):gsub("%.[^.]+$", "")
    end
    return {
        title = title,
        authors = props.authors,
        percent = settings:readSetting("percent_finished"),
    }
end

local function duration(seconds)
    local minutes = math.floor(seconds / 60 + 0.5)
    if minutes < 60 then return minutes .. " min" end
    return string.format("%d h %02d min", math.floor(minutes / 60), minutes % 60)
end

local TodayScreen = InputContainer:extend{ ui = nil }

function TodayScreen:init()
    local w, h = Screen:getWidth(), Screen:getHeight()
    local inner = math.floor(w * 0.82)
    self.dimen = Geom:new{ x = 0, y = 0, w = w, h = h }
    self.ges_events.Close = { GestureRange:new{ ges = "tap", range = self.dimen } }
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end

    local t = os.date("*t")
    local group = VerticalGroup:new{ align = "center" }
    local function add(widget) group[#group + 1] = widget end
    local function gap(n) add(VerticalSpan:new{ width = Screen:scaleBySize(n) }) end
    local function line(text, size, bold)
        add(TextBoxWidget:new{
            text = text, face = Font:getFace("cfont", size), bold = bold,
            width = inner, alignment = "center",
        })
    end

    add(TextWidget:new{ text = os.date("%H:%M"), face = Font:getFace("cfont", 72), bold = true })
    local days, months = DAYS, MONTHS
    if not isSpanish() then days, months = DAYS_EN, MONTHS_EN end
    line(string.format(_("%s, %d %s"), days[t.wday], t.day, months[t.month]), 22)
    gap(36)

    local book = currentBook(self.ui)
    if book then
        line(_("READING"), 14)
        gap(6)
        line(book.title, 26, true)
        if book.authors and book.authors ~= "" then line(book.authors, 18) end
        if book.percent then
            gap(14)
            add(ProgressWidget:new{
                width = inner, height = Screen:scaleBySize(10),
                percentage = book.percent, ticks = nil,
            })
            gap(6)
            line(string.format(_("%d %% read"), math.floor(book.percent * 100 + 0.5)), 18)
        end
    else
        line(_("You haven't opened any book yet."), 20)
    end
    gap(36)

    local seconds, pages = todayStats()
    if seconds == nil then
        line(_("Enable the statistics plugin to see how much you read each day."), 18)
    elseif seconds == 0 then
        line(_("You haven't read today yet. Good time to start!"), 20)
    else
        line(_("READ TODAY"), 14)
        gap(6)
        line(string.format(pages == 1 and _("%s  ·  %d page") or _("%s  ·  %d pages"), duration(seconds), pages), 26, true)
    end
    gap(28)

    local power = Device:getPowerDevice()
    local battery = power and power:getCapacity()
    if battery then
        line(string.format(power:isCharging() and _("Battery %d %% · charging") or _("Battery %d %%"), battery), 18)
    end
    gap(40)
    line(_("Tap to close"), 14)

    self[1] = FrameContainer:new{
        width = w, height = h, padding = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, group },
    }
end

function TodayScreen:onClose()
    UIManager:close(self, "full")
    return true
end

local Today = WidgetContainer:extend{
    name = "kapphoy",
    is_doc_only = false,
}

function Today:init()
    Dispatcher:registerAction("kapphoy_open", {
        category = "none", event = "KAppLaunchHoy", title = _("Today"), general = true,
    })
end

function Today:onKAppLaunch()
    -- Save the current reading session so it counts for "today".
    local stats = self.ui.statistics
    if self.ui.document and stats and stats.insertDB then
        pcall(stats.insertDB, stats)
    end
    UIManager:show(TodayScreen:new{ ui = self.ui }, "full")
    return true
end

Today.onKAppLaunchHoy = Today.onKAppLaunch

return Today
