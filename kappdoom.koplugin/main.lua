local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local Device = require("device")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local IconButton = require("ui/widget/iconbutton")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local NetworkMgr = require("ui/network/manager")
local OverlapGroup = require("ui/widget/overlapgroup")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ffi = require("ffi")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Screen = Device.screen

local ES = require("kappdoom_es")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en"
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local SCREEN_NAME = "kappdoom_screen"
local DATA = "/mnt/us/koreader/data/kappdoom"
local BINARY = DATA .. "/kindle-doom-armel"
local LOG = DATA .. "/launch.log"
local WADS = { "doom.wad", "doom2.wad", "freedoom1.wad", "freedoom2.wad" }
local WAD_DIRS = { "/mnt/us/doom/", "/mnt/us/documents/doom/" }

local function isIwad(path)
    if lfs.attributes(path, "mode") ~= "file" then return false end
    local file = io.open(path, "rb")
    if not file then return false end
    local magic = file:read(4)
    file:close()
    return magic == "IWAD"
end

local function dataReady()
    return lfs.attributes(DATA, "mode") == "directory" or lfs.mkdir(DATA)
end

local function shellQuote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function notify(text, timeout)
    UIManager:show(InfoMessage:new{ text = text, timeout = timeout })
end

local function scale(px)
    return Screen:scaleBySize(px)
end

local function paragraph(text, width, font_size)
    return TextBoxWidget:new{
        text = text, width = width, face = Font:getFace("cfont", scale(font_size)),
        fgcolor = Blitbuffer.COLOR_DARK_GRAY,
    }
end

local DoomScreen = InputContainer:extend{ name = SCREEN_NAME, covers_fullscreen = true }

function DoomScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self.body = FrameContainer:new{
        bordersize = 0, padding = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        self:build(),
    }
    self[1] = self.body
end

