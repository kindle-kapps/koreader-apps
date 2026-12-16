--[[--
Prensa: read the front page of a newspaper offline.

Each newspaper is turned into an EPUB (prensa_edition.lua) inside
documents/Kiosco. The download runs in a subprocess so the Kindle is not blocked.
The favorite newspaper is downloaded once a day on its own when wifi is available.
With SimpleUI, the screen opens inside its interface (Apps tab).
--]]--

local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Edition = require("prensa_edition")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconButton = require("ui/widget/iconbutton")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local NetworkMgr = require("ui/network/manager")
local Notification = require("ui/widget/notification")
local HtmlBoxWidget = require("ui/widget/htmlboxwidget")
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

local ES = require("kappprensa_es")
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

local SCREEN_NAME = "kappprensa_screen"
local ONLINE_NAME = "kappprensa_online"
local SETTINGS_KEY = "kappprensa"
local CHECK_EVERY = 30 * 60      -- check the daily download every 30 min
local RETRY_AFTER = 60 * 60      -- after a failure, do not retry for 1 h

-- ── Settings and state ────────────────────────────────────────────────────

local function getState()
    local s = G_reader_settings:readSetting(SETTINGS_KEY) or {}
    s.max = s.max or 30
    s.keep = s.keep or 7
    if s.images == nil then s.images = true end
    if s.no_night == nil then s.no_night = true end   -- read without night mode
    s.editions = s.editions or {}
    return s
end

local function saveState(s)
    G_reader_settings:saveSetting(SETTINGS_KEY, s)
end

local function today()
    return os.date("%Y-%m-%d")
end

local function editionsDir()
    local home = G_reader_settings:readSetting("home_dir") or "/mnt/us/documents"
    return home .. "/Kiosco"
end

