local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappwrapped_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappwrapped", is_doc_only = false }

local months = {
    en={"January","February","March","April","May","June","July","August","September","October","November","December"},
    es={"enero","febrero","marzo","abril","mayo","junio","julio","agosto","septiembre","octubre","noviembre","diciembre"},
}
local function duration(s)
    s = tonumber(s)
    return string.format("%d h %02d min", math.floor(s/3600), math.floor(s/60)%60)
end

local function report(year)
    local file = require("datastorage"):getSettingsDir().."/statistics.sqlite3"
    if not require("libs/libkoreader-lfs").attributes(file) then return end
    local db
    local ok, result = pcall(function()
        db = require("lua-ljsqlite3/init").open(file)
        local function start(y) return os.time{year=y,month=1,day=1,hour=0} end
        local where = string.format(" WHERE start_time >= %d AND start_time < %d AND duration > 0",start(year),start(year+1))
        local days = db:exec([[SELECT strftime('%j',start_time,'unixepoch','localtime') AS ordinal,
            strftime('%d/%m',start_time,'unixepoch','localtime') AS day_label,
            SUM(duration) FROM page_stat_data]]..where.." GROUP BY ordinal ORDER BY ordinal")
        if not days or not days.ordinal or #days.ordinal == 0 then return end
        local r = {month={},peak=1,total=0,streak=0,best=0,days=#days.ordinal}
        local prev, run = -1, 0
        for i,v in ipairs(days.ordinal) do
            local day, label, seconds = tonumber(v), days.day_label[i], tonumber(days[3][i])
            run = day == prev+1 and run+1 or 1
            prev, r.streak = day, math.max(r.streak,run)
            if seconds > r.best then r.best, r.bestDay = seconds, label end
            local m = tonumber(label:sub(4))
            r.month[m] = (r.month[m] or 0)+seconds
            r.peak, r.total = math.max(r.peak,r.month[m]), r.total+seconds
        end
        r.books = tonumber(db:rowexec("SELECT COUNT(DISTINCT id_book) FROM page_stat_data"..where))
        r.hour = db:rowexec([[SELECT strftime('%H',start_time,'unixepoch','localtime')
            FROM page_stat_data]]..where.." GROUP BY 1 ORDER BY SUM(duration) DESC LIMIT 1")
        r.top = db:exec([[SELECT COALESCE(book.title,'—'),SUM(duration) FROM page_stat_data
            LEFT JOIN book ON book.id=id_book]]..where.." GROUP BY id_book ORDER BY 2 DESC LIMIT 3")
        return r
    end)
    if db then db:close() end
    if ok then return result end
    require("logger").warn("K-Wrapped query failed", result)
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Wrapped")
    local year = tonumber(os.date("%Y"))
    local function change(n)
        if year+n > tonumber(os.date("%Y")) or year+n < 1970 then return end
        year, p.page = year+n, 1
        p:refresh()
    end
    local function nav(w)
        local UI = Panel.ui
        local H = require("ui/widget/horizontalgroup")
        local arrow = UI.px(56)
        return H:new{ align="center",
            UI.iconButton("chevron.left",function() change(-1) end,arrow),
            UI.box(w-2*arrow,UI.px(52),UI.text(tostring(year),22,w-2*arrow,true)),
            year<tonumber(os.date("%Y")) and UI.iconButton("chevron.right",function() change(1) end,arrow) or UI.hspace(arrow),
        }
    end
    -- One line per month: name, bar and time.
    local function month(name, seconds, peak)
        return function(w)
            local UI = Panel.ui
            local H = require("ui/widget/horizontalgroup")
            local label, value = UI.px(100), UI.px(110)
            return H:new{ align="center",
                UI.box(label,UI.px(34),UI.text(name,15,label,false),"left"),
                UI.progress(w-label-value-UI.px(12),seconds/peak),
                UI.hspace(UI.px(12)),
                UI.box(value,UI.px(34),UI.text(duration(seconds),15,value,false,UI.muted()),"right"),
            }
        end
    end
    function p:render()
        self:widget(nav)
        local data = report(year)
        if not data then
            -- Shown under the year switcher, so another year stays reachable.
            local icon = self.icon
            self:widget(function(w) return Panel.ui.empty(w,Panel.ui.px(420),_("No reading statistics for this year"),icon) end)
            return
        end
        self:hero{label=_("Reading time"),value=duration(data.total)}
        self:stats({
            {value=tostring(data.books),label=_("Books opened")},
            {value=tostring(data.days),label=_("Days read")},
            {value=tostring(data.streak),label=_("Longest streak (days)")},
            {value=string.format("%02d:00",tonumber(data.hour)),label=_("Favorite hour")},
        })
        self:item{title=_("Best day"),subtitle=data.bestDay,value=duration(data.best),value_bold=true,chevron=false}
        self:section(_("Most read"))
        for i,title in ipairs(data.top[1]) do
            self:item{title=i..". "..title,value=duration(data.top[2][i]),on_tap=function() self:message(title) end,chevron=false}
        end
        self:section(_("Month by month"))
        local names = isSpanish() and months.es or months.en
        for i=1,12 do
            self:widget(month(names[i],data.month[i] or 0,data.peak))
        end
    end
    p.icon = self.path and self.path.."/icon.svg"
    p:show()
    return true
end

return App
