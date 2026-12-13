--[[
Reposo: elige qué muestra el Kindle al apagar la pantalla.

Modos: portada del libro, progreso de lectura, información del Kindle,
imagen de internet, imágenes de una carpeta o nada.

Las imágenes propias (portada, información, URL) se generan como PNG justo
antes de mostrarse (envolviendo Screensaver:setup) y se pasan a KOReader como
«portada de documento».
]]

local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local CenterContainer = require("ui/widget/container/centercontainer")
local DataStorage = require("datastorage")
local Device = require("device")
local DocSettings = require("docsettings")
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
local LineWidget = require("ui/widget/linewidget")
local NetworkMgr = require("ui/network/manager")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Screen = Device.screen

local EN = require("kappreposo_en")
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

local SCREEN_NAME = "kappreposo_screen"
local DIR = DataStorage:getDataDir() .. "/reposo"
local OUT_PNG = DIR .. "/pantalla.png"    -- la que se muestra
local URL_PNG = DIR .. "/url.png"         -- la imagen de internet ya ajustada

local DAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local MONTHS = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
    "agosto", "septiembre", "octubre", "noviembre", "diciembre" }
local DAYS_EN = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS_EN = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }

local function folderDir()
    return (G_reader_settings:readSetting("home_dir") or "/mnt/us/documents") .. "/Reposo"
end

local function getState()
    local s = G_reader_settings:readSetting("kreposo") or {}
    s.mode = s.mode or "cover"
    return s
end

local function saveState(s)
    G_reader_settings:saveSetting("kreposo", s)
    G_reader_settings:flush()
end

local function isImage(name)
    local ext = name:match("%.([%w]+)$")
    ext = ext and ext:lower()
    return ext == "jpg" or ext == "jpeg" or ext == "png" or ext == "gif" or ext == "webp" or ext == "bmp"
end

local function folderCount()
    local n = 0
    if lfs.attributes(folderDir(), "mode") == "directory" then
        for f in lfs.dir(folderDir()) do
            if f:sub(1, 1) ~= "." and isImage(f) then n = n + 1 end
        end
    end
    return n
end

-- ── Datos ─────────────────────────────────────────────────────────────────

local function currentUI()
    return require("apps/reader/readerui").instance or require("apps/filemanager/filemanager").instance
end

local function currentBook(ui)
    local file, settings
    if ui and ui.document and ui.doc_settings then
        file, settings = ui.document.file, ui.doc_settings
    else
        file = G_reader_settings:readSetting("lastfile")
        if not (file and lfs.attributes(file, "mode") == "file") then
            -- El último archivo puede haberse movido o borrado: el más reciente del historial.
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
    local authors = props.authors
    if authors then authors = authors:gsub("\n", ", ") end
    return { file = file, title = title, authors = authors, percent = settings:readSetting("percent_finished") }
end

local function coverOf(ui, book)
    if not (ui and ui.bookinfo and book) then return end
    local ok, bb = pcall(ui.bookinfo.getCoverImage, ui.bookinfo, ui.document, book.file)
    if ok then return bb end
end

local function todayStats()
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not lfs.attributes(db, "mode") then return end
    local t = os.date("*t")
    local midnight = os.time{ year = t.year, month = t.month, day = t.day, hour = 0 }
    local ok, seconds, pages = pcall(function()
        local conn = require("lua-ljsqlite3/init").open(db)
        local where = string.format(" FROM page_stat_data WHERE start_time >= %d", midnight)
        local s = conn:rowexec("SELECT COALESCE(SUM(duration), 0)" .. where)
        local p = conn:rowexec("SELECT COUNT(*)" .. where)
        conn:close()
        return tonumber(s) or 0, tonumber(p) or 0
    end)
    if ok then return seconds, pages end
end

local function duration(seconds)
    local minutes = math.floor(seconds / 60 + 0.5)
    if minutes < 60 then return minutes .. " min" end
    return string.format("%d h %02d min", math.floor(minutes / 60), minutes % 60)
end

local function freeSpace()
    local ok, usage = pcall(function() return require("util").diskUsage("/mnt/us") end)
    if ok and usage and usage.available then
        local txt = string.format(_("%.1f GB libres"), usage.available / 1024 / 1024 / 1024)
        if isSpanish() then txt = txt:gsub("%.", ",") end
        return txt
    end
