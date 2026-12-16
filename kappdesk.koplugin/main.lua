local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappdesk_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappdesk", is_doc_only = false }

local lfs=require("libs/libkoreader-lfs")
local DocSettings=require("docsettings")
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

local function reading()
    local db
    local ok, minutes, pages = pcall(function()
        local file = require("datastorage"):getSettingsDir().."/statistics.sqlite3"
        if not require("libs/libkoreader-lfs").attributes(file) then return end
        db = require("lua-ljsqlite3/init").open(file)
        local seconds,n = db:rowexec([[SELECT COALESCE(SUM(duration),0),COUNT(*) FROM page_stat_data
            WHERE start_time >= strftime('%s','now','localtime','start of day','utc')]])
        return math.floor(tonumber(seconds)/60),tonumber(n)
    end)
    if db then db:close() end
    if ok then return minutes,pages end
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Desk")
    local ui=self.ui or {}
    if ui.document and ui.statistics and ui.statistics.insertDB then pcall(ui.statistics.insertDB,ui.statistics) end
    local hasBook,book=pcall(currentBook,ui)
    local goal = G_reader_settings:readSetting("kappdesk_goal") or 30
    -- Other K-Apps' icons, when they are installed next to this one.
    local function icon(app, fallback)
        local file = self.path and self.path:gsub("[^/]+/?$","")..app..".koplugin/icon.svg"
        if file and lfs.attributes(file,"mode")=="file" then return file end
        return fallback
    end
    local function weather()
        p:input(_("Send city to wttr.in"), G_reader_settings:readSetting("kappdesk_city"), _("Cancel"), _("Get weather"), function(city)
            if p:busy(_("Getting weather…"), function()
                local url = "https://wttr.in/"..require("socket.url").escape(city).."?format=%C+%t&lang="..(isSpanish() and "es" or "en")
                local su = require("socketutil")
                local http = require("socket.http")
                su:set_timeout(5,10)
                local ok, text, code = pcall(http.request,url)
                su:reset_timeout()
                assert(ok and code == 200 and text and #text < 160 and not text:find("<"))
                G_reader_settings:saveSetting("kappdesk_city",city)
                G_reader_settings:saveSetting("kappdesk_forecast",city.." · "..text.." · "..os.date("%d/%m %H:%M"))
            end, _("Weather unavailable")) then p:refresh() end
        end)
    end
    local function changeGoal()
        goal = ({[15]=30,[30]=45,[45]=60,[60]=90})[goal] or 15
        G_reader_settings:saveSetting("kappdesk_goal",goal)
        p:refresh()
    end
    function p:render()
        local power = require("device"):getPowerDevice()
        local level = power and power:getCapacity()
        local date = os.date("%Y-%m-%d")
        self:hero{value=os.date("%H:%M"),caption=string.format(_("%s · battery %s %%"),os.date("%d/%m/%Y"),level or "—")}
        local hidden=G_reader_settings:readSetting("kapps_hidden_widgets") or {}
        local min,pages = reading()
        self:item{title=string.format(_("%s of %d min · %s pages"), min or "—", goal, pages or "—"),
            subtitle=_("Reading today · tap to change the goal"),icon=icon("kappwrapped","book.opened"),
            value=string.format("%d %%",math.min(100,math.floor(100*(min or 0)/goal))),value_bold=true,
            on_tap=changeGoal,chevron=false}
        if not hidden.book and hasBook and book then
            self:item{title=book.title,subtitle=string.format(_("Reading · %d %%"),(book.percent or 0)*100),
                icon="book.opened",on_tap=function() self:view(book.title,book.authors or "") end}
        end
        if not hidden.weather then
            local forecast = G_reader_settings:readSetting("kappdesk_forecast")
            self:item{title=forecast or _("Get weather"),subtitle=forecast and "wttr.in" or _("Asks wttr.in for your city"),
                icon=icon("kappdesk","appbar.contrast"),on_tap=weather}
        end
        local events = {}
        for _i,e in ipairs(G_reader_settings:readSetting("kappcalendar_events") or {}) do
            if e.date >= date then events[#events+1] = e.date.."   "..e.text end
        end
        table.sort(events)
        local tasks = {}
        for _i,t in ipairs(G_reader_settings:readSetting("kapptodo_items") or {}) do
            if not t.done or (t.list==3 and t.date~=date) then tasks[#tasks+1]=t.text end
        end
        local function list(title, entries, file)
            self:item{title=entries[1] or _("Nothing pending"),subtitle=title,icon=file,
                value=#entries>0 and tostring(#entries) or nil,
                on_tap=#entries>0 and function() self:view(title,table.concat(entries,"\n")) end or nil}
        end
        if not hidden.events then list(_("Upcoming events"),events,icon("kappcalendar","bookmark")) end
        if not hidden.tasks then list(_("Pending tasks"),tasks,icon("kapptodo","check")) end
    end
    local function tick()
        if p.closed then return end
        if UIManager:getTopmostVisibleWidget() == p then p:refresh() end
        UIManager:scheduleIn(60-tonumber(os.date("%S")),tick)
    end
    function p:cleanup() UIManager:unschedule(tick) end
    UIManager:scheduleIn(60-tonumber(os.date("%S")),tick)
    p:show()
    return true
end

return App
