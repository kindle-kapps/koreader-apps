--[[
Calculadora: suma, resta, multiplica, divide y porcentajes con un teclado
grande para pantallas táctiles de tinta electrónica.

La lógica (parser propio, formato de números) está en kappcalc_engine.lua.
]]

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconButton = require("ui/widget/iconbutton")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Engine = require("kappcalc_engine")
local Screen = Device.screen

local EN = require("kappcalc_en")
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

local SCREEN_NAME = "kappcalc_screen"
local BACKSPACE = "\238\157\173" -- el mismo glifo que el teclado de KOReader

-- Teclado: { etiqueta, tecla, estilo }. La etiqueta "sep" es el separador decimal.
local KEYS = {
    { { "C", "C", "fn" }, { BACKSPACE, "back", "fn" }, { "%", "%", "fn" }, { "÷", "/", "op" } },
    { { "7", "7" }, { "8", "8" }, { "9", "9" }, { "×", "*", "op" } },
    { { "4", "4" }, { "5", "5" }, { "6", "6" }, { "−", "-", "op" } },
    { { "1", "1" }, { "2", "2" }, { "3", "3" }, { "+", "+", "op" } },
    { { "±", "neg", "fn" }, { "0", "0" }, { "sep", "." }, { "=", "=", "eq" } },
}

local function sep() return isSpanish() and "," or "." end

-- Quita el primer carácter UTF-8.
local function dropFirst(s)
    return (s:gsub("^[%z\1-\127\194-\244][\128-\191]*", ""))
end

