local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappcalendar_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappcalendar", is_doc_only = false }

local function parse(path)
    local f = io.open(path,"rb")
    if not f then return {} end
    local data = f:read(2097153) or ""
    f:close()
    local items = {}
    if #data>2097152 then return items end
    data = data:gsub("\r\n","\n"):gsub("\n[ \t]","")
    for block in data:gmatch("BEGIN:VEVENT\n(.-)\nEND:VEVENT") do
        local raw = ("\n"..block):match("\nDTSTART[^:\n]*:([^\n]+)")
        local text = ("\n"..block):match("\nSUMMARY[^:\n]*:([^\n]+)")
        if raw and text then
            local y,m,d = raw:match("^(%d%d%d%d)(%d%d)(%d%d)")
            if y then
                local date = y.."-"..m.."-"..d
                local stamp = os.time{year=tonumber(y),month=tonumber(m),day=tonumber(d)}
                if stamp and os.date("%Y-%m-%d",stamp)==date then
                    local h,min = raw:match("T(%d%d)(%d%d)")
                    local time = h and (h..":"..min..(raw:match("Z$") and " UTC " or " ")) or ""
                    items[#items+1]={date=date,text=time..text:gsub("\\n"," "):gsub("\\([,;])","%1"),imported=true}
                end
            end
        end
    end
    return items
end

local MONTHS = {
    es = {"enero","febrero","marzo","abril","mayo","junio","julio","agosto","septiembre","octubre","noviembre","diciembre"},
    en = {"January","February","March","April","May","June","July","August","September","October","November","December"},
}
local DAYS = {
    es = {"domingo","lunes","martes","miércoles","jueves","viernes","sábado"},
    en = {"Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"},
}
local function lang() return isSpanish() and "es" or "en" end
local function stamp(date)
    local y,m,d = date:match("^(%d+)-(%d+)-(%d+)$")
    return os.time{year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=12}
end
-- "lunes, 14 de diciembre" / "Monday, 14 December"
local function dayTitle(date)
    local t = os.date("*t",stamp(date))
    local l = lang()
    if l=="es" then return string.format("%s, %d de %s",DAYS.es[t.wday],t.day,MONTHS.es[t.month]) end
    return string.format("%s, %d %s",DAYS.en[t.wday],t.day,MONTHS.en[t.month])
end

-- Month grid: ‹ month › on top, weekday initials, then the days. Today is a black
-- disc, days with events have a dot under the number.
local function monthView(UI, year, month, marked, on_day, on_move, w)
    local Geom = require("ui/geometry")
    local H = require("ui/widget/horizontalgroup")
    local V = require("ui/widget/verticalgroup")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local px = UI.px
    local first = os.time{year=year,month=month,day=1,hour=12}
    local offset = (os.date("*t",first).wday+5)%7
    local days = tonumber(os.date("%d",os.time{year=year,month=month+1,day=0,hour=12}))
    local today = os.date("%Y-%m-%d")
    local cw = math.floor(w/7)
    local ch = px(54)
    local title = string.format("%s %d",MONTHS[lang()][month],year)
    if lang()=="es" then title = title:sub(1,1):upper()..title:sub(2) end
    local arrow = px(56)
    local group = V:new{ align="left",
        H:new{ align="center",
            UI.iconButton("chevron.left",function() on_move(-1) end,arrow),
            UI.box(w-2*arrow,px(52),UI.text(title,20,w-2*arrow,true)),
            UI.iconButton("chevron.right",function() on_move(1) end,arrow),
        },
    }
    local names = H:new{}
    for i,n in ipairs(lang()=="es" and {"L","M","X","J","V","S","D"} or {"M","T","W","T","F","S","S"}) do
        names[i] = UI.box(cw,px(28),UI.text(n,13,cw,true,UI.muted()))
    end
    group[#group+1] = names
    for week=0,math.ceil((offset+days)/7)-1 do
        local line = H:new{}
        for col=1,7 do
            local day = week*7+col-offset
            local date = string.format("%04d-%02d-%02d",year,month,day)
            if day>=1 and day<=days then
                local is_today = date==today
                local d = px(40)
                local number = UI.text(tostring(day),18,cw,is_today,is_today and UI.PAPER or UI.INK)
                local face = is_today and OverlapGroup:new{ dimen=Geom:new{w=d,h=d}, UI.block(d,d,UI.INK), UI.box(d,d,number) }
                    or UI.box(d,d,number)
                local cell = V:new{ align="center", face, UI.vspace(px(3)),
                    marked[date] and UI.block(px(6),px(6),UI.INK) or UI.vspace(px(6)) }
                line[col] = UI.tap(UI.box(cw,ch,cell),function() on_day(date) end)
            else
                line[col] = UI.hspace(cw)
            end
        end
        group[#group+1] = line
    end
    group[#group+1] = UI.vspace(px(8))
    return group
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Calendar")
    local events = G_reader_settings:readSetting("kappcalendar_events") or {}
    local year,month = tonumber(os.date("%Y")),tonumber(os.date("%m"))
    local selected
    local function save()
        table.sort(events,function(a,b) return a.date..a.text < b.date..b.text end)
        G_reader_settings:saveSetting("kappcalendar_events",events)
        p:refresh()
    end
    local function change(n)
        local d = os.date("*t",os.time{year=year,month=month+n,day=1})
        year,month,p.page=d.year,d.month,1
        p:refresh()
    end
    local function sync()
        p:confirm(_("Replace imported events from documents/calendar.ics? Only start dates and titles are used. Times stay as written. Recurrences are not expanded."),function()
            local imported = parse(Panel.documents.."/calendar.ics")
            if #imported==0 then p:message(_("No valid events found")); return end
            for i=#events,1,-1 do if events[i].imported then table.remove(events,i) end end
            for _i,e in ipairs(imported) do events[#events+1]=e end
            save()
            p:message(string.format(_("Imported: %d"),#imported))
        end)
    end
    local function edit(item)
        p:input(dayTitle(selected),item and item.text,_("Cancel"),_("Save"),function(s)
            if item then item.text=s else events[#events+1]={date=selected,text=s} end
            save()
        end)
    end
    local function open(date) selected=date; p.page=1; p:refresh() end
    local icon = self.path and self.path.."/icon.svg"
    function p:render()
        if selected then
            self.title = dayTitle(selected)
            self:back(function() selected=nil; self.page=1; self:refresh() end)
            self:primary(_("Add event"),function() edit() end)
            local editable = false
            for i,e in ipairs(events) do
                if e.date==selected then
                    if e.imported then
                        self:item{title=e.text,subtitle=_("Imported from calendar.ics"),on_tap=function() self:view(e.date,e.text) end}
                    else
                        editable = true
                        self:item{title=e.text,on_tap=function() edit(e) end,on_hold=function()
                            self:confirm(_("Delete this event?"),function() table.remove(events,i); save() end)
                        end}
                    end
                end
            end
            if editable then self:note(_("Tap an event to edit it. Long-press to delete it.")) end
            self:empty(_("No events"),icon)
            return
        end
        self.title = "K-Calendar"
        self:menu({
            {text=_("Today"),callback=function() year,month=tonumber(os.date("%Y")),tonumber(os.date("%m")); open(os.date("%Y-%m-%d")) end},
            {text=_("Sync ICS"),callback=sync},
        })
        local marked = {}
        for _i,e in ipairs(events) do marked[e.date]=true end
        self:widget(function(w) return Panel.ui and monthView(Panel.ui,year,month,marked,open,change,w) end)
        local today, shown = os.date("%Y-%m-%d"), 0
        for _i,e in ipairs(events) do
            if e.date>=today and shown<3 then
                if shown==0 then self:section(_("Upcoming")) end
                shown = shown+1
                local date = e.date
                self:item{title=e.text,subtitle=dayTitle(date),on_tap=function() open(date) end}
            end
        end
    end
    p:show()
    return true
end

return App
