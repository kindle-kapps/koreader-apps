-- Run from the repository root with LuaJIT. No device, network or real settings.
local settings = {}
G_reader_settings = {
    readSetting=function(self,k) return settings[k] end,
    saveSetting=function(self,k,v) settings[k]=v end,
}
local Widget = {}
function Widget:extend(o) return setmetatable(o,{__index=self}) end
package.loaded["ui/widget/container/widgetcontainer"]=Widget
package.loaded["ui/uimanager"]={scheduleIn=function() end}
local panel
local Panel={documents="fixtures"}
-- Pop-up menus (long-press) are recorded; choose() taps one of their items.
-- Widgets built by panel:widget() are recorded as { fn = name, args = {...} }.
Panel.ui=setmetatable({menu=function(title,items) panel.popup=items end,px=function(n) return n end,
    upper=string.upper,empty=function(w,h,text) return {empty=text} end},
    {__index=function(_t,k) return function(...) return {fn=k,args={...}} end end})
local group={new=function(_self,o) return o end}
package.loaded["ui/widget/horizontalgroup"]=group
package.loaded["ui/widget/verticalgroup"]=group
-- Texts of a recorded widget tree, in order.
local function texts(w,out)
    out=out or {}
    if type(w)~="table" then return out end
    if w.fn=="text" or w.fn=="paragraph" then out[#out+1]=w.args[1] end
    for _i,c in ipairs(w.args or w) do texts(c,out) end
    return out
end
Panel.version=2.0
function Panel.open(app,title)
    panel={page=1,title=title}
    function panel:row(...) self.rows[#self.rows+1]={...} end
    -- Panel 2.0 content API: everything is recorded so tests can find it by label.
    function panel:item(spec) spec.kind="item"; self.rows[#self.rows+1]=spec end
    function panel:section(text) self.rows[#self.rows+1]={kind="section",title=text} end
    function panel:hero(spec) spec.kind="hero"; self.rows[#self.rows+1]=spec end
    function panel:stats(list) for _i,s in ipairs(list) do s.kind="stat"; self.rows[#self.rows+1]=s end end
    function panel:note(text) self.rows[#self.rows+1]={kind="note",title=text} end
    function panel:button(text,cb) self.rows[#self.rows+1]={kind="button",title=text,on_tap=cb} end
    function panel:widget(build) self.rows[#self.rows+1]={kind="widget",build=build} end
    function panel:empty(text,icon,button) self.empty_state={title=text,button=button} end
    function panel:tabs(labels,selected,fn) self.top={labels=labels,selected=selected,on_select=fn} end
    function panel:primary(text,cb) self.bottom={title=text,on_tap=cb} end
    function panel:action(icon,cb) self.head_action={on_tap=cb} end
    function panel:menu(items) self.menu_items=items end
    function panel:back(fn) self.on_back=fn end
    function panel:refresh()
        self.rows,self.top,self.bottom,self.empty_state={},nil,nil,nil
        self.head_action,self.menu_items,self.on_back=nil,nil,nil
        self:render()
    end
    panel.show=panel.refresh
    function panel:input(title,value,cancel,save,ok) ok("Test") end
    function panel:confirm(text,ok) ok() end
    function panel:busy(text,fn) fn(); return true end
    function panel:message(text) self.notice=text end
    function panel:view(title,text) self.content=text end
    return panel
end
package.loaded.kapps_panel=Panel
local function launch(id)
    local folder="kapp"..id..".koplugin/"
    package.path=folder.."?.lua;"..package.path
    local app=dofile(folder.."main.lua")
    assert(app:onKAppLaunch())
end
local function tap(row,col) panel.rows[row][col][2]() end
-- Every tappable thing on screen with its label: rows, tabs, primary, menu, header action.
local function targets()
    local out={}
    for _i,r in ipairs(panel.rows) do
        for _j,label in ipairs({r.title or false,r.label or false,r.value or false,r.subtitle or false}) do
            if label then out[#out+1]={label=label,tap=r.on_tap,hold=r.on_hold,row=r} end
        end
    end
    if panel.top then
        for i,l in ipairs(panel.top.labels) do out[#out+1]={label=l,tap=function() panel.top.on_select(i) end} end
    end
    if panel.bottom then out[#out+1]={label=panel.bottom.title,tap=panel.bottom.on_tap} end
    if #panel.rows==0 and panel.empty_state and panel.empty_state.button then
        out[#out+1]={label=panel.empty_state.button.text,tap=panel.empty_state.button.callback}
    end
    local menu=panel.menu_items
    if type(menu)=="function" then menu=menu() end
    for _i,m in ipairs(menu or {}) do out[#out+1]={label=m.text,tap=m.callback} end
    return out
end
local function find(label,need)
    for _i,t in ipairs(targets()) do if t.label==label and (not need or t[need]) then return t end end
    local all={}
    for _i,t in ipairs(targets()) do all[#all+1]=tostring(t.label) end
    error("no '"..tostring(label).."' on screen: "..table.concat(all," | "),2)
end
local function choose(label)
    for _i,m in ipairs(panel.popup or {}) do if m.text==label then panel.popup=nil; return m.callback() end end
    error("no '"..label.."' in the menu",2)
end
local function press(label) find(label,"tap").tap() end
local function hold(label) find(label,"hold").hold() end
-- The real panel draws its empty state only when there are no rows.
local function empty(label) return #panel.rows==0 and panel.empty_state and panel.empty_state.title==label end
local function shows(label) for _i,t in ipairs(targets()) do if t.label==label then return true end end
    return empty(label) end
local power={level=78,getCapacity=function(self) return self.level end,isCharging=function() return false end}
package.loaded.device={getPowerDevice=function() return power end}
settings.kappbattery_history={{level=80,charging=false,time=os.time()-3600}}
launch("battery")
assert(panel.rows[3][1][1]:find("39.0",1,true))
power.level=90
tap(1,1)
assert(panel.rows[3][1][1]=="Learning your usage")

launch("todo")
assert(empty("Nothing here yet"))
press("Add task")
press("Test")
assert(settings.kapptodo_items[1].done and panel.subtitle=="1 of 1 done")
hold("Test")
choose("Delete")
assert(#settings.kapptodo_items==0)
press("Habits")
press("Add habit")
press("Test")
assert(find("Test").row.check==true)
settings.kapptodo_items[1].date="2000-01-01"
panel:refresh()
-- Habits start unchecked again the next day.
assert(find("Test").row.check==false)

local open=io.open
io.open=function(path)
    assert(path=="fixtures/calendar.ics")
    return {read=function() return "BEGIN:VEVENT\r\nDTSTART:20000229T140000\r\nSUMMARY:Tes\r\n t\r\nEND:VEVENT\r\n" end,
        close=function() end}
end
launch("calendar")
press("Sync ICS")
press("Sync ICS")
local events=settings.kappcalendar_events
assert(#events==1 and events[1].date=="2000-02-29" and events[1].text=="14:00 Test")
press("Today")
assert(empty("No events"))
press("Add event")
assert(#events==2 and shows("Test"))
panel.on_back()
assert(panel.title=="K-Calendar" and shows("Today"))
io.open=open

function Panel.books(fn)
    fn("sample.epub","Example",{doc_pages=20,percent_finished=0.5,
        annotations={{drawer="lighten",text="Quote"},{text="Bookmark"}}},{})
end
launch("quotes")
assert(panel.subtitle=="1 highlight")
-- The daily card keeps whole UTF-8 characters.
local function card() return texts(panel.rows[1].build(400))[2] end
local function daily(text)
    function Panel.books(fn) fn("sample.epub","Example",{annotations={{drawer="lighten",text=text}}},{}) end
    launch("quotes")
    return card()
end
assert(daily("Café")=="“Café”" and daily("Cafe")=="“Cafe”")
assert(daily(("a"):rep(319).."é")=="“"..("a"):rep(319).."”")
assert(daily(("a"):rep(318).."éb")=="“"..("a"):rep(318).."é”")
function Panel.books(fn)
    fn("sample.epub","Example",{doc_pages=20,percent_finished=0.5,
        annotations={{drawer="lighten",text="Quote"},{text="Bookmark"}}},{})
end
launch("quotes")
press("Quote")
assert(panel.content:find("Quote"))
panel.head_action.on_tap()
assert(shows("No matches") and shows("Clear search"))
press("Clear search")
assert(shows("Quote"))
launch("random")
assert(shows("Example") and shows("Pages left: 10") and panel.bottom.title=="Read")
press("Reading status")
assert(shows("No match. Try a broader filter.") and not panel.bottom)
press("Reading status")
press("Length")
assert(shows("Pages left: 10"))
-- A link is only useful while its receiver is active. The receipt must
-- also be visible without having to dismiss a QR overlay manually.
local ui = package.loaded["ui/uimanager"]
local visible, running, received
function ui:show(w) visible=w end
function ui:isWidgetShown(w) return visible==w end
function ui:close(w) assert(visible==w); visible=nil end
function ui:unschedule() end
package.loaded.device.screen={scaleBySize=function(self,n) return n end}
local dialog={new=function(self,o) return o end}
package.loaded["ui/widget/qrmessage"]=dialog
package.loaded["ui/widget/textviewer"]=dialog
local server={url="test"}
function server:poll() return running,received end
function server:close() running=false end
package.loaded.kapptransfer_server={start=function() running=true; return server end}
launch("transfer")
tap(2,1)
tap(2,1)
assert(visible.text=="test")
panel:onSuspend()
assert(not visible and not running)
tap(2,1)
tap(2,2)
assert(visible.text=="test")
running=false
panel.poll()
assert(not visible)
tap(2,1)
tap(2,1)
received="sample.epub"
panel.poll()
assert(not visible and panel.rows[#panel.rows][1][1]==received)
panel:cleanup()
assert(not running)
-- Store identifiers must survive the rename to keep installed data and pins.
for id, title in pairs({battery="K-System", storage="K-Explorer", hoy="K-Dashboard",
        calc="K-Calculator", doom="K-DOOM", mines="K-Minesweeper", prensa="K-Newsstand", reposo="K-Sleep"}) do
    local meta=dofile("kapp"..id..".koplugin/_meta.lua")
    assert(meta.fullname==title and meta.kapp_name_en==title)
end
launch("studio")
press("Compact")
assert(settings.kapps_prefs.columns==4 and not settings.kapps_prefs.show_version)
press("Columns")
assert(settings.kapps_prefs.columns==3)
press("Book")
assert(settings.kapps_hidden_widgets.book and find("Book").row.check==false)
press("Restore defaults")
assert(settings.kapps_prefs.columns==4 and not settings.kapps_hidden_widgets.book)

-- K-Magic migrates old totals without touching the card library.
local match=dofile("kappmagic.koplugin/kappmagic_match.lua")
local d={players=2,life={12,23,20,20},damage={["2-1"]=7},favorites={demo=true}}
match.prepare(d)
assert(d.life[1]==12 and match.highest(d,1)==7)
for players=2,6 do
    match.reset(d,players,40)
    assert(d.favorites.demo and #d.history==0 and match.highest(d,1)==0)
    for _i,size in ipairs({{600,800},{800,600},{1073,1449}}) do
        local w,h=unpack(size)
        local tiles,mid=match.layout(d,w,h,64)
        assert(not match.hit(tiles,20,mid+16))
        local area=0
        for i,t in ipairs(tiles) do
            local seat,x,y=match.hit(tiles,t.x+5,t.y+5)
            assert(seat==i and (x>0.5)==t.flipped and (y>0.5)==t.flipped)
            area=area+t.w*t.h
        end
        assert(area==w*(h-64))
    end
    match.change(d,1,"life",-5)
    match.change(d,1,"poison",1)
    match.change(d,1,2,3)
    assert(d.life[1]==32 and d.poison[1]==1 and match.highest(d,1)==3)
    match.change(d,1,2,-5)
    assert(d.life[1]==35 and match.highest(d,1)==0)
    for i=1,4 do assert(match.undo(d)==1) end
    assert(d.life[1]==40 and d.poison[1]==0 and not match.undo(d))
end
for n=1,110 do match.change(d,1,"life",-1) end
assert(#d.history==100 and d.life[1]==-70)
local last,delta=match.recent(d,1)
assert(last.value==-70 and delta==-100)
match.change(d,2,"life",5)
match.change(d,1,"life",1)
last,delta=match.recent(d,1)
assert(delta==1 and last.value==-69)

local clip="Sample"
package.loaded.device.input={getClipboardText=function() return clip end,setClipboardText=function(v) clip=v end}
package.loaded.datastorage={getSettingsDir=function() return "fixtures" end}
launch("clipboard")
press("Pin")
press("Pin")
assert(#settings.kappclipboard_saved==1)
press("Clear")
assert(clip=="" and not panel.bottom)
press("Sample")
assert(clip=="Sample")
hold("Sample")
choose("Unpin")
assert(#settings.kappclipboard_saved==0)

-- K-Desk: today's reading against the goal, capped at 100 %.
local seconds=1200
package.loaded["libs/libkoreader-lfs"]={attributes=function() return "file" end}
package.loaded.docsettings={open=function() return {readSetting=function() end} end}
package.loaded.readhistory={hist={}}
package.loaded["lua-ljsqlite3/init"]={open=function() return {close=function() end,
    rowexec=function(self,sql) return seconds,4 end} end}
power.level=64
launch("desk")
assert(find("66 %").row.title=="20 of 30 min · 4 pages")
press("66 %")
assert(settings.kappdesk_goal==45 and find("44 %"))
seconds=7200
panel:refresh()
assert(find("100 %"))

-- K-Fonts: detail view, favorites filter and the panel font.
package.loaded.fontlist={getFontList=function() return {"fonts/A.ttf","fonts/B.otf","fonts/readme.txt"} end}
launch("fonts")
assert(#panel.rows==2)
press("B.otf")
assert(panel.title=="B" and panel.on_back)
press("Favorite")
assert(settings.kappfonts_favorites["fonts/B.otf"]==true)
press("Use in K-Apps panels")
assert(settings.kapps_style.font=="fonts/B.otf" and not panel.bottom)
panel.on_back()
assert(panel.title=="K-Fonts" and find("★"))
press("Favorites only")
assert(#panel.rows==1 and find("B.otf"))
press("Use the default font in K-Apps panels")
assert(settings.kapps_style.font==nil)

-- K-Wrapped: a year with reading and an empty one.
local year=tonumber(os.date("%Y"))
local function day(n) return os.date("%d/%m",os.time{year=year,month=1,day=n,hour=12}) end
local stats={ordinal={"001","002","004"},day_label={day(1),day(2),day(4)},[3]={3600,1800,600}}
package.loaded.logger={warn=function() end}
package.loaded["lua-ljsqlite3/init"]={open=function() return {close=function() end,
    rowexec=function(self,sql) if sql:find("DISTINCT") then return 2 end return "21" end,
    exec=function(self,sql)
        if sql:find("ordinal") then return stats end
        return {{"Book A","Book B"},{4000,1400}}
    end} end}
launch("wrapped")
assert(find("Reading time").row.value=="1 h 40 min")
assert(find("Days read").row.value=="3" and find("Longest streak (days)").row.value=="2")
assert(find("Best day").row.subtitle==day(1) and find("Best day").row.value=="1 h 00 min")
assert(find("1. Book A").row.value=="1 h 06 min")
-- Year switcher: back one year, then forward again (no arrow past this year).
local function nav() return panel.rows[1].build(400) end
assert(texts(nav())[1]==tostring(year) and nav()[3].fn=="hspace")
nav()[1].args[2]()
assert(texts(nav())[1]==tostring(year-1) and nav()[3].fn=="iconButton")
nav()[3].args[2]()
assert(texts(nav())[1]==tostring(year))
-- One bar per month, with its time.
local months={}
for _i,r in ipairs(panel.rows) do
    if r.kind=="widget" and r~=panel.rows[1] then months[#months+1]=texts(r.build(400)) end
end
assert(#months==12 and months[1][1]=="January" and months[1][2]=="1 h 40 min" and months[2][2]=="0 h 00 min")
stats={}
panel:refresh()
-- The year switcher stays, with the message under it.
assert(#panel.rows==2 and panel.rows[2].build(400).empty=="No reading statistics for this year")
print("Panel tests passed")
