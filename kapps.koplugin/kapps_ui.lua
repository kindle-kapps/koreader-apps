--[[--
Shared K-Apps components: the mobile-style building blocks used by the launcher,
the store, the shared panels and every app. See docs/design.md.

Every function returns a fresh widget sized for the given width, so screens can
rebuild their content on each refresh (never reuse a measured group).
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconWidget = require("ui/widget/iconwidget")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Screen = Device.screen

local UI = { version = 2 }

local function px(n) return Screen:scaleBySize(n) end
UI.px = px

-- ── Tokens ─────────────────────────────────────────────────────────────────

UI.INK = Blitbuffer.COLOR_BLACK
UI.PAPER = Blitbuffer.COLOR_WHITE
UI.MUTED = Blitbuffer.Color8(0x55)   -- secondary text, still legible on e-ink
UI.LINE = Blitbuffer.Color8(0xBB)    -- dividers and outlines
UI.FILL = Blitbuffer.Color8(0xE6)    -- icon tiles, cards, tracks

UI.SIDE = px(16)         -- screen side margin
UI.HEADER_H = px(60)
UI.ROW_H = px(68)        -- list row, also the minimum tap target (48 px + air)
UI.BUTTON_H = px(52)
UI.TABS_H = px(48)
UI.PAGER_H = px(48)

local function theme() return G_reader_settings:readSetting("kapps_style") or {} end
UI.theme = theme

local function radius(r)
    if theme().square then return 0 end
    return r
end
UI.radius = radius

-- Secondary text color: K-Studio's high contrast turns it black.
local function muted() return theme().contrast and UI.INK or UI.MUTED end
UI.muted = muted

local function face(size) return Font:getFace("cfont", size) end
UI.face = face

-- ── Primitives ─────────────────────────────────────────────────────────────

-- One line of text, cut with an ellipsis at w. `font` is an optional font file or face name.
function UI.text(text, size, w, bold, color, font)
    local f
    if font then
        local ok, custom = pcall(Font.getFace, Font, font, size)
        if ok and custom then f = custom end
    end
    return TextWidget:new{
        text = tostring(text or ""):gsub("%s+", " "), face = f or face(size), bold = bold and not f,
        max_width = w, fgcolor = color or UI.INK,
    }
end

-- Wrapped text. Pass `bg` (UI.FILL) when it sits on a card: text boxes paint their own background.
function UI.paragraph(text, size, w, color, align, bg)
    return TextBoxWidget:new{
        text = tostring(text or ""), face = face(size), width = w,
        fgcolor = color or UI.INK, alignment = align or "left", bgcolor = bg,
    }
end

function UI.vspace(h) return VerticalSpan:new{ width = h } end
function UI.hspace(w) return HorizontalSpan:new{ width = w } end

function UI.box(w, h, child, align)
    local C = align == "left" and LeftContainer or align == "right" and RightContainer or CenterContainer
    return C:new{ dimen = Geom:new{ w = w, h = h }, child }
end

function UI.divider(w, inset)
    inset = inset or 0
    return HorizontalGroup:new{
        UI.hspace(inset),
        LineWidget:new{ dimen = Geom:new{ w = w - inset, h = Screen:scaleBySize(1) }, background = UI.LINE },
    }
end

-- An icon: a KOReader icon name ("chevron.left") or the path of an svg/png file.
function UI.icon(spec, size)
    if type(spec) == "string" and (spec:find("/", 1, true) or spec:match("%.svg$") or spec:match("%.png$")) then
        return ImageWidget:new{ file = spec, width = size, height = size, is_icon = true, alpha = true }
    end
    return IconWidget:new{ icon = spec or "info", width = size, height = size, alpha = true }
end

-- Rounded square behind an icon, like a phone app icon. `marked` adds a black ring (pinned).
function UI.tile(spec, size, dark, glyph)
    local inner = glyph and UI.text(glyph, math.floor(size * 0.42), size, true)
        or UI.icon(spec, math.floor(size * (theme().icon_ratio or 0.62)))
    local border = dark and Screen:scaleBySize(3) or 0
    return FrameContainer:new{
        padding = 0, margin = 0, bordersize = border, color = UI.INK, radius = radius(math.floor(size / 4.5)),
        background = UI.FILL,
        CenterContainer:new{ dimen = Geom:new{ w = size - 2 * border, h = size - 2 * border }, inner },
    }
end

-- Tap (and optional hold) wrapper. The child must have a fixed size.
local Tap = InputContainer:extend{}
function Tap:init()
    local size = self[1]:getSize()
    self.dimen = Geom:new{ x = 0, y = 0, w = size.w, h = size.h }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
    }
    if self.on_hold then
        self.ges_events.Hold = { GestureRange:new{ ges = "hold", range = function() return self.dimen end } }
    end
end
-- A parent InputContainer passes its own Tap/Hold events down to its children, so a
-- nested target (a pill inside a row) checks that the touch is really on it.
local function on(self, ges) return not (ges and ges.pos) or self.dimen:contains(ges.pos) end
function Tap:onTap(_args, ges)
    if not on(self, ges) then return false end
    if self.on_tap then self.on_tap() end
    return true
end
function Tap:onHold(_args, ges)
    if not on(self, ges) then return false end
    if self.on_hold then self.on_hold() end
    return true
end
function UI.tap(child, on_tap, on_hold)
    if not (on_tap or on_hold) then return child end
    return Tap:new{ child, on_tap = on_tap, on_hold = on_hold }
end

-- ── Buttons ────────────────────────────────────────────────────────────────

-- Pill button. style: "primary" (black), "secondary" (outline) or "quiet" (gray fill).
function UI.button(text, w, callback, style, h)
    h = h or UI.BUTTON_H
    style = style or "primary"
    local primary = style == "primary"
    local border = style == "secondary" and Screen:scaleBySize(2) or 0
    return UI.tap(FrameContainer:new{
        padding = 0, margin = 0, bordersize = border, color = UI.INK,
        radius = radius(math.floor(h / 2)),
        background = primary and UI.INK or style == "quiet" and UI.FILL or UI.PAPER,
        CenterContainer:new{
            dimen = Geom:new{ w = w - 2 * border, h = h - 2 * border },
            UI.text(text, h >= px(48) and 18 or 16, w - px(20), true, primary and UI.PAPER or UI.INK),
        },
    }, callback)
end

-- Small pill sized to its label, for the trailing action of a list row.
function UI.pill(text, callback, filled)
    local label = UI.text(text, 15, px(140), true, filled and UI.PAPER or UI.INK)
    local w = math.max(px(76), label:getSize().w + px(28))
    -- 36 px tall to look light, inside a 44 px touch target.
    return UI.tap(CenterContainer:new{ dimen = Geom:new{ w = w, h = px(44) },
        UI.button(text, w, nil, filled and "primary" or "quiet", px(36)) }, callback)
end

-- Icon button with a 48 px target (`h` makes it shorter than it is wide).
function UI.iconButton(spec, callback, size, glyph, h)
    size = size or px(48)
    h = h or size
    local inner = glyph and UI.text(glyph, 26, size, true) or UI.icon(spec, math.floor(math.min(size, h) * 0.6))
    return UI.tap(CenterContainer:new{ dimen = Geom:new{ w = size, h = h }, inner }, callback)
end

-- ── Menus ──────────────────────────────────────────────────────────────────

-- The single "⋯" menu. items: { { text=, callback=, checked=, enabled= }, ... }
-- An item with `separator = true` only adds space.
function UI.menu(title, items)
    local buttons = {}
    local dialog
    for _k, item in ipairs(items) do
        if not item.separator then
            buttons[#buttons + 1] = { {
                text = (item.checked == true and "✓  " or item.checked == false and "     " or "") .. item.text,
                align = "left", enabled = item.enabled ~= false,
                callback = function()
                    UIManager:close(dialog)
                    if item.callback then item.callback() end
                end,
            } }
        end
    end
    dialog = ButtonDialog:new{ title = title, title_align = "left", buttons = buttons }
    UIManager:show(dialog)
    return dialog
