local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappdesk_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappdesk", is_doc_only = false }

local function reading()
    local db
    local ok, minutes = pcall(function()
        local file = require("datastorage"):getSettingsDir().."/statistics.sqlite3"
        if not require("libs/libkoreader-lfs").attributes(file) then return end
        db = require("lua-ljsqlite3/init").open(file)
        local seconds = db:rowexec([[SELECT COALESCE(SUM(duration),0) FROM page_stat_data
            WHERE start_time >= strftime('%s','now','localtime','start of day','utc')]])
        return math.floor(tonumber(seconds)/60)
    end)
    if db then db:close() end
    if ok then return minutes end
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Desk")
    local goal = G_reader_settings:readSetting("kappdesk_goal") or 30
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
    function p:render()
        local power = require("device"):getPowerDevice()
        local level = power and power:getCapacity()
        local date = os.date("%Y-%m-%d")
        self:row({os.date("%H:%M"), nil, date.."   ·   "..(level or "—").." %", false, 38})
        self:row({G_reader_settings:readSetting("kappdesk_forecast") or _("Get weather"), weather, "wttr.in"})
        local min = reading()
        self:row({string.format(_("%s / %d min"), min or "—", goal), function()
            goal = ({[15]=30,[30]=45,[45]=60,[60]=90})[goal] or 15
            G_reader_settings:saveSetting("kappdesk_goal",goal)
            self:refresh()
        end, _("Reading today · tap to change goal"),false,19,math.min(1,(min or 0)/goal)})
        local events = {}
        for _i,e in ipairs(G_reader_settings:readSetting("kappcalendar_events") or {}) do
            if e.date >= date then events[#events+1] = e.date.."   "..e.text end
        end
        table.sort(events)
        local tasks = {}
        for _i,t in ipairs(G_reader_settings:readSetting("kapptodo_items") or {}) do
            if not t.done or (t.list==3 and t.date~=date) then tasks[#tasks+1]=t.text end
        end
        local function list(title, entries)
            self:row({entries[1] or "—", function() self:view(title,table.concat(entries,"\n")) end, title})
        end
        list(_("Upcoming events"),events)
        list(_("Pending tasks"),tasks)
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