-- Saved editions of a newspaper, from newest to oldest.
local function savedEditions(paper)
    local dir, list = editionsDir(), {}
    if lfs.attributes(dir, "mode") ~= "directory" then return list end
    local prefix = paper.name .. " "
    for f in lfs.dir(dir) do
        local date = f:sub(1, #prefix) == prefix and f:match("(%d%d%d%d%-%d%d%-%d%d)%.epub$")
        if date then list[#list + 1] = { date = date, path = dir .. "/" .. f } end
    end
    table.sort(list, function(a, b) return a.date > b.date end)
    return list
end

local function todayEdition(paper)
    local path = Edition.editionPath(editionsDir(), paper)
    if lfs.attributes(path, "mode") == "file" then return path end
end

local function shortDate(iso)
    local y, m, d = iso:match("(%d+)-(%d+)-(%d+)")
    local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
    return string.format("%d %s", tonumber(d), _(months[tonumber(m)]))
end

-- ── Background download ───────────────────────────────────────────────────

local job = nil          -- { paper, pid, fd, callbacks }
local listeners = {}     -- open screens that want to know when it finishes

local function notifyListeners()
    for screen in pairs(listeners) do
        pcall(screen.refresh, screen)
    end
end

local function finishJob(ok, result, count)
    local done = job
    job = nil
    local state = getState()
    if ok then
        state.editions[done.paper.id] = { date = today(), path = result, count = count }
        state.last_fail = nil
    else
        state.last_fail = os.time()
        logger.warn("prensa: download failed", done.paper.id, result)
    end
    saveState(state)
    notifyListeners()
    for _k, cb in ipairs(done.callbacks) do pcall(cb, ok, result, count) end
end

local function pollJob()
    if not job then return end
    if not ffiUtil.isSubProcessDone(job.pid) then
        UIManager:scheduleIn(2, pollJob)
        return
    end
    local raw = job.fd and ffiUtil.readAllFromFD(job.fd) or ""
    local ok, a, b = raw:match("^(%a+)\t([^\t]*)\t?(.*)$")
    if ok == "ok" then
        finishJob(true, a, tonumber(b))
    else
        finishJob(false, a ~= "" and a or _("The download was interrupted"))
    end
end

local function startDownload(paper, callback)
    if job then
        if job.paper.id == paper.id and callback then
            job.callbacks[#job.callbacks + 1] = callback
            return true
        end
        return false
    end
    local state = getState()
    local dir, max, keep = editionsDir(), state.max, state.keep
    local pid, fd = ffiUtil.runInSubProcess(function(_pid, write_fd)
        local ok, res, n = Edition.build(paper, dir, max, nil, state.images)
        if ok then pcall(Edition.prune, dir, paper, keep) end
        local msg = (ok and "ok" or "err") .. "\t" .. tostring(res):gsub("[\t\n]", " ") .. "\t" .. tostring(n or "")
        ffiUtil.writeToFD(write_fd, msg, true)
    end, true)
    if not pid then
        logger.warn("prensa: could not start the download", fd)
        return false
    end
    job = { paper = paper, pid = pid, fd = fd, callbacks = { callback } }
    notifyListeners()
    UIManager:scheduleIn(2, pollJob)
    return true
end

-- Daily download of the favorite: only with wifi and if today's is not there yet.
local function maybeAutoDownload()
    local state = getState()
    local paper = state.favorite and Edition.paper(state.favorite)
    if not paper or job or todayEdition(paper) then return end
    if state.last_fail and os.time() - state.last_fail < RETRY_AFTER then return end
    if not NetworkMgr:isOnline() then return end
    logger.info("prensa: daily download of", paper.id)
    startDownload(paper, function(ok, _result, count)
        if ok then
            Notification:notify(string.format(_("Newsstand: today's %s is ready (%d stories)"), paper.name, count or 0))
        end
    end)
end

local loop_started = false
local function startDailyLoop()
    if loop_started then return end
    loop_started = true
    local function tick()
        pcall(maybeAutoDownload)
        UIManager:scheduleIn(CHECK_EVERY, tick)
    end
    UIManager:scheduleIn(90, tick)
end

-- ── Online reading ────────────────────────────────────────────────────────

-- Runs `work` showing a notice meanwhile (blocks for a few seconds).
local function withLoading(text, work)
    local msg = InfoMessage:new{ text = text }
    UIManager:show(msg)
    UIManager:forceRePaint()
    local ok, a, b = pcall(work)
    UIManager:close(msg)
    if not ok then
        logger.warn("prensa:", a)
        return nil, _("Unexpected error")
    end
    return a, b
end

-- Online story, with its images, paginated like a book.
local ONLINE_IMG_DIR = "/tmp/kiosco-online"

local ARTICLE_CSS = [[
@page { margin: 0.4em 0; }
body { margin: 0; line-height: 1.35; }
h1 { font-size: 1.35em; line-height: 1.2; margin: 0 0 0.3em; }
p { margin: 0 0 0.7em; text-align: justify; }
.meta { font-size: 0.8em; color: #444; margin-bottom: 0.8em; }
.img { text-align: center; margin: 0.3em 0 0.8em; }
.source { font-size: 0.7em; color: #444; }
]]

local ArticleScreen = InputContainer:extend{
    name = "kappprensa_article",
    covers_fullscreen = true,
    item = nil,
    blocks = nil,
    partial = false,
}

function ArticleScreen:init()
    local w, h = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = w, h = h }
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
        self.key_events.Next = { { Device.input.group.PgFwd } }
        self.key_events.Prev = { { Device.input.group.PgBack } }
    end
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = self.dimen } },
        Swipe = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    local side = Screen:scaleBySize(16)
    local bar_h = Screen:scaleBySize(44)
    self.bar_h = bar_h
    local html = { "<h1>" .. Edition.escape(self.item.title) .. "</h1>",
        '<p class="meta">' .. Edition.escape(self.item.section) .. "</p>" }
    for _k, b in ipairs(self.blocks) do
        if type(b) == "string" then
            html[#html + 1] = "<p>" .. Edition.escape(b) .. "</p>"
        elseif b and b.file then
            html[#html + 1] = '<div class="img"><img src="' .. b.file .. '" width="' .. b.w .. '"/></div>'
        end
    end
    if self.partial then html[#html + 1] = '<p class="meta">' .. _("Only the summary of this story is available.") .. '</p>' end
    html[#html + 1] = '<p class="source">' .. Edition.escape(self.item.link) .. "</p>"

    self.box = HtmlBoxWidget:new{
        dimen = Geom:new{ w = w - 2 * side, h = h - bar_h - Screen:scaleBySize(14) },
    }
    self.box.ges_events = {}   -- taps are handled by this screen
    self.box:setContent(table.concat(html), ARTICLE_CSS, Screen:scaleBySize(19), true, false, ONLINE_IMG_DIR)
    self.page_text = TextWidget:new{ text = "", face = Font:getFace("x_smallinfofont") }

    local top = OverlapGroup:new{
        dimen = Geom:new{ w = w - 2 * side, h = bar_h },
        LeftContainer:new{
            dimen = Geom:new{ w = w - 2 * side, h = bar_h },
            Button:new{
                text = _("‹ Back"), bordersize = 0, text_font_size = 18,
                callback = function() self:onClose() end,
            },
        },
        RightContainer:new{ dimen = Geom:new{ w = w - 2 * side, h = bar_h }, self.page_text },
    }
    self[1] = FrameContainer:new{
        width = w, height = h,
        padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            top,
            self.box,
        },
    }
    self:updatePage()
    if getState().no_night and G_reader_settings:isTrue("night_mode") then
        self.restore_night = true
        logger.info("kiosco: article without night mode")
        UIManager:broadcastEvent(Event:new("SetNightMode", false))
    end
end

function ArticleScreen:updatePage()
    self.page_text:setText(string.format("%d / %d", self.box.page_number, self.box.page_count))
end

function ArticleScreen:goPage(delta)
    local p = self.box.page_number + delta
    if p < 1 or p > self.box.page_count then return true end
    self.box:setPageNumber(p)
    self.box:freeBb()
    self:updatePage()
    UIManager:setDirty(self, "partial")
    return true
end

function ArticleScreen:onNext() return self:goPage(1) end
function ArticleScreen:onPrev() return self:goPage(-1) end

function ArticleScreen:onTap(_arg, ges)
    if ges.pos.y < self.bar_h then return false end   -- let the Back button through
    return self:goPage(ges.pos.x < Screen:getWidth() / 3 and -1 or 1)
end

function ArticleScreen:onSwipe(_arg, ges)
    if ges.direction == "west" then return self:goPage(1) end
    if ges.direction == "east" then return self:goPage(-1) end
    if ges.direction == "south" then return self:onClose() end
end

function ArticleScreen:onClose()
    UIManager:close(self)
    return true
end

function ArticleScreen:onCloseWidget()
    if self.restore_night then
        UIManager:nextTick(function() UIManager:broadcastEvent(Event:new("SetNightMode", true)) end)
    end
    self.box:freeBb()
    if self.box.document then self.box.document:close() end
    require("ffi/util").purgeDir(ONLINE_IMG_DIR)
end

local function showArticle(it)
    NetworkMgr:runWhenOnline(function()
        local with_images = getState().images
        local blocks, partial = withLoading(_("Loading story…"), function()
            local b, p = Edition.article(it, with_images)
            require("ffi/util").purgeDir(ONLINE_IMG_DIR)
            lfs.mkdir(ONLINE_IMG_DIR)
            local k = 0
            for i, x in ipairs(b) do
                if Edition.isImage(x) then
                    k = k + 1
                    local name = "i" .. k .. ".jpg"
                    local iw = Edition.saveImage(x.img, ONLINE_IMG_DIR .. "/" .. name)
                    if iw then x.file, x.w = name, iw else b[i] = false end
                end
            end
            return b, p
        end)
        if not blocks or #blocks == 0 then
            UIManager:show(InfoMessage:new{ text = _("Could not load this story.") })
            return
        end
        UIManager:show(ArticleScreen:new{ item = it, blocks = blocks, partial = partial })
    end)
end

-- Online headlines list: "‹ Back" on the left and its own pages.
-- (A KOReader Menu will not do: SimpleUI repositions its title bar.)
local HeadlineRow = InputContainer:extend{ item = nil, on_tap = nil }

function HeadlineRow:init()
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end

function HeadlineRow:onTap()
    self.on_tap(self.item)
    return true
end

local HeadlinesScreen = InputContainer:extend{
    name = ONLINE_NAME,
    covers_fullscreen = true,
    paper = nil,
    items = nil,
    with_bars = false,
}

function HeadlinesScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.ges_events = { Swipe = { GestureRange:new{ ges = "swipe", range = self.dimen } } }
    self.page = 1
    self.updated = os.date("%H:%M")
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        self:build(),
    }
    self[1] = self.body
end

function HeadlinesScreen:contentHeight()
    if self.with_bars then
        local ok, UI = pcall(require, "infra/sui_core")
        if ok and UI.getContentHeight then return UI.getContentHeight() end
    end
    return Screen:getHeight()
end

function HeadlinesScreen:build()
    local w, h = Screen:getWidth(), self:contentHeight()
    local side = Screen:scaleBySize(14)
    local inner_w = w - 2 * side
    local head_h = Screen:scaleBySize(48)
    local back = Button:new{
        text = _("‹ Back"), bordersize = 0, text_font_size = 18, text_font_bold = true,
        padding_h = 0,
        callback = function() self:onClose() end,
    }
    local header = VerticalGroup:new{
        align = "left",
        LeftContainer:new{
            dimen = Geom:new{ w = inner_w, h = head_h },
            HorizontalGroup:new{
                back,
                HorizontalSpan:new{ width = Screen:scaleBySize(14) },
                TextWidget:new{
                    text = string.format(_("%s · online"), self.paper.name),
                    face = Font:getFace("cfont", 22), bold = true,
                    max_width = inner_w - back:getSize().w - Screen:scaleBySize(14),
                },
            },
        },
        TextWidget:new{
            text = string.format(_("%d stories · updated at %s"), #self.items, self.updated),
            face = Font:getFace("x_smallinfofont"),
            fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        LineWidget:new{ dimen = Geom:new{ w = inner_w, h = Size.line.medium }, background = Blitbuffer.COLOR_LIGHT_GRAY },
    }
    local footer_h = Screen:scaleBySize(44)
    local per_page = 5
    local row_h = math.floor((h - header:getSize().h - footer_h) / per_page)
    local pages = math.max(1, math.ceil(#self.items / per_page))
    self.pages = pages
    self.page = math.min(math.max(1, self.page), pages)
    local rows = VerticalGroup:new{ align = "left" }
    local first = (self.page - 1) * per_page + 1
    for i = first, math.min(#self.items, first + per_page - 1) do
        local it = self.items[i]
        rows[#rows + 1] = HeadlineRow:new{
            item = it,
            on_tap = function(x) showArticle(x) end,
            dimen = Geom:new{ w = inner_w, h = row_h },
            LeftContainer:new{
                dimen = Geom:new{ w = inner_w, h = row_h },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{
                        text = it.section, face = Font:getFace("x_smallinfofont"),
                        max_width = inner_w, fgcolor = Blitbuffer.COLOR_DARK_GRAY,
                    },
                    TextBoxWidget:new{
                        text = it.title,
                        face = Font:getFace("cfont", 18),
                        width = inner_w,
                        height = row_h - Screen:scaleBySize(34),
                        height_adjust = true, height_overflow_show_ellipsis = true,
                    },
                },
            },
        }
        rows[#rows + 1] = LineWidget:new{ dimen = Geom:new{ w = inner_w, h = Size.line.thin }, background = Blitbuffer.COLOR_LIGHT_GRAY }
    end
    local nav_w = Screen:scaleBySize(64)
    local footer = HorizontalGroup:new{
        Button:new{ text = "‹", width = nav_w, bordersize = 0, text_font_size = 26, enabled = self.page > 1,
            callback = function() self:goPage(-1) end },
        TextWidget:new{ text = string.format("  %d / %d  ", self.page, pages), face = Font:getFace("smallinfofont") },
        Button:new{ text = "›", width = nav_w, bordersize = 0, text_font_size = 26, enabled = self.page < pages,
            callback = function() self:goPage(1) end },
    }
    local gap = math.max(0, h - header:getSize().h - rows:getSize().h - footer_h)
    return FrameContainer:new{
        width = w, height = h,
        padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            header,
            rows,
            VerticalSpan:new{ width = gap },
            CenterContainer:new{ dimen = Geom:new{ w = inner_w, h = footer_h }, footer },
        },
    }
end

function HeadlinesScreen:goPage(delta)
    local p = self.page + delta
    if p < 1 or p > self.pages then return true end
    self.page = p
    self.body[1] = self:build()
    UIManager:setDirty(self, "ui")
    return true
end

function HeadlinesScreen:onSwipe(_arg, ges)
    if ges.direction == "west" then return self:goPage(1) end
    if ges.direction == "east" then return self:goPage(-1) end
end

function HeadlinesScreen:onClose()
    UIManager:close(self)
    return true
end

local function showOnline(paper, with_bars)
    NetworkMgr:runWhenOnline(function()
        local items, err = withLoading(string.format(_("Loading the front page of %s…"), paper.name), function()
            return Edition.headlines(paper, 80)
        end)
        if not items then
            UIManager:show(InfoMessage:new{ text = string.format(_("Could not load %s.\n\n%s"), paper.name, tostring(err)) })
            return
        end
        UIManager:show(HeadlinesScreen:new{ paper = paper, items = items, with_bars = with_bars })
    end)
end

-- ── Screen ────────────────────────────────────────────────────────────────

local PaperRow = InputContainer:extend{
    paper = nil, width = nil, height = nil, on_tap = nil, on_hold = nil, body = nil,
}

function PaperRow:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
        Hold = { GestureRange:new{ ges = "hold", range = function() return self.dimen end } },
    }
    self[1] = LeftContainer:new{ dimen = Geom:new{ w = self.width, h = self.height }, self.body }
end

function PaperRow:onTap() self.on_tap(self.paper); return true end
function PaperRow:onHold() self.on_hold(self.paper); return true end

local NewsstandScreen = InputContainer:extend{
    name = SCREEN_NAME,
    covers_fullscreen = true,
    plugin = nil,
}

function NewsstandScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.category = nil   -- nil = all
    self.page = 1
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        self:buildContent(),
    }
    self[1] = self.body
    listeners[self] = true
end

function NewsstandScreen:onCloseWidget()
    listeners[self] = nil
end

function NewsstandScreen:contentHeight()
    if self.plugin.with_bars then
        local ok, UI = pcall(require, "infra/sui_core")
        if ok and UI.getContentHeight then return UI.getContentHeight() end
    end
    return Screen:getHeight()
end

function NewsstandScreen:refresh()
    self.body[1] = self:buildContent()
    UIManager:setDirty(self, "ui")
end

function NewsstandScreen:statusText(paper, state)
    if job and job.paper.id == paper.id then return _("Downloading today's edition…") end
    local info = state.editions[paper.id]
    if todayEdition(paper) then
        if info and info.date == today() and info.count then
            return string.format(_("Saved today: %d stories"), info.count)
        end
        return _("Today's edition saved")
    end
    local saved = savedEditions(paper)
    if saved[1] then return string.format(_("Last saved: %s"), shortDate(saved[1].date)) end
    return _("No saved edition")
end

-- Monogram of each source (black square with initials).
local MONOGRAMS = {
    elpais = "EP", elmundo = "EM", abc = "ABC", lavanguardia = "LV", ["20minutos"] = "20",
    hobbyconsolas = "HC", ["3djuegos"] = "3D", hola = "¡H!", diezminutos = "10",
    vogue = "V", elle = "E", xataka = "X", genbeta = "G", muyinteresante = "MI",
    motorpasion = "MP", directoalpaladar = "DP",
}

local function monogram(paper, size)
    local text = MONOGRAMS[paper.id] or paper.name:sub(1, 2):upper()
    local fsize = #text >= 3 and 16 or 22
    return FrameContainer:new{
        bordersize = 0, padding = 0, margin = 0, radius = Size.radius.window,
        background = Blitbuffer.COLOR_BLACK,
        CenterContainer:new{
            dimen = Geom:new{ w = size, h = size },
            TextWidget:new{
                text = text, face = Font:getFace("cfont", fsize), bold = true,
                fgcolor = Blitbuffer.COLOR_WHITE,
            },
        },
    }
end

function NewsstandScreen:paperCard(paper, state, width, height, featured)
    local is_fav = state.favorite == paper.id
    local ready = todayEdition(paper) ~= nil
    local pad = Screen:scaleBySize(10)
    local border = featured and Size.border.thick or Size.border.thin
    local mono = featured and Screen:scaleBySize(64) or Screen:scaleBySize(50)
    local btn_w = Screen:scaleBySize(122)
    local inner_h = height - 2 * border
    local text_w = width - 2 * pad - 2 * border - mono - btn_w - Screen:scaleBySize(20)

    local info = VerticalGroup:new{ align = "left" }
    if featured then
        info[#info + 1] = TextWidget:new{
            text = _("★ YOUR FAVORITE"), face = Font:getFace("cfont", 12), bold = true,
            fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        }
        info[#info + 1] = VerticalSpan:new{ width = Screen:scaleBySize(2) }
    end
    info[#info + 1] = TextWidget:new{
        text = paper.name, face = Font:getFace("cfont", featured and 24 or 20),
        bold = true, max_width = text_w,
    }
    info[#info + 1] = VerticalSpan:new{ width = Screen:scaleBySize(3) }
    local sub = self:statusText(paper, state)
    if not featured and not self.category then sub = _(paper.category) .. " · " .. sub end
    info[#info + 1] = TextBoxWidget:new{
        text = sub, face = Font:getFace("cfont", 14), width = text_w,
        height = Screen:scaleBySize(40), height_adjust = true, height_overflow_show_ellipsis = true,
        fgcolor = Blitbuffer.COLOR_DARK_GRAY,
    }

    local buttons = VerticalGroup:new{
        Button:new{
            text = _("Online"), width = btn_w, bordersize = Size.border.thin,
            radius = Size.radius.button, text_font_size = 15, padding_v = Size.padding.small,
            callback = function() showOnline(paper, self.plugin.with_bars) end,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        Button:new{
            text = ready and _("Read saved") or _("Download"), width = btn_w,
            bordersize = ready and Size.border.thick or Size.border.thin,
            radius = Size.radius.button, text_font_size = 15, text_font_bold = ready,
            padding_v = Size.padding.small,
            enabled = not (job and job.paper.id == paper.id),
            callback = function() self:primary(paper) end,
        },
    }

    local content_w = width - 2 * pad - 2 * border
    local body = FrameContainer:new{
        width = width, height = height,
        bordersize = border, radius = Size.radius.window,
        color = (featured or is_fav) and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY,
        padding = 0, padding_left = pad, padding_right = pad, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = content_w, h = inner_h },
            LeftContainer:new{
                dimen = Geom:new{ w = content_w, h = inner_h },
                HorizontalGroup:new{
                    align = "center",
                    monogram(paper, mono),
                    HorizontalSpan:new{ width = Screen:scaleBySize(12) },
                    info,
                },
            },
            RightContainer:new{ dimen = Geom:new{ w = content_w, h = inner_h }, buttons },
        },
    }
    return PaperRow:new{
        paper = paper, width = width, height = height, body = body,
        on_tap = function(p) showOnline(p, self.plugin.with_bars) end,
        on_hold = function(p) self:showMenu(p) end,
    }
end

function NewsstandScreen:buildContent()
    local w, h = Screen:getWidth(), self:contentHeight()
    local side = Screen:scaleBySize(16)
    local inner_w = w - 2 * side
    local state = getState()
    local fav = state.favorite and Edition.paper(state.favorite)
    local gray = Blitbuffer.COLOR_DARK_GRAY

    local icon_sz = Screen:scaleBySize(34)
    local actions = HorizontalGroup:new{
        IconButton:new{
            icon = "appbar.settings", width = icon_sz, height = icon_sz,
            padding = Size.padding.default,
            callback = function() self:showSettings() end,
        },
    }
    if not self.plugin.with_bars then
        actions[#actions + 1] = IconButton:new{
            icon = "close", width = icon_sz, height = icon_sz,
            padding = Size.padding.default,
            callback = function() self:onClose() end,
        }
    end
    local header_h = Screen:scaleBySize(60)
    local top = VerticalGroup:new{
        align = "left",
        VerticalSpan:new{ width = Screen:scaleBySize(8) },
        OverlapGroup:new{
            dimen = Geom:new{ w = inner_w, h = header_h },
            LeftContainer:new{
                dimen = Geom:new{ w = inner_w, h = header_h },
                VerticalGroup:new{
                    align = "left",
                    TextWidget:new{ text = "K-Newsstand", face = Font:getFace("cfont", 28), bold = true },
                    TextWidget:new{
                        text = string.format(_("%d newspapers and magazines"), #Edition.PAPERS),
                        face = Font:getFace("cfont", 15), fgcolor = gray,
                    },
                },
            },
            RightContainer:new{ dimen = Geom:new{ w = inner_w, h = header_h }, actions },
        },
        VerticalSpan:new{ width = Screen:scaleBySize(10) },
    }

    -- Featured favorite (only in "All", on the first page).
    local show_featured = fav and not self.category and self.page == 1
    if show_featured then
        top[#top + 1] = self:paperCard(fav, state, inner_w, Screen:scaleBySize(108), true)
        top[#top + 1] = VerticalSpan:new{ width = Screen:scaleBySize(14) }
    end

    -- Filters: the selected one with a thick border and bold.
    local LABELS = { ["Celebrity & fashion"] = "Celebrity" }
    local chips = { { nil, _("All") } }
    for _k, c in ipairs(Edition.CATEGORIES) do chips[#chips + 1] = { c, _(LABELS[c] or c) } end
    local chip_gap = Screen:scaleBySize(6)
    local chip_w = math.floor((inner_w - 3 * chip_gap) / 4)
    local row
    for i, c in ipairs(chips) do
        if (i - 1) % 4 == 0 then
            if row then top[#top + 1] = row; top[#top + 1] = VerticalSpan:new{ width = chip_gap } end
            row = HorizontalGroup:new{}
        else
            row[#row + 1] = HorizontalSpan:new{ width = chip_gap }
        end
        local selected = self.category == c[1]
        row[#row + 1] = Button:new{
            text = c[2], width = chip_w,
            bordersize = selected and Size.border.thick or Size.border.thin,
            radius = Size.radius.button,
            text_font_size = 14, text_font_bold = selected,
            padding_v = Size.padding.small,
            callback = function() self.category = c[1]; self.page = 1; self:refresh() end,
        }
    end
    top[#top + 1] = row
    top[#top + 1] = VerticalSpan:new{ width = Screen:scaleBySize(12) }

    -- Sources of the category; the favorite is already on top in "All".
    local sources = {}
    for _k, p in ipairs(Edition.PAPERS) do
        if not self.category or p.category == self.category then
            if not (fav and fav.id == p.id and not self.category) then
                if fav and fav.id == p.id then table.insert(sources, 1, p) else sources[#sources + 1] = p end
            end
        end
    end
    local card_h = Screen:scaleBySize(84)
    local card_gap = Screen:scaleBySize(8)
    local footer_h = Screen:scaleBySize(40)
    -- The featured card height changes between pages: it is computed with that of page 1
    -- so pages do not shift.
    local avail = h - top:getSize().h - footer_h
    local per_page = math.max(1, math.floor((avail + card_gap) / (card_h + card_gap)))
    local pages = math.max(1, math.ceil(#sources / per_page))
    self.page = math.min(math.max(1, self.page), pages)
    local cards = VerticalGroup:new{ align = "left" }
    local first = (self.page - 1) * per_page + 1
    for idx = first, math.min(#sources, first + per_page - 1) do
        if idx > first then cards[#cards + 1] = VerticalSpan:new{ width = card_gap } end
        cards[#cards + 1] = self:paperCard(sources[idx], state, inner_w, card_h, false)
    end

    local footer
    if pages > 1 then
        local nav_w = Screen:scaleBySize(64)
        footer = HorizontalGroup:new{
            Button:new{
                text = "‹", width = nav_w, bordersize = 0, text_font_size = 26,
                enabled = self.page > 1,
                callback = function() self.page = self.page - 1; self:refresh() end,
            },
            TextWidget:new{ text = string.format("  %d / %d  ", self.page, pages), face = Font:getFace("smallinfofont") },
            Button:new{
                text = "›", width = nav_w, bordersize = 0, text_font_size = 26,
                enabled = self.page < pages,
                callback = function() self.page = self.page + 1; self:refresh() end,
            },
        }
    else
        footer = TextWidget:new{
            text = fav and _("Long-press a source for more options")
                or _("Long-press a source to make it your favorite"),
            face = Font:getFace("cfont", 14), fgcolor = gray,
        }
    end
    local gap = math.max(0, h - top:getSize().h - cards:getSize().h - footer_h)

    return FrameContainer:new{
        width = w, height = h,
        padding = 0, padding_left = side, padding_right = side,
        bordersize = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "left",
            top,
            cards,
            VerticalSpan:new{ width = gap },
            CenterContainer:new{ dimen = Geom:new{ w = inner_w, h = footer_h }, footer },
        },
    }
end

function NewsstandScreen:openEdition(path)
    UIManager:close(self)
    UIManager:nextTick(function()
        require("apps/reader/readerui"):showReader(path)
    end)
end

-- Tap: read today's edition, or download it if it is not there yet.
function NewsstandScreen:primary(paper)
    local path = todayEdition(paper)
    if path then return self:openEdition(path) end
    self:download(paper)
end

function NewsstandScreen:download(paper)
    if job then
        UIManager:show(InfoMessage:new{
            text = string.format(_("%s is already downloading. Wait for it to finish."), job.paper.name),
            timeout = 3,
        })
        return
    end
    NetworkMgr:runWhenOnline(function()
        local started = startDownload(paper, function(ok, result, count)
            if not ok then
                UIManager:show(InfoMessage:new{ text = string.format(_("Could not download %s.\n\n%s"), paper.name, tostring(result)) })
                return
            end
            if not listeners[self] then
                Notification:notify(string.format(_("Newsstand: %s is ready (%d stories)"), paper.name, count or 0))
                return
            end
            UIManager:show(ConfirmBox:new{
                text = string.format(_("Today's %s is ready: %d stories.\n\nRead it now?"), paper.name, count or 0),
                ok_text = _("Read"),
                cancel_text = _("Later"),
                ok_callback = function() self:openEdition(result) end,
            })
        end)
        if started then
            UIManager:show(InfoMessage:new{
                text = string.format(_("Downloading %s…\n\nIt takes about a minute. You can keep using the Kindle meanwhile."), paper.name),
                timeout = 4,
            })
        end
    end)
end

function NewsstandScreen:showMenu(paper)
    local state = getState()
    local is_fav = state.favorite == paper.id
    local dialog
    local buttons = {}
    local path = todayEdition(paper)
    buttons[#buttons + 1] = { { text = _("Read online (latest news)"), callback = function()
        UIManager:close(dialog); showOnline(paper, self.plugin.with_bars)
    end } }
    if path then
        buttons[#buttons + 1] = { { text = _("Read today's saved edition"), callback = function()
            UIManager:close(dialog); self:openEdition(path)
        end } }
    end
    buttons[#buttons + 1] = { { text = path and _("Download today's again") or _("Download today's edition"), callback = function()
        UIManager:close(dialog); self:download(paper)
    end } }
    buttons[#buttons + 1] = { { text = is_fav and _("Remove from favorites") or _("Make favorite (daily download)"), callback = function()
        UIManager:close(dialog)
        local s = getState()
        s.favorite = (not is_fav) and paper.id or nil
        s.last_fail = nil
        saveState(s)
        self:refresh()
        if not is_fav then
            UIManager:show(InfoMessage:new{
                text = string.format(_("%s is your favorite. It will download by itself every day the first time the Kindle has wifi."), paper.name),
                timeout = 4,
            })
            UIManager:scheduleIn(1, maybeAutoDownload)
        end
    end } }
    for _k, ed in ipairs(savedEditions(paper)) do
        if ed.date ~= today() then
            buttons[#buttons + 1] = { { text = string.format(_("Read edition of %s"), shortDate(ed.date)), callback = function()
                UIManager:close(dialog); self:openEdition(ed.path)
            end } }
        end
    end
    dialog = ButtonDialog:new{ title = paper.name, title_align = "center", buttons = buttons }
    UIManager:show(dialog)
end

function NewsstandScreen:showSettings()
    local state = getState()
    local function mark(on, text) return (on and "✓ " or "") .. text end
    local dialog
    local function set(key, value)
        return function()
            local s = getState(); s[key] = value; saveState(s)
            UIManager:close(dialog)
            self:refresh()
        end
    end
    dialog = ButtonDialog:new{
        title = _("Newsstand settings"),
        title_align = "center",
        buttons = {
            {
                { text = mark(state.max == 20, _("20 stories")), callback = set("max", 20) },
                { text = mark(state.max == 30, _("30 stories")), callback = set("max", 30) },
                { text = mark(state.max == 50, _("50 stories")), callback = set("max", 50) },
            },
            {
                { text = mark(state.keep == 3, _("Keep 3 days")), callback = set("keep", 3) },
                { text = mark(state.keep == 7, _("7 days")), callback = set("keep", 7) },
                { text = mark(state.keep == 14, _("14 days")), callback = set("keep", 14) },
            },
            {
                { text = mark(state.images, _("With images")), callback = set("images", true) },
                { text = mark(not state.images, _("No images")), callback = set("images", false) },
            },
            {
                { text = mark(state.no_night, _("Read without night mode")), callback = set("no_night", true) },
                { text = mark(not state.no_night, _("Respect night mode")), callback = set("no_night", false) },
            },
        },
    }
    UIManager:show(dialog)
end

function NewsstandScreen:onClose()
    UIManager:close(self)
    return true
end

-- ── Plugin ────────────────────────────────────────────────────────────────

local Newsstand = WidgetContainer:extend{
    name = "kappprensa",
    is_doc_only = false,
}

function Newsstand:init()
    Dispatcher:registerAction("kappprensa_open", {
        category = "none", event = "KAppLaunchPrensa", title = "K-Newsstand", general = true,
    })
    local ok_ui, UI = pcall(require, "infra/sui_core")
    if ok_ui and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kappprensa_online",
            widget_name = ONLINE_NAME,
            active_action_id = "kapps_open",
            is_pageable = false,
        }
        UI.BarInjection.register{
            id = "kappprensa",
            widget_name = SCREEN_NAME,
            active_action_id = "kapps_open",
            is_pageable = false,
        }
        self.with_bars = true
    end
    startDailyLoop()
end

function Newsstand:onReaderReady()
    local file = self.ui and self.ui.document and self.ui.document.file
    if file and file:find(editionsDir(), 1, true) == 1
        and getState().no_night and G_reader_settings:isTrue("night_mode") then
        self.restore_night = true
        logger.info("kiosco: edition without night mode")
        self.ui:handleEvent(Event:new("SetNightMode", false))
    end
end

function Newsstand:onCloseDocument()
    if self.restore_night then
        self.restore_night = nil
        UIManager:nextTick(function() UIManager:broadcastEvent(Event:new("SetNightMode", true)) end)
    end
end

function Newsstand:onKAppLaunch()
    UIManager:show(NewsstandScreen:new{ plugin = self })
    return true
end

Newsstand.onKAppLaunchPrensa = Newsstand.onKAppLaunch

function Newsstand:onResume()
    UIManager:scheduleIn(30, maybeAutoDownload)
end

function Newsstand:onNetworkConnected()
    UIManager:scheduleIn(5, maybeAutoDownload)
end

return Newsstand
