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
function Panel.open(app,title)
    panel={page=1}
    function panel:row(...) self.rows[#self.rows+1]={...} end
    function panel:refresh() self.rows={}; self:render() end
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
local power={level=78,getCapacity=function(self) return self.level end,isCharging=function() return false end}
package.loaded.device={getPowerDevice=function() return power end}
settings.kappbattery_history={{level=80,charging=false,time=os.time()-3600}}
launch("battery")
assert(panel.rows[3][1][1]:find("39.0",1,true))
power.level=90
tap(1,1)
assert(panel.rows[3][1][1]=="Learning your usage")

launch("todo")
tap(2,1)
tap(3,2)
assert(settings.kapptodo_items[1].done)
tap(3,3)
assert(#settings.kapptodo_items==0)
tap(1,3)
tap(2,1)
tap(3,2)
settings.kapptodo_items[1].date="2000-01-01"
panel:refresh()
assert(panel.rows[3][2][1]=="Complete")

local open=io.open
io.open=function(path)
    assert(path=="fixtures/calendar.ics")
    return {read=function() return "BEGIN:VEVENT\r\nDTSTART:20280229T140000\r\nSUMMARY:Tes\r\n t\r\nEND:VEVENT\r\n" end,
        close=function() end}
end
launch("calendar")
tap(#panel.rows,2)
tap(#panel.rows,2)
local events=settings.kappcalendar_events
assert(#events==1 and events[1].date=="2028-02-29" and events[1].text=="14:00 Test")
tap(#panel.rows,1)
tap(1,3)
assert(#events==2)
io.open=open

function Panel.books(fn)
    fn("sample.epub","Example",{doc_pages=20,percent_finished=0.5,
        annotations={{drawer="lighten",text="Quote"},{text="Bookmark"}}},{})
end
launch("quotes")
assert(#panel.rows==2)
tap(1,1)
assert(panel.content:find("Quote"))
launch("random")
assert(panel.rows[4][1]=="Pages left: 10")
tap(1,1)
assert(panel.rows[3][1]=="No match. Try a broader filter.")
tap(1,1)
tap(1,2)
assert(panel.rows[4][1]=="Pages left: 10")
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
Panel.version=1.4
for id, title in pairs({battery="K-System", storage="K-Explorer", hoy="K-Dashboard",
        calc="K-Calculator", doom="K-DOOM", mines="K-Minesweeper", prensa="K-Newsstand", reposo="K-Sleep"}) do
    local meta=dofile("kapp"..id..".koplugin/_meta.lua")
    assert(meta.fullname==title and meta.kapp_name_en==title)
end
launch("studio")
tap(1,2)
assert(settings.kapps_prefs.columns==4 and not settings.kapps_prefs.show_version)
tap(7,2)
assert(settings.kapps_hidden_widgets.book)
tap(8,1)
assert(settings.kapps_prefs.columns==3 and not settings.kapps_hidden_widgets.book)

launch("magic")
tap(1,3)
tap(3,3)
assert(settings.kappmagic_data.life[1]==21)
tap(7,3)
assert(settings.kappmagic_data.life[1]==20 and settings.kappmagic_data.damage["2-1"]==1)
tap(7,1)
assert(settings.kappmagic_data.life[1]==21)
tap(2,1)
tap(2,2)
assert(settings.kappmagic_data.players==3 and settings.kappmagic_data.life[1]==40)

local clip="Sample"
package.loaded.device.input={getClipboardText=function() return clip end,setClipboardText=function(v) clip=v end}
package.loaded.datastorage={getSettingsDir=function() return "fixtures" end}
launch("clipboard")
tap(2,2)
tap(2,2)
assert(#settings.kappclipboard_saved==1)
tap(2,3)
assert(clip=="")
tap(5,1)
assert(clip=="Sample")
tap(5,2)
assert(#settings.kappclipboard_saved==0)
print("Panel tests passed")
