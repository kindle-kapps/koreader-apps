--[[--
Hoy: pantalla de resumen del día para el lanzador Apps.
Datos: reloj, batería, último libro (DocSettings) y tiempo leído hoy
(statistics.sqlite3 del plugin de estadísticas, solo lectura).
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

local EN = require("kapphoy_en")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate a Spanish source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return s end
    return EN[s] or s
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
        logger.warn("kapphoy: estadísticas no disponibles", seconds)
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
        if not (file and lfs.attributes(file, "mode")) then return nil end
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
    line(string.format(_("%s, %d de %s"), days[t.wday], t.day, months[t.month]), 22)
    gap(36)

    local book = currentBook(self.ui)
    if book then
        line(_("LEYENDO"), 14)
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
            line(string.format(_("%d %% leído"), math.floor(book.percent * 100 + 0.5)), 18)
        end
    else
        line(_("Todavía no has abierto ningún libro."), 20)
    end
    gap(36)

    local seconds, pages = todayStats()
    if seconds == nil then
        line(_("Activa el plugin de estadísticas para ver cuánto lees cada día."), 18)
    elseif seconds == 0 then
        line(_("Hoy aún no has leído. ¡Buen momento para empezar!"), 20)
    else
        line(_("HOY HAS LEÍDO"), 14)
        gap(6)
        line(string.format(pages == 1 and _("%s  ·  %d página") or _("%s  ·  %d páginas"), duration(seconds), pages), 26, true)
    end
    gap(28)

    local power = Device:getPowerDevice()
    local battery = power and power:getCapacity()
    if battery then
        line(string.format(power:isCharging() and _("Batería %d %% · cargando") or _("Batería %d %%"), battery), 18)
    end
    gap(40)
    line(_("Toca para cerrar"), 14)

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

local Hoy = WidgetContainer:extend{
    name = "kapphoy",
    is_doc_only = false,
}

function Hoy:init()
    Dispatcher:registerAction("kapphoy_open", {
        category = "none", event = "KAppLaunchHoy", title = _("Hoy"), general = true,
    })
end

function Hoy:onKAppLaunch()
    -- Guarda la sesión de lectura en curso para que cuente en "hoy".
    local stats = self.ui.statistics
    if self.ui.document and stats and stats.insertDB then
        pcall(stats.insertDB, stats)
    end
    UIManager:show(TodayScreen:new{ ui = self.ui }, "full")
    return true
end

Hoy.onKAppLaunchHoy = Hoy.onKAppLaunch

return Hoy