end

-- ── Imágenes ──────────────────────────────────────────────────────────────

-- Encaja `src` (se libera) en un lienzo gris de la pantalla, centrado.
local function fitOnCanvas(src, background)
    local W, H = Screen:getWidth(), Screen:getHeight()
    local w, h = src:getWidth(), src:getHeight()
    local scale = math.min(W / w, H / h)
    local nw, nh = math.floor(w * scale), math.floor(h * scale)
    local RenderImage = require("ui/renderimage")
    if nw ~= w or nh ~= h then src = RenderImage:scaleBlitBuffer(src, nw, nh, true) end
    local canvas = Blitbuffer.new(W, H, Blitbuffer.TYPE_BB8)
    canvas:fill(background or Blitbuffer.COLOR_BLACK)
    canvas:blitFrom(src, math.floor((W - nw) / 2), math.floor((H - nh) / 2), 0, 0, nw, nh)
    src:free()
    return canvas
end

-- Guarda el lienzo como la imagen de reposo. En modo oscuro no hace falta
-- invertirla: ImageWidget ya muestra las imágenes con sus colores reales.
local function writeScreen(canvas, path)
    lfs.mkdir(DIR)
    local ok = pcall(canvas.writePNG, canvas, path or OUT_PNG)
    canvas:free()
    return ok
end

local function renderCover()
    local ui = currentUI()
    local cover = coverOf(ui, currentBook(ui))
    if not cover then return false end
    return writeScreen(fitOnCanvas(cover, Blitbuffer.COLOR_BLACK))
end