function DoomScreen:build()
    local outer_width = Screen:getWidth()
    local height = self.plugin.with_bars and self.plugin.simpleui.getContentHeight() or Screen:getHeight()
    local margin = scale(16)
    local width = outer_width - 2 * margin
    local title = OverlapGroup:new{
        dimen = Geom:new{ w = width, h = scale(42) },
        TextWidget:new{ text = "K-DOOM", face = Font:getFace("cfont", scale(28)), bold = true },
    }
    if not self.plugin.with_bars then
        title[2] = IconButton:new{
            icon = "close", width = scale(24), height = scale(24), padding = scale(9),
            overlap_align = "right", callback = function() self:onClose() end,
        }
    end
    local groups = VerticalGroup:new{
        align = "left",
        title,
        VerticalSpan:new{ width = scale(4) },
    }
    local function add(widget)
        groups[#groups + 1] = widget
        groups[#groups + 1] = VerticalSpan:new{ width = scale(8) }
    end
    local function action(text, enabled, callback)
        add(Button:new{
            text = text, enabled = enabled, callback = callback, width = width,
            bordersize = Size.border.thin, radius = Size.radius.button,
        })
    end

    local plugin = self.plugin
    if not plugin.supported then
        add(paragraph(_("This launcher requires a Kindle Basic (8th generation) with KOReader autostart."),
            width, 15))
    else
        local installed = lfs.attributes(BINARY, "mode") == "file"
        if not installed then
            action(plugin.downloading and _("Downloading and verifying the game engine…")
                or _("Download game engine"), not plugin.downloading, function() plugin:download() end)
        end
        add(TextWidget:new{
            text = _("Game files"), face = Font:getFace("cfont", scale(13)),
            fgcolor = Blitbuffer.COLOR_DARK_GRAY, bold = true,
        })
        local found = false
        for _i, name in ipairs(WADS) do
            for _j, directory in ipairs(WAD_DIRS) do
                local path = directory .. name
                if isIwad(path) then
                    found = true
                    action(string.format(_("Play %s"), name), installed and not plugin.launching,
                        function() plugin:play(path) end)
                    break
                end
            end
        end
        if not found then
            add(paragraph(_("No WAD found. Copy doom.wad, doom2.wad or a Freedoom WAD into /mnt/us/documents/doom."),
                width, 15))
        end
        add(paragraph(_("Use the arrow pad to move and turn. Use FIRE to shoot, USE to open doors and EXIT to return to KOReader."),
            width, 15))
    end
    return FrameContainer:new{
        width = outer_width, height = height, padding = margin, bordersize = 0, margin = 0,
        groups,
    }
end

function DoomScreen:refresh()
    local body = self:build()
    self.body[1]:free()
    self.body[1] = body
    UIManager:setDirty(self, "ui")
end

function DoomScreen:onClose()
    UIManager:close(self)
    return true
end

function DoomScreen:onCloseWidget()
    self.plugin.screen = nil
    self:free()
end

local Doom = WidgetContainer:extend{ name = "kappdoom", is_doc_only = false }

function Doom:init()
    self.supported = Device:isKindle() and Device.model == "KindleBasic2"
    local ok, UI = pcall(require, "infra/sui_core")
    if ok and UI.getContentHeight and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kappdoom", widget_name = SCREEN_NAME, active_action_id = "kapps_open", is_pageable = false,
        }
        self.simpleui = UI
        self.with_bars = true
    end
end

function Doom:onKAppLaunch()
    if not self.screen then
        self.screen = DoomScreen:new{ plugin = self }
        UIManager:show(self.screen)
    end
    return true
end

function Doom:download()
    if self.downloading then return end
    NetworkMgr:runWhenOnline(function()
        if self.downloading then return end
        if not dataReady() then
            notify(_("Could not open the DOOM data folder."))
            return
        end
        local pid, fd = ffiUtil.runInSubProcess(function(_pid, write_fd)
            local ok, err = pcall(function() require("kappdoom_download").install(BINARY) end)
            if not ok then
                os.remove(BINARY .. ".download")
                logger.warn("kappdoom: download failed", err)
            end
            ffiUtil.writeToFD(write_fd, ok and "ok" or "error", true)
        end, true)
        if not pid then
            logger.warn("kappdoom: could not start download worker", fd)
            notify(_("Could not download or verify the game engine. Check Wi-Fi and try again."))
            return
        end
        self.downloading = true
        if self.screen then self.screen:refresh() end
        local function poll()
            if not ffiUtil.isSubProcessDone(pid) then
                UIManager:scheduleIn(1, poll)
                return
            end
            self.downloading = false
            if ffiUtil.readAllFromFD(fd) ~= "ok" then
                notify(_("Could not download or verify the game engine. Check Wi-Fi and try again."))
            end
            if self.screen then self.screen:refresh() end
        end
        UIManager:scheduleIn(1, poll)
    end)
end

function Doom:play(wad)
    if self.launching or not isIwad(wad) then return end
    if not dataReady() then
        notify(_("Could not open the DOOM data folder."))
        return
    end
    local log = io.open(LOG, "a")
    if not log then
        notify(_("Could not start DOOM. See /mnt/us/koreader/data/kappdoom/launch.log."))
        return
    end
    local log_start = log:seek("end")
    log:close()
    -- Own session: stopping the KOReader Upstart job signals its whole process group.
    local command = "exec setsid nohup sh -c " .. shellQuote(require("kappdoom_launch"))
        .. " kappdoom " .. shellQuote(DATA) .. " " .. shellQuote(wad)
        .. " " .. tostring(ffi.C.getpid()) .. " </dev/null >>" .. shellQuote(LOG) .. " 2>&1"
    UIManager:broadcastEvent(Event:new("FlushSettings"))
    G_reader_settings:flush()
    local pid, err = ffiUtil.runInSubProcess(function()
        -- Do not keep KOReader's input/display descriptors open in the supervisor.
        local fds = {}
        for name in lfs.dir("/proc/self/fd") do
            local fd = tonumber(name)
            if fd and fd > 2 then fds[#fds + 1] = fd end
        end
        for _i, fd in ipairs(fds) do ffi.C.close(fd) end
        ffi.C.execl("/bin/sh", "sh", "-c", command, nil)
    end, false, true)
    if not pid then
        logger.warn("kappdoom: could not start launch supervisor", err)
        notify(_("Could not start DOOM. See /mnt/us/koreader/data/kappdoom/launch.log."))
        return
    end
    self.launching = true
    notify(_("Starting DOOM…"), 2)
    UIManager:scheduleIn(6, function()
        -- If this instance is still running, the handoff did not complete.
        self.launching = false
        local current = io.open(LOG, "r")
        if current then
            current:seek("set", log_start or 0)
            logger.warn("kappdoom: KOReader did not stop", current:read(4096))
            current:close()
        end
        if self.screen then self.screen:refresh() end
        notify(_("Could not start DOOM. See /mnt/us/koreader/data/kappdoom/launch.log."))
    end)
end

return Doom
