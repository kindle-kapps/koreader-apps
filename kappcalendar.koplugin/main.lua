local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappcalendar_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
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

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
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
        p:input(selected,item and item.text,_("Cancel"),_("Save"),function(s)
            if item then item.text=s else events[#events+1]={date=selected,text=s} end
            save()
        end)
    end
    function p:render()
        if selected then
            self:row({_("Month"),function() selected=nil; self.page=1; self:refresh() end},selected,
                {_("Add"),function() edit() end})
            for i,e in ipairs(events) do
                if e.date==selected then
                    if e.imported then
                        self:row({e.text,function() self:view(e.date,e.text) end,"ICS"})
                    else
                        self:row({e.text,function() edit(e) end,_("Edit")},{_("Delete"),function()
                            self:confirm(_("Delete this event?"),function() table.remove(events,i); save() end)
                        end})
                    end
                end
            end
            if #self.rows==1 then self:row(_("No events")) end
            return
        end
        local first = os.time{year=year,month=month,day=1}
        local offset = (os.date("*t",first).wday+5)%7
        local days = tonumber(os.date("%d",os.time{year=year,month=month+1,day=0}))
        local marked={}
        for _i,e in ipairs(events) do marked[e.date]=true end
        self:row({"‹",function() change(-1) end},os.date("%m / %Y",first),{"›",function() change(1) end})
        self:row(unpack(isSpanish() and {"L","M","X","J","V","S","D"} or {"M","T","W","T","F","S","S"}))
        for week=0,math.ceil((offset+days)/7)-1 do
            local row={}
            for col=1,7 do
                local day=week*7+col-offset
                local date=string.format("%04d-%02d-%02d",year,month,day)
                row[col]=" "
                if day>=1 and day<=days then
                    row[col]={day..(marked[date] and " •" or ""),function() selected=date; self:refresh() end,nil,date==os.date("%Y-%m-%d")}
                end
            end
            self:row(unpack(row))
        end
        self:row({_("Today"),function() selected=os.date("%Y-%m-%d"); year,month=tonumber(os.date("%Y")),tonumber(os.date("%m")); self:refresh() end},
            {_("Sync ICS"),sync})
    end
    p.row_height=56
    p:show()
    return true
end

return App