-- Pantalla de información: hora, libro actual, lectura de hoy, batería y espacio.
local function renderInfo()
    local W, H = Screen:getWidth(), Screen:getHeight()
    local ui = currentUI()
    if ui and ui.document and ui.statistics and ui.statistics.insertDB then
        pcall(ui.statistics.insertDB, ui.statistics)
    end
    local side = Screen:scaleBySize(36)
    local inner = W - 2 * side
    local t = os.date("*t")
    local gray = Blitbuffer.COLOR_DARK_GRAY
    local days, months = DAYS, MONTHS
    if not isSpanish() then days, months = DAYS_EN, MONTHS_EN end

    local content = VerticalGroup:new{ align = "left" }
    local function add(w) content[#content + 1] = w end
    add(VerticalSpan:new{ width = Screen:scaleBySize(40) })
    add(TextWidget:new{ text = os.date("%H:%M"), face = Font:getFace("cfont", 64), bold = true })
    add(TextWidget:new{
        text = string.format(_("%s, %d de %s"), days[t.wday], t.day, months[t.month]),
        face = Font:getFace("cfont", 22), fgcolor = gray,
    })
    add(VerticalSpan:new{ width = Screen:scaleBySize(36) })
    add(LineWidget:new{ dimen = Geom:new{ w = inner, h = Size.line.thick }, background = Blitbuffer.COLOR_BLACK })
    add(VerticalSpan:new{ width = Screen:scaleBySize(24) })

    local cover_widget
    local book = currentBook(ui)
    if book then
        local cover_w, cover_h = Screen:scaleBySize(130), Screen:scaleBySize(190)
        local text_w = inner - cover_w - Screen:scaleBySize(20)
        local cover = coverOf(ui, book)
        local info = VerticalGroup:new{
            align = "left",
            TextWidget:new{ text = _("LEYENDO"), face = Font:getFace("cfont", 14), bold = true, fgcolor = gray },
            VerticalSpan:new{ width = Screen:scaleBySize(6) },
            TextBoxWidget:new{
                text = book.title, face = Font:getFace("cfont", 24), bold = true, width = text_w,
                height = Screen:scaleBySize(96), height_adjust = true, height_overflow_show_ellipsis = true,
            },
        }
        if book.authors and book.authors ~= "" then
            info[#info + 1] = TextWidget:new{
                text = book.authors, face = Font:getFace("cfont", 18), fgcolor = gray, max_width = text_w,
            }
        end
        if book.percent then
            info[#info + 1] = VerticalSpan:new{ width = Screen:scaleBySize(14) }
            info[#info + 1] = ProgressWidget:new{
                width = text_w, height = Screen:scaleBySize(10), percentage = book.percent,
                margin_h = 0, margin_v = 0, radius = 0, ticks = nil,
            }
            info[#info + 1] = VerticalSpan:new{ width = Screen:scaleBySize(6) }
            info[#info + 1] = TextWidget:new{
                text = string.format(_("%d %% leído"), math.floor(book.percent * 100 + 0.5)), face = Font:getFace("cfont", 18),
            }
        end
        local row = HorizontalGroup:new{ align = "top" }
        if cover then
            -- Se pinta tal cual (sin la inversión del modo oscuro de la pantalla).
            cover_widget = ImageWidget:new{
                image = cover, image_disposable = true,
                width = cover_w, height = cover_h, scale_factor = 0,
                original_in_nightmode = false,
            }
            row[#row + 1] = cover_widget
            row[#row + 1] = HorizontalSpan:new{ width = Screen:scaleBySize(20) }
        else
            info.width = inner
        end
        row[#row + 1] = info
        add(row)
    else
        add(TextWidget:new{ text = _("Ningún libro abierto todavía"), face = Font:getFace("cfont", 22) })
    end

    add(VerticalSpan:new{ width = Screen:scaleBySize(30) })
    local seconds, pages = todayStats()
    if seconds and seconds > 0 then
        add(TextWidget:new{
            text = string.format(pages == 1 and _("Hoy: %s · %d página") or _("Hoy: %s · %d páginas"), duration(seconds), pages),
            face = Font:getFace("cfont", 22),
        })
    else
        add(TextWidget:new{ text = _("Hoy todavía no has leído"), face = Font:getFace("cfont", 22), fgcolor = gray })
    end

    local power = Device:getPowerDevice()
    local battery = power and power:getCapacity()
    local footer = { "Kindle" }
    if battery then footer[#footer + 1] = string.format(_("batería %d %%"), battery) end
    local free = freeSpace()
    if free then footer[#footer + 1] = free end
    local foot = TextWidget:new{ text = table.concat(footer, " · "), face = Font:getFace("cfont", 18), fgcolor = gray }

    local page = FrameContainer:new{
        width = W, height = H, padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = inner, h = H },
            content,
            VerticalGroup:new{
                VerticalSpan:new{ width = H - foot:getSize().h - Screen:scaleBySize(36) },
                foot,
            },
        },
    }
    local canvas = Blitbuffer.new(W, H, Blitbuffer.TYPE_BB8)
    canvas:fill(Blitbuffer.COLOR_WHITE)
    page:paintTo(canvas, 0, 0)
    -- En modo oscuro, la información también: fondo negro y texto claro,
    -- pero la portada con sus colores reales.
    if G_reader_settings:isTrue("night_mode") then
        canvas:invertRect(0, 0, W, H)
        local d = cover_widget and cover_widget.dimen
        if d and d.x then canvas:invertRect(d.x, d.y, d.w, d.h) end
    end
    page:free()
    return writeScreen(canvas)
end

local function fetch(url)
    local http = require("socket.http")
    local ltn12 = require("ltn12")
    local socket = require("socket")
    local socketutil = require("socketutil")
    local sink = {}
    socketutil:set_timeout(15, 60)
    local code = socket.skip(1, http.request{
        url = url, method = "GET", sink = ltn12.sink.table(sink),
        headers = { ["user-agent"] = "Mozilla/5.0 (Linux; Kindle) KOReader Reposo" },
    })
    socketutil:reset_timeout()
    if type(code) ~= "number" or code >= 400 then return nil, tostring(code) end
    return table.concat(sink)
end

-- Descarga la imagen y la guarda ajustada (sin invertir) en URL_PNG.
local function downloadUrl(url)
    local data, err = fetch(url)
    if not data then return false, string.format(_("No se pudo descargar (%s)"), tostring(err)) end
    local RenderImage = require("ui/renderimage")
    local ok, bb = pcall(RenderImage.renderImageData, RenderImage, data, #data, false)
    if not ok or not bb then return false, _("La dirección no es una imagen que se pueda abrir") end
    lfs.mkdir(DIR)
    local canvas = fitOnCanvas(bb, Blitbuffer.COLOR_BLACK)
    local saved = pcall(canvas.writePNG, canvas, URL_PNG)
    canvas:free()
    if not saved then return false, _("No se pudo guardar la imagen") end
    return true
end

local function renderUrl()
    if lfs.attributes(URL_PNG, "mode") ~= "file" then return false end
    local RenderImage = require("ui/renderimage")
    local ok, bb = pcall(RenderImage.renderImageFile, RenderImage, URL_PNG, false)
    if not ok or not bb then return false end
    local canvas = Blitbuffer.new(bb:getWidth(), bb:getHeight(), Blitbuffer.TYPE_BB8)
    canvas:blitFrom(bb, 0, 0, 0, 0, bb:getWidth(), bb:getHeight())
    bb:free()
    return writeScreen(canvas)
end

-- ── Aplicar el modo a los ajustes de KOReader ─────────────────────────────

local RENDER = { cover = renderCover, info = renderInfo, url = renderUrl }

-- Prepara la imagen del modo actual y deja los ajustes de KOReader listos.
local function prepare()
    local mode = getState().mode
    local render = RENDER[mode]
    if render then
        local ok, done = pcall(render)
        if ok and done then
            G_reader_settings:saveSetting("screensaver_type", "document_cover")
            G_reader_settings:saveSetting("screensaver_document_cover", OUT_PNG)
            return
        end
        logger.warn("reposo: no se pudo preparar", mode, done)
        if mode == "cover" then G_reader_settings:saveSetting("screensaver_type", "cover") end
        return
    end
    if mode == "progress" then
        G_reader_settings:saveSetting("screensaver_type", "readingprogress")
    elseif mode == "folder" then
        G_reader_settings:saveSetting("screensaver_type", "random_image")
        G_reader_settings:saveSetting("screensaver_dir", folderDir())
    elseif mode == "none" then
        G_reader_settings:saveSetting("screensaver_type", "disable")
    end
end

-- Se ejecuta justo antes de cada pantalla de reposo.
local Screensaver = require("ui/screensaver")
if not Screensaver._kreposo_wrapped then
    Screensaver._kreposo_wrapped = true
    local orig_setup = Screensaver.setup
    Screensaver.setup = function(self, ...)
        if G_reader_settings:readSetting("kreposo") then pcall(prepare) end
        return orig_setup(self, ...)
    end
end

-- ── Pantalla de la app ────────────────────────────────────────────────────

local PLUGIN_DIR = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "plugins/kappreposo.koplugin"

local MODES = {
    { id = "cover", title = "Portada", short = "Del libro que lees",
      long = "La portada de lo último que has leído, a pantalla completa." },
    { id = "progress", title = "Progreso", short = "Estadísticas de lectura",
      long = "Las estadísticas del libro que lees: páginas, tiempo y ritmo." },
    { id = "info", title = "Información", short = "Hora, libro y batería",
      long = "Hora, libro actual con su progreso, lectura de hoy, batería y espacio libre." },
    { id = "url", title = "De internet", short = "Una imagen por URL" },
    { id = "folder", title = "Mis imágenes", short = "documents/Reposo" },
    { id = "none", title = "Nada", short = "Deja la pantalla igual",
      long = "Al apagar, la pantalla se queda tal como estaba." },
}

local function modeById(id)
    for _k, m in ipairs(MODES) do if m.id == id then return m end end
    return MODES[1]
end

local function icon(id, size)
    return ImageWidget:new{
        file = PLUGIN_DIR .. "/icons/" .. id .. ".svg",
        width = size, height = size, is_icon = true, alpha = true,
    }
end

-- Tarjeta de un modo: icono, nombre y una línea; la elegida con borde grueso.
local Tile = InputContainer:extend{ mode = nil, active = false, width = nil, height = nil, sub = nil, on_tap = nil }

function Tile:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
    local pad = Screen:scaleBySize(12)
    local icon_sz = Screen:scaleBySize(34)
    local border = self.active and Size.border.thick or Size.border.thin
    local text_w = self.width - 2 * pad - icon_sz - Screen:scaleBySize(12) - 2 * border
    self[1] = FrameContainer:new{
        width = self.width, height = self.height,
        bordersize = border, radius = Size.radius.window,
        color = self.active and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY,
        padding = 0, padding_left = pad, padding_right = pad, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        LeftContainer:new{
            dimen = Geom:new{ w = self.width - 2 * pad - 2 * border, h = self.height - 2 * border },
            HorizontalGroup:new{
                align = "center",
                icon(self.mode.id, icon_sz),
                HorizontalSpan:new{ width = Screen:scaleBySize(12) },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = _(self.mode.title), face = Font:getFace("cfont", 20),
                        bold = true, max_width = text_w,
                    },
                    VerticalSpan:new{ width = Screen:scaleBySize(2) },
                    TextWidget:new{
                        text = _(self.sub), face = Font:getFace("cfont", 14),
                        fgcolor = Blitbuffer.COLOR_DARK_GRAY, max_width = text_w,
                    },
                },
            },
        },
    }
end

function Tile:onTap() self.on_tap(self.mode.id); return true end

-- Toque sobre la miniatura: vista previa grande.
local Tappable = InputContainer:extend{ on_tap = nil }

function Tappable:init()
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end

function Tappable:onTap() self.on_tap(); return true end

-- Vista previa a pantalla completa; se cierra con un toque.
local Preview = InputContainer:extend{ name = "kappreposo_preview", covers_fullscreen = true, file = nil }

function Preview:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = self.dimen } } }
    self[1] = ImageWidget:new{ file = self.file, width = self.dimen.w, height = self.dimen.h, file_do_cache = false }
end

function Preview:onTap() UIManager:close(self, "full"); return true end
function Preview:onCloseWidget() UIManager:setDirty(nil, "full") end

local ReposoScreen = InputContainer:extend{ name = SCREEN_NAME, covers_fullscreen = true, plugin = nil }

function ReposoScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        self:build(),
    }
    self[1] = self.body
end

function ReposoScreen:contentHeight()
    if self.plugin.with_bars then
        local ok, UI = pcall(require, "infra/sui_core")
        if ok and UI.getContentHeight then return UI.getContentHeight() end
    end
    return Screen:getHeight()
end

function ReposoScreen:refresh()
    self.body[1] = self:build()
    UIManager:setDirty(self, "ui")
end

local function host(url)
    return url and url:match("^https?://([^/]+)") or nil
end

function ReposoScreen:shortText(m, state)
    if m.id == "url" then return host(state.url) or _(m.short) end
    if m.id == "folder" then
        local n = folderCount()
        if n > 0 then return string.format(n == 1 and _("%d imagen") or _("%d imágenes"), n) end
    end
    return _(m.short)
end

function ReposoScreen:longText(m, state)
    if m.id == "url" then
        if state.url then return string.format(_("Imagen de %s, ajustada a la pantalla."), host(state.url)) end
        return _("Pega la dirección de una imagen y se guarda en el Kindle.")
    elseif m.id == "folder" then
        local n = folderCount()
        if n == 0 then return _("Copia tus imágenes por USB en documents/Reposo; sale una al azar.") end
        return _("Una al azar de documents/Reposo cada vez que apagas la pantalla.")
    end
    return m.long and _(m.long)
end

-- Miniatura de lo que se verá: la imagen real si el modo la genera, o su icono.
function ReposoScreen:thumbnail(mode, tw, th)
    local inner
    if RENDER[mode] then
        local ok, done = pcall(RENDER[mode])
        if ok and done then
            inner = ImageWidget:new{
                file = OUT_PNG, width = tw, height = th, scale_factor = 0, file_do_cache = false,
            }
        end
    end
    inner = inner or icon(mode, Screen:scaleBySize(56))
    return Tappable:new{
        dimen = Geom:new{ w = tw + 2 * Size.border.thin, h = th + 2 * Size.border.thin },
        on_tap = function() self:preview() end,
        FrameContainer:new{
            bordersize = Size.border.thin, padding = 0, margin = 0,
            color = Blitbuffer.COLOR_DARK_GRAY,
            background = Blitbuffer.COLOR_LIGHT_GRAY,
            CenterContainer:new{ dimen = Geom:new{ w = tw, h = th }, inner },
        },
    }
end

function ReposoScreen:build()
    local w, h = Screen:getWidth(), self:contentHeight()
    local side = Screen:scaleBySize(16)
    local inner = w - 2 * side
    local state = getState()
    local current = modeById(state.mode)
    local gray = Blitbuffer.COLOR_DARK_GRAY

    local title = VerticalGroup:new{
        align = "left",
        TextWidget:new{ text = _("Reposo"), face = Font:getFace("cfont", 28), bold = true },
        TextWidget:new{ text = _("Lo que verás al apagar la pantalla"), face = Font:getFace("cfont", 15), fgcolor = gray },
    }
    local title_row = title
    if not self.plugin.with_bars then
        -- Sin SimpleUI no hay barra inferior: botón para cerrar.
        local icon_sz = Screen:scaleBySize(34)
        local title_h = title:getSize().h
        title_row = OverlapGroup:new{
            dimen = Geom:new{ w = inner, h = title_h },
            title,
            RightContainer:new{
                dimen = Geom:new{ w = inner, h = title_h },
                IconButton:new{
                    icon = "close", width = icon_sz, height = icon_sz,
                    padding = Size.padding.default,
                    callback = function() self:onClose() end,
                },
            },
        }
    end
    local header = VerticalGroup:new{
        align = "left",
        VerticalSpan:new{ width = Screen:scaleBySize(8) },
        title_row,
        VerticalSpan:new{ width = Screen:scaleBySize(14) },
    }

    -- Bloque «Ahora»: miniatura y detalle del modo elegido.
    local th = Screen:scaleBySize(196)
    local tw = math.floor(th * Screen:getWidth() / Screen:getHeight())
    local detail_w = inner - tw - Screen:scaleBySize(18)
    local actions = VerticalGroup:new{
        align = "left",
        Button:new{
            text = _("Ver a pantalla completa"), width = detail_w, radius = Size.radius.button,
            bordersize = Size.border.thin, text_font_size = 15,
            enabled = RENDER[state.mode] ~= nil,
            callback = function() self:preview() end,
        },
    }
    if state.mode == "url" then
        actions[#actions + 1] = VerticalSpan:new{ width = Screen:scaleBySize(8) }
        actions[#actions + 1] = Button:new{
            text = _("Cambiar imagen"), width = detail_w, radius = Size.radius.button,
            bordersize = Size.border.thin, text_font_size = 15,
            callback = function() self:askUrl() end,
        }
    end
    local detail = VerticalGroup:new{
        align = "left",
        TextWidget:new{ text = _("AHORA"), face = Font:getFace("cfont", 13), bold = true, fgcolor = gray },
        VerticalSpan:new{ width = Screen:scaleBySize(4) },
        TextWidget:new{ text = _(current.title), face = Font:getFace("cfont", 26), bold = true, max_width = detail_w },
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        TextBoxWidget:new{
            text = self:longText(current, state), face = Font:getFace("cfont", 16), width = detail_w,
            height = Screen:scaleBySize(78), height_adjust = true, height_overflow_show_ellipsis = true,
            fgcolor = gray,
        },
    }
    local detail_h = detail:getSize().h
    local now = HorizontalGroup:new{
        align = "top",
        self:thumbnail(state.mode, tw, th),
        HorizontalSpan:new{ width = Screen:scaleBySize(18) },
        VerticalGroup:new{
            align = "left",
            detail,
            VerticalSpan:new{ width = math.max(Screen:scaleBySize(8), th - detail_h - actions:getSize().h) },
            actions,
        },
    }

    -- Tarjetas de los modos, en dos columnas.
    local gap = Screen:scaleBySize(10)
    local label = TextWidget:new{ text = _("ELIGE"), face = Font:getFace("cfont", 13), bold = true, fgcolor = gray }
    local used = header:getSize().h + now:getSize().h + Screen:scaleBySize(22) + label:getSize().h + Screen:scaleBySize(8)
    local rows_n = math.ceil(#MODES / 2)
    local tile_w = math.floor((inner - gap) / 2)
    local tile_h = math.min(Screen:scaleBySize(84), math.floor((h - used - Screen:scaleBySize(12) - (rows_n - 1) * gap) / rows_n))
    local grid = VerticalGroup:new{ align = "left" }
    for r = 1, rows_n do
        local row = HorizontalGroup:new{}
        for c = 1, 2 do
            local m = MODES[(r - 1) * 2 + c]
            if m then
                if c == 2 then row[#row + 1] = HorizontalSpan:new{ width = gap } end
                row[#row + 1] = Tile:new{
                    mode = m, active = state.mode == m.id, width = tile_w, height = tile_h,
                    sub = self:shortText(m, state),
                    on_tap = function(id) self:choose(id) end,
                }
            end
        end
        if r > 1 then grid[#grid + 1] = VerticalSpan:new{ width = gap } end
        grid[#grid + 1] = row
    end

    return FrameContainer:new{
        width = w, height = h, padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            header,
            now,
            VerticalSpan:new{ width = Screen:scaleBySize(22) },
            label,
            VerticalSpan:new{ width = Screen:scaleBySize(8) },
            grid,
        },
    }
end

function ReposoScreen:setMode(id)
    local s = getState()
    s.mode = id
    saveState(s)
    pcall(prepare)
    self:refresh()
end

function ReposoScreen:choose(id)
    if id == "url" and lfs.attributes(URL_PNG, "mode") ~= "file" then
        return self:askUrl()
    end
    if id == "folder" then
        lfs.mkdir(folderDir())
        if folderCount() == 0 then
            UIManager:show(InfoMessage:new{
                text = _("Copia tus imágenes (JPG o PNG) en la carpeta documents/Reposo. Mientras esté vacía se verá el logo de KOReader."),
            })
        end
    end
    self:setMode(id)
end

function ReposoScreen:askUrl()
    local dialog
    dialog = InputDialog:new{
        title = _("Imagen de internet"),
        input = getState().url or "https://",
        input_hint = "https://…/imagen.jpg",
        description = _("Pega la dirección de una imagen (JPG, PNG, WebP o GIF). Se ajusta a la pantalla y se guarda en el Kindle."),
        buttons = { {
            { text = _("Cancelar"), id = "close", callback = function() UIManager:close(dialog) end },
            { text = _("Descargar"), is_enter_default = true, callback = function()
                local url = dialog:getInputText():gsub("^%s+", ""):gsub("%s+$", "")
                UIManager:close(dialog)
                if not url:find("^https?://.+") then
                    UIManager:show(InfoMessage:new{ text = _("La dirección debe empezar por http:// o https://") })
                    return
                end
                NetworkMgr:runWhenOnline(function() self:downloadUrl(url) end)
            end },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function ReposoScreen:downloadUrl(url)
    local msg = InfoMessage:new{ text = _("Descargando la imagen…") }
    UIManager:show(msg)
    UIManager:forceRePaint()
    local ok, done, err = pcall(downloadUrl, url)
    UIManager:close(msg)
    if not ok or not done then
        UIManager:show(InfoMessage:new{ text = string.format(_("No se pudo usar esa imagen.\n\n%s"), tostring(ok and err or done)) })
        return
    end
    local s = getState()
    s.url = url
    saveState(s)
    self:setMode("url")
    self:preview()
end

function ReposoScreen:preview()
    local mode = getState().mode
    if not RENDER[mode] then
        UIManager:show(InfoMessage:new{ text = _("Este modo no tiene vista previa: lo verás al apagar la pantalla.") })
        return
    end
    local ok, done = pcall(RENDER[mode])
    if not (ok and done) then
        UIManager:show(InfoMessage:new{ text = _("No se pudo preparar la imagen.") })
        return
    end
    UIManager:show(Preview:new{ file = OUT_PNG }, "full")
end

function ReposoScreen:onClose()
    UIManager:close(self)
    return true
end

-- ── Plugin ────────────────────────────────────────────────────────────────

local Reposo = WidgetContainer:extend{ name = "kappreposo", is_doc_only = false }

function Reposo:init()
    local ok_ui, UI = pcall(require, "infra/sui_core")
    if ok_ui and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kappreposo", widget_name = SCREEN_NAME, active_action_id = "kapps_open", is_pageable = false,
        }
        self.with_bars = true
    end
end

function Reposo:onKAppLaunch()
    UIManager:show(ReposoScreen:new{ plugin = self })
    return true
end

return Reposo