end

-- ── Header ─────────────────────────────────────────────────────────────────

-- Title on the left; back arrow (if back), one optional action and the ⋯ menu.
-- spec: { title=, subtitle=, width=, back=fn, action={ icon=, glyph=, callback= }, menu=fn }
function UI.header(spec)
    local w = spec.width
    local h = spec.subtitle and px(70) or UI.HEADER_H
    local left = HorizontalGroup:new{ align = "center" }
    local right = HorizontalGroup:new{ align = "center" }
    if spec.action then
        right[#right + 1] = UI.iconButton(spec.action.icon, spec.action.callback, nil, spec.action.glyph)
    end
    if spec.menu then right[#right + 1] = UI.iconButton(nil, spec.menu, nil, "⋯") end
    local used = right:getSize().w
    if spec.back then
        left[1] = UI.iconButton("chevron.left", spec.back, px(44))
        left[2] = UI.hspace(px(4))
        used = used + px(48)
    end
    local title_w = w - used - px(8)
    local titles = VerticalGroup:new{ align = "left",
        UI.text(spec.title, spec.size or 26, title_w, true),
    }
    if spec.subtitle then titles[2] = UI.text(spec.subtitle, 15, title_w, false, muted()) end
    left[#left + 1] = titles
    return OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, left },
        RightContainer:new{ dimen = Geom:new{ w = w, h = h }, right },
    }
end

-- ── Content ────────────────────────────────────────────────────────────────

-- Uppercase that also covers Latin-1 accented letters (á → Á, ñ → Ñ).
function UI.upper(text)
    return (tostring(text):upper():gsub("\195([\160-\190])", function(c)
        if c == "\183" then return "\195\183" end -- ÷ has no uppercase
        return "\195" .. string.char(c:byte() - 32)
    end))
end

-- Small uppercase section label.
function UI.section(text, w)
    return LeftContainer:new{
        dimen = Geom:new{ w = w, h = px(40) },
        VerticalGroup:new{ align = "left", UI.vspace(px(10)),
            UI.text(UI.upper(text), 13, w, true, muted()) },
    }
end

-- Segmented control: one row of choices, the selected one filled.
function UI.tabs(labels, selected, on_select, w)
    local n = #labels
    local h = UI.TABS_H
    local border = Screen:scaleBySize(2)
    local inner_h = h - 2 * border
    local group = HorizontalGroup:new{}
    local inner_w = w - 2 * border
    for i, label in ipairs(labels) do
        local cw = math.floor(inner_w * i / n) - math.floor(inner_w * (i - 1) / n)
        local on = i == selected
        group[i] = UI.tap(FrameContainer:new{
            padding = 0, margin = 0, bordersize = 0,
            radius = on and radius(math.floor(inner_h / 2)) or 0,
            background = on and UI.INK or nil,
            CenterContainer:new{ dimen = Geom:new{ w = cw, h = inner_h },
                UI.text(label, 16, cw - px(10), true, on and UI.PAPER or UI.INK) },
        }, function() on_select(i) end)
    end
    return FrameContainer:new{
        padding = 0, margin = 0, bordersize = border, color = UI.INK,
        radius = radius(math.floor(h / 2)), group,
    }
end

-- Checkbox glyph for list rows.
function UI.check(on, size)
    size = size or px(28)
    local border = Screen:scaleBySize(2)
    return FrameContainer:new{
        padding = 0, margin = 0, bordersize = border, color = UI.INK,
        radius = radius(px(6)), background = on and UI.INK or UI.PAPER,
        CenterContainer:new{ dimen = Geom:new{ w = size - 2 * border, h = size - 2 * border },
            on and UI.text("✓", 18, size, true, UI.PAPER) or UI.vspace(0) },
    }
end

-- List row: [icon] title / subtitle ............ [value | trailing widget] [›]
-- spec: { title=, subtitle=, icon=, glyph=, value=, trailing=widget, check=bool,
--         chevron=bool, on_tap=, on_hold=, height=, strong=bool (bold title), muted=bool,
--         size= and font= for the title (default: K-Studio's panel text size and K-Fonts' font) }
function UI.row(spec, w)
    local h = spec.height or UI.ROW_H
    local left = HorizontalGroup:new{ align = "center" }
    local lead = 0
    if spec.check ~= nil then
        left[#left + 1] = UI.check(spec.check)
        left[#left + 1] = UI.hspace(px(14))
        lead = px(42)
    elseif spec.icon or spec.glyph then
        local size = px(44)
        left[#left + 1] = UI.tile(spec.icon, size, spec.dark, spec.glyph)
        left[#left + 1] = UI.hspace(px(14))
        lead = size + px(14)
    end
    local right = HorizontalGroup:new{ align = "center" }
    if spec.trailing then right[#right + 1] = spec.trailing end
    if spec.value then
        right[#right + 1] = UI.text(spec.value, 16, math.floor(w * 0.4), spec.value_bold, spec.value_bold and UI.INK or muted())
    end
    if spec.chevron or (spec.chevron == nil and spec.on_tap and not spec.trailing and spec.check == nil) then
        right[#right + 1] = UI.hspace(px(4))
        right[#right + 1] = UI.icon("chevron.right", px(24))
    end
    local text_w = w - lead - right:getSize().w - px(12)
    local color = spec.muted and muted() or UI.INK
    local texts = VerticalGroup:new{ align = "left",
        UI.text(spec.title, spec.size or theme().size or 18, text_w, spec.strong, color, spec.font or theme().font) }
    if spec.subtitle and spec.subtitle ~= "" then
        texts[2] = UI.vspace(px(2))
        texts[3] = UI.text(spec.subtitle, 14, text_w, false, muted())
    end
    left[#left + 1] = texts
    local body = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h - Screen:scaleBySize(1) },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h - Screen:scaleBySize(1) }, left },
        RightContainer:new{ dimen = Geom:new{ w = w, h = h - Screen:scaleBySize(1) }, right },
    }
    local group = VerticalGroup:new{ align = "left", body }
    if spec.divider ~= false then group[2] = UI.divider(w, lead) else group[2] = UI.vspace(Screen:scaleBySize(1)) end
    return UI.tap(group, spec.on_tap, spec.on_hold)
end

-- Solid rounded block of a given size (bars, dots).
local function block(w, h, color, r)
    return FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, radius = radius(r or math.floor(h / 2)), background = color,
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, UI.vspace(0) },
    }
end
UI.block = block

-- Rounded progress track. `track` is the empty part (white inside cards).
function UI.progress(w, fraction, h, track)
    h = h or px(8)
    fraction = math.max(0, math.min(1, tonumber(fraction) or 0))
    local fill = math.floor(w * fraction)
    local bar = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h }, block(w, h, track or UI.FILL) }
    if fill > 0 then bar[2] = block(math.max(h, fill), h, UI.INK) end
    return bar
end

-- Gray card holding any content; `w` is the outer width.
function UI.card(child, w, pad, on_tap, color)
    pad = pad or px(16)
    local inner = VerticalGroup:new{ align = "left", UI.vspace(pad),
        HorizontalGroup:new{ UI.hspace(pad), child }, UI.vspace(pad) }
    return UI.tap(FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, radius = radius(px(14)), background = color or UI.FILL,
        LeftContainer:new{ dimen = Geom:new{ w = w, h = inner:getSize().h }, inner },
    }, on_tap)
end

-- Big number card: { value=, label=, caption=, progress=0..1, on_tap= }
function UI.hero(spec, w)
    local inner = w - 2 * px(18)
    local group = VerticalGroup:new{ align = "left" }
    if spec.label then group[#group + 1] = UI.text(spec.label, 15, inner, true, muted()) end
    group[#group + 1] = UI.text(spec.value, spec.value_size or 40, inner, true)
    if spec.caption then group[#group + 1] = UI.text(spec.caption, 15, inner, false, muted()) end
    if spec.progress then
        group[#group + 1] = UI.vspace(px(10))
        group[#group + 1] = UI.progress(inner, spec.progress, nil, UI.PAPER)
    end
    return UI.card(group, w, px(18), spec.on_tap)
end

-- Grid of small stat tiles: { { value=, label= }, ... }, two per line.
function UI.stats(list, w, columns)
    columns = columns or 2
    local gap = px(10)
    local cw = math.floor((w - gap * (columns - 1)) / columns)
    local group = VerticalGroup:new{ align = "left" }
    local line
    for i, stat in ipairs(list) do
        if (i - 1) % columns == 0 then
            line = HorizontalGroup:new{ align = "top" }
            if #group > 0 then group[#group + 1] = UI.vspace(gap) end
            group[#group + 1] = line
        else
            line[#line + 1] = UI.hspace(gap)
        end
        line[#line + 1] = UI.card(VerticalGroup:new{ align = "left",
            UI.text(stat.value, 22, cw - px(28), true),
            UI.text(stat.label, 14, cw - px(28), false, muted()),
        }, cw, px(14), stat.on_tap)
    end
    return group
end

-- Empty state: a soft icon, a line of text and an optional button.
function UI.empty(w, h, text, icon, button)
    local group = VerticalGroup:new{ align = "center" }
    if icon then
        group[#group + 1] = UI.tile(icon, px(72))
        group[#group + 1] = UI.vspace(px(16))
    end
    group[#group + 1] = UI.paragraph(text, 18, math.floor(w * 0.82), muted(), "center")
    if button then
        group[#group + 1] = UI.vspace(px(20))
        group[#group + 1] = UI.button(button.text, math.min(w, px(240)), button.callback, button.style)
    end
    return UI.box(w, h, group)
end

-- Page indicator: ‹ ● ○ ○ › (dots up to 8 pages, "n / m" beyond).
function UI.pager(w, page, pages, go)
    local mid
    if pages <= 8 then
        mid = HorizontalGroup:new{ align = "center" }
        for i = 1, pages do
            if i > 1 then mid[#mid + 1] = UI.hspace(px(8)) end
            local d = px(10)
            mid[#mid + 1] = i == page and UI.block(d, d, UI.INK)
                or FrameContainer:new{ padding = 0, margin = 0, bordersize = Screen:scaleBySize(2), color = UI.INK,
                    radius = radius(math.floor(d / 2)), UI.box(d - 2 * Screen:scaleBySize(2), d - 2 * Screen:scaleBySize(2), UI.vspace(0)) }
        end
    else
        mid = UI.text(string.format("%d / %d", page, pages), 16, px(100), true)
    end
    local arrow = px(64)
    return HorizontalGroup:new{ align = "center",
        page > 1 and UI.iconButton("chevron.left", function() go(-1) end, arrow, nil, UI.PAGER_H) or UI.hspace(arrow),
        UI.box(w - 2 * arrow, UI.PAGER_H, mid),
        page < pages and UI.iconButton("chevron.right", function() go(1) end, arrow, nil, UI.PAGER_H) or UI.hspace(arrow),
    }
end

-- Usable screen height: between SimpleUI's bars when they are present.
function UI.contentHeight(with_bars)
    if with_bars then
        local ok, sui = pcall(require, "infra/sui_core")
        if ok and sui.getContentHeight then return sui.getContentHeight() end
    end
    return Screen:getHeight()
end

-- Splits item heights into pages that fit in `available`. Returns a list of
-- { first, last } ranges; an item taller than a page gets a page of its own.
function UI.paginate(heights, available)
    local pages, first, used = {}, 1, 0
    for i, h in ipairs(heights) do
        if i > first and used + h > available then
            pages[#pages + 1] = { first, i - 1 }
            first, used = i, 0
        end
        used = used + h
    end
    if #heights >= first then pages[#pages + 1] = { first, #heights } end
    if #pages == 0 then pages[1] = { 1, 0 } end
    return pages
end

return UI
