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
local Panel={version=1.4,documents="fixtures"}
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

local ui=package.loaded["ui/uimanager"]
local board
function ui:show(widget)
    board=widget
    if widget.init then widget:init() end
end
function ui:setDirty() end
local function construct(class,o)
    return setmetatable(o,{__index=class})
end
local Input={}
function Input:extend(o)
    function o:new(values)
        values.ges_events={}
        return construct(self,values)
    end
    return o
end
package.loaded["ui/widget/container/inputcontainer"]=Input
package.loaded["ui/geometry"]={new=construct}
package.loaded["ui/gesturerange"]={new=construct}
package.loaded["ffi/blitbuffer"]={Color8=function(n) return n end}
package.loaded["ui/widget/textwidget"]={}
package.loaded["ui/font"]={}
package.loaded.device={
    screen={getWidth=function() return 600 end,getHeight=function() return 800 end},
    hasKeys=function() return false end,
}
package.loaded.datastorage={getSettingsDir=function() return "mock" end}
package.loaded["libs/libkoreader-lfs"]={attributes=function() return os.time() end}
package.loaded["socket.url"]={escape=function(s) return s end}
package.loaded.socketutil={set_timeout=function() end,reset_timeout=function() end}
local responses={
    ["openlibrary.org/search"]={docs={{key="/works/OL1W",title="Test",author_name={"Writer"}}}},
    ["openlibrary.org/works"]={description={value="Summary"}},
    ["list=search"]={query={search={{title="Test",pageid=4,wordcount=5}}}},
    ["prop=extracts"]={query={pages={{extract="Full text"}}}},
    ["api.riftcodex.com/cards/name"]={items={{id="1",name="Sample",set={label="Set"},
        classification={type="Unit"},riftbound_id="abc",attributes={energy=2},text={plain="Card text"}}}},
}
local requests=0
package.loaded["socket.http"]={request=function(req)
    requests=requests+1
    for part in pairs(responses) do
        if req.url:find(part,1,true) then req.sink(part);return 1,200 end
    end
    error(req.url)
end}
package.loaded.json={decode=function(k) return responses[k] end}

-- Simulate only the files owned by these apps.
local token=string.rep("a",32)
local files={["mock/kapps-remote.session"]=token}
local open,rename,remove=io.open,os.rename,os.remove
function io.open(path,mode)
    assert(path:match("^mock/"))
    if mode=="rb" and not files[path] then return nil end
    return {
        read=function() return files[path] end,
        write=function(self,...) files[path]=table.concat({...});return self end,
        close=function() return true end,
    }
end
function os.remove(path) files[path]=nil;return true end
function os.rename(from,to) files[to],files[from]=files[from],nil;return true end

launch("discover")
tap(2,1);tap(4,1);tap(3,1);tap(4,1)
assert(panel.content:find("Summary"))
launch("discover")
tap(1,2);tap(2,1);tap(3,1)
assert(requests==2 and panel.content:find("Summary"))

launch("wiki")
tap(2,1);tap(4,1);tap(4,1)
launch("wiki")
tap(1,2);tap(2,1)
assert(requests==4 and panel.content:find("Full text"))
tap(4,1)
assert(not next(settings.kappwiki_articles))

launch("remote")
tap(6,1);tap(1,2);tap(3,1);tap(3,2)
assert(settings.kappremote_pad[1]=="next")
tap(1,2);tap(2,1)
local sent=false
for name,payload in pairs(files) do
    if name:find(token,1,true) then assert(payload=="next\n");sent=true end
end
assert(sent)
io.open,os.rename,os.remove=open,rename,remove

launch("riftbound")
tap(3,1)
board.height=368
local function press(x,y) board:onDuel(nil,{pos={x=x,y=y}}) end
press(80,190);press(500,600);press(200,750)
assert(board.game.points[1]==1 and board.game.points[2]==1 and board.game.fields[1]==2)
press(400,50)
assert(board.game.fields[1]==1)
press(300,400)
assert(board.game.fields[1]==2)
for i=1,10 do press(500,610) end
assert(board.game.points[2]==8)
press(500,400)
assert(board.game.points[2]==0 and #board.game.history==0)
tap(1,2);tap(2,1);tap(4,1);tap(4,1)
assert(panel.content:find("Card text"))
tap(5,3);tap(6,1)
local data=settings.kappriftbound_data
assert(data.saved["1"] and data.decks[1].cards["1"].n==1)
tap(5,1)
assert(not next(data.decks[1].cards))
settings.kapps_language="es"
launch("riftbound")
assert(panel.rows[1][1][1]=="Duelo")
print("Discover, Wiki, Remote and Riftbound tests passed")