-- Texto que cabe en `w`: prueba tamaños de mayor a menor y, si aun así no cabe, muestra el final.
local function fitText(text, w, sizes, bold, color)
    local tw
    for _k, size in ipairs(sizes) do
        tw = TextWidget:new{ text = text, face = Font:getFace("cfont", size), bold = bold, fgcolor = color }
        if tw:getSize().w <= w then return tw end
        tw:free()
    end
    local face = Font:getFace("cfont", sizes[#sizes])
    local s = text
    repeat
        s = dropFirst(s)
        tw = TextWidget:new{ text = "…" .. s, face = face, bold = bold, fgcolor = color }
        local fits = tw:getSize().w <= w
        if not fits then tw:free() end
    until fits or s == ""
    return tw
end

local Tappable = InputContainer:extend{ on_tap = nil }

function Tappable:init()
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end

function Tappable:onTap() self.on_tap(); return true end

local CalcScreen = InputContainer:extend{ name = SCREEN_NAME, covers_fullscreen = true, plugin = nil }

function CalcScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self.state = self.plugin.state or { expr = "" }
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        self:build(),
    }
    self[1] = self.body
end

function CalcScreen:contentHeight()
    if self.plugin.with_bars then
        local ok, UI = pcall(require, "infra/sui_core")
        if ok and UI.getContentHeight then return UI.getContentHeight() end
    end
    return Screen:getHeight()
end

-- Contenido de la pantalla de resultados: expresión anterior, actual y vista previa o error.
function CalcScreen:buildDisplay()
    local w, line = self.display_w, self.line_h
    local st = self.state
    local gray = Blitbuffer.COLOR_DARK_GRAY
    local s = sep()
    local top, main, bottom = "", Engine.display(st.expr, s), ""
    if st.done and st.prev then
        top = Engine.display(st.prev, s) .. " ="
        main = Engine.display(Engine.canon(tonumber(st.expr)), s)
    end
    if st.err then
        bottom = st.err == "div0" and _("No se puede dividir entre cero") or _("Expresión no válida")
    elseif not st.done and (st.expr:find("[%+%*/%%]") or st.expr:find(".%-")) then
        local v = Engine.eval(st.expr)
        if v then bottom = "= " .. Engine.display(Engine.canon(v), s) end
    end
    if main == "" then main = "0" end
    local function row(widget, h)
        return RightContainer:new{ dimen = Geom:new{ w = w, h = h }, widget }
    end
    return VerticalGroup:new{
        row(fitText(top, w, { 18 }, false, gray), line.small),
        row(fitText(main, w, { 44, 36, 30, 24 }, true), line.big),
        row(fitText(bottom, w, { 20 }, st.err ~= nil, st.err and Blitbuffer.COLOR_BLACK or gray), line.small),
    }
end

function CalcScreen:key(def, kw, kh)
    local label, key, style = def[1], def[2], def[3]
    if label == "sep" then label = sep() end
    local bg, fg = Blitbuffer.COLOR_WHITE, Blitbuffer.COLOR_BLACK
    if style == "op" or style == "fn" then bg = Blitbuffer.COLOR_LIGHT_GRAY end
    if style == "eq" then bg, fg = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE end
    local border = Size.border.thin
    return Tappable:new{
        dimen = Geom:new{ w = kw, h = kh },
        on_tap = function() self:press(key) end,
        FrameContainer:new{
            bordersize = border, padding = 0, margin = 0, radius = Size.radius.button,
            color = Blitbuffer.COLOR_DARK_GRAY, background = bg,
            CenterContainer:new{
                dimen = Geom:new{ w = kw - 2 * border, h = kh - 2 * border },
                TextWidget:new{
                    text = label, face = Font:getFace("cfont", (style == "op" or style == "eq") and 38 or 30),
                    bold = style ~= nil, fgcolor = fg,
                },
            },
        },
    }
end

function CalcScreen:build()
    local w, h = Screen:getWidth(), self:contentHeight()
    local side = Screen:scaleBySize(16)
    local inner = w - 2 * side
    local gap = Screen:scaleBySize(8)

    local title = TextWidget:new{ text = _("Calculadora"), face = Font:getFace("cfont", 28), bold = true }
    local title_h = math.max(title:getSize().h, Screen:scaleBySize(42))
    local title_row = OverlapGroup:new{ dimen = Geom:new{ w = inner, h = title_h }, title }
    if not self.plugin.with_bars then
        -- Sin SimpleUI no hay barra inferior: botón para cerrar.
        local icon_sz = Screen:scaleBySize(34)
        title_row[2] = RightContainer:new{
            dimen = Geom:new{ w = inner, h = title_h },
            IconButton:new{
                icon = "close", width = icon_sz, height = icon_sz, padding = Size.padding.default,
                callback = function() self:onClose() end,
            },
        }
    end

    -- Pantalla de resultados.
    local pad = Screen:scaleBySize(12)
    self.display_w = inner - 2 * pad - 2 * Size.border.thin
    self.line_h = { small = Screen:scaleBySize(28), big = Screen:scaleBySize(60) }
    self.display_frame = FrameContainer:new{
        bordersize = Size.border.thin, radius = Size.radius.window, margin = 0,
        padding = pad, padding_top = Screen:scaleBySize(6), padding_bottom = Screen:scaleBySize(6),
        color = Blitbuffer.COLOR_DARK_GRAY, background = Blitbuffer.COLOR_WHITE,
        self:buildDisplay(),
    }
    local top_h = Screen:scaleBySize(8) + title_h + Screen:scaleBySize(10)
        + self.display_frame:getSize().h + Screen:scaleBySize(14)

    -- Teclado: ocupa el resto del alto.
    local rows, cols = #KEYS, #KEYS[1]
    local kw = math.floor((inner - (cols - 1) * gap) / cols)
    local kh = math.floor((h - top_h - Screen:scaleBySize(16) - (rows - 1) * gap) / rows)
    kh = math.min(kh, Screen:scaleBySize(110))
    local pad_group = VerticalGroup:new{}
    for r, row in ipairs(KEYS) do
        local hg = HorizontalGroup:new{}
        for c, def in ipairs(row) do
            hg[#hg + 1] = self:key(def, kw, kh)
            if c < cols then hg[#hg + 1] = HorizontalSpan:new{ width = gap } end
        end
        pad_group[#pad_group + 1] = hg
        if r < rows then pad_group[#pad_group + 1] = VerticalSpan:new{ width = gap } end
    end

    return FrameContainer:new{
        padding = 0, padding_left = side, padding_right = side, bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            VerticalSpan:new{ width = Screen:scaleBySize(8) },
            title_row,
            VerticalSpan:new{ width = Screen:scaleBySize(10) },
            self.display_frame,
            VerticalSpan:new{ width = Screen:scaleBySize(14) },
            pad_group,
        },
    }
end

function CalcScreen:press(key)
    self.state = Engine.press(self.state, key)
    self.plugin.state = self.state
    -- Solo se repinta la pantalla de resultados, con un refresco parcial.
    self.display_frame[1] = self:buildDisplay()
    UIManager:setDirty(self, function() return "ui", self.display_frame.dimen end)
end

function CalcScreen:onClose()
    UIManager:close(self)
    return true
end

-- ── Plugin ────────────────────────────────────────────────────────────────

local Calc = WidgetContainer:extend{ name = "kappcalc", is_doc_only = false }

function Calc:init()
    local ok_ui, UI = pcall(require, "infra/sui_core")
    if ok_ui and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kappcalc", widget_name = SCREEN_NAME, active_action_id = "kapps_open", is_pageable = false,
        }
        self.with_bars = true
    end
end

function Calc:onKAppLaunch()
    UIManager:show(CalcScreen:new{ plugin = self })
    return true
end

return Calc
