-- A full-screen table, independent of the launcher bars. Each seat owns
-- one grayscale buffer, so tapping a life total only repaints that seat.
local Device = require("device")
local Screen = Device.screen
local UI = require("ui/uimanager")
local Input = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local Range = require("ui/gesturerange")
local BB = require("ffi/blitbuffer")
local Text = require("ui/widget/textwidget")
local Font = require("ui/font")
local Match = require("kappmagic_match")
local Board = Input:extend{ name="kappmagic_table", covers_fullscreen=true, disable_double_tap=true }
local black,white,gray = BB.COLOR_BLACK,BB.COLOR_WHITE,BB.Color8(105)
local function px(n) return Screen:scaleBySize(n) end
local function int(n) return math.floor(n+0.5) end

local function label(bb,s,x,y,size,width,color,bold)
    local text=Text:new{text=tostring(s),face=Font:getFace("cfont",size),padding=0,
        fgcolor=color or black,bold=bold~=false,max_width=int(width)}
    local dim=text:getSize()
    text:paintTo(bb,int(x-dim.w/2),int(y-dim.h/2))
    text:free()
end

function Board:init()
    Match.prepare(self.data)
    self.modes={}
    self:layout()
    local function range() return self.dimen end
    self.ges_events.TableTap={Range:new{ges="tap",range=range}}
    self.ges_events.TableHold={Range:new{ges="hold",range=range}}
    if Device:hasKeys() then self.key_events.Close={{Device.input.group.Back}} end
end

function Board:layout()
    self:release()
    local w,h=Screen:getWidth(),Screen:getHeight()
    self.dimen=Geom:new{x=0,y=0,w=w,h=h}
    self.bar=px(64)
    self.tiles,self.mid=Match.layout(self.data,w,h,self.bar)
end

function Board:release()
    for _i,t in ipairs(self.tiles or {}) do
        if t.image then t.image:free(); t.image=nil end
    end
end

function Board:seat(i)
    return self.data.names[i] or string.format(self.tr("Player %d"),i)
end

function Board:kindName(k)
    if k=="life" then return self.tr("Life") end
    if k=="poison" then return self.tr("Poison") end
    return string.format(self.tr("From %s"),self:seat(k))
end

function Board:drawSeat(i,t)
    local d,w,h=self.data,t.w,t.h
    local bb=BB.new(w,h,BB.TYPE_BB8)
    if t.flipped then bb:rotate(180) end
    bb:fill(black)
    local inset=px(3)
    local compact=w<=px(215)
    local mode=self.modes[i] or "life"
    local editing=mode~="life"
    local bg,ink=white,black
    if editing then bg,ink=BB.Color8(48),white end
    bb:paintRoundedRect(inset,inset,w-2*inset,h-2*inset,bg,px(16))
    local cx=math.floor(w/2)
    local titleY=int(h*0.105)
    local tag=math.min(w-px(42),px(218))
    local th=math.min(px(40),int(h*0.15))
    local text=editing and self:kindName(mode) or self:seat(i)
    local line=math.floor((w-tag)/2)
    bb:paintRect(px(12),titleY,line-px(12),px(1),ink)
    bb:paintRect(w-line,titleY,line-px(12),px(1),ink)
    bb:paintRoundedRect(line,titleY-math.floor(th/2),tag,th,ink,math.floor(th/2))
    label(bb,text,cx,titleY,compact and 16 or 19,tag-px(16),bg)

    local value=Match.value(d,i,mode)
    local digits=math.max(2,#tostring(value))
    local size=math.floor(math.min(164,h*0.47/px(100)*100,w*0.94/digits/px(100)*100))
    local cy=int(h*0.463)
    label(bb,value,cx,cy,math.max(12,size),w*0.70,ink)
    local arm=int(math.min(w*0.053,px(20)))
    local stroke=math.max(2,int(arm*0.24))
    for _k,side in ipairs({-1,1}) do
        local x=int(cx+side*w*0.392)
        bb:paintRect(x-arm,cy-math.floor(stroke/2),2*arm,stroke,ink)
        if side==1 then bb:paintRect(x-math.floor(stroke/2),cy-arm,stroke,2*arm,ink) end
    end
    local last,delta=Match.recent(d,i)
    local detail
    if editing then detail=string.format(self.tr("Life %d"),d.life[i])
    elseif last then
        detail=string.format("%s   %+d",self:kindName(last.kind),delta)
    else detail=self.tr("Hold for ±5") end
    label(bb,detail,cx,h*0.738,compact and 14 or 17,w-px(20),editing and white or gray,false)
    local foot=int(h*0.825)
    bb:paintRect(px(14),foot,w-px(28),px(1),editing and white or BB.Color8(180))
    if editing then
        label(bb,self.tr("Back to life"),cx,(foot+h)/2,17,w-px(18),ink)
    else
        local poison=d.poison[i]
        local cmd=Match.highest(d,i)
        bb:paintRect(cx,foot+px(8),px(1),h-foot-px(18),BB.Color8(180))
        for j,item in ipairs({{self.tr("Poison"),poison,10},{self.tr("Commander"),cmd,21}}) do
            local x=w*(j==1 and 0.25 or 0.75)
            local high=item[2]>=item[3]
            if high then
                bb:paintRoundedRect(int(x-w*0.22),foot+px(4),int(w*0.44),h-foot-px(11),black,px(8))
            end
            local color=high and white or black
            if compact then
                label(bb,item[1],x,foot+(h-foot)*0.30,12,w*0.46,color,false)
                label(bb,item[2],x,foot+(h-foot)*0.64,17,w*0.43,color)
            else
                label(bb,item[1].."  "..item[2],x,(foot+h)/2,w<px(330) and 15 or 18,w*0.46,color)
            end
        end
    end
    if t.flipped then bb:rotate(180) end
    t.image=bb
end

function Board:paintTo(bb,x,y)
    if self.dimen.w~=Screen:getWidth() or self.dimen.h~=Screen:getHeight() then self:layout() end
    self.dimen.x,self.dimen.y=x,y
    local w=self.dimen.w
    for i,t in ipairs(self.tiles) do
        if not t.image then self:drawSeat(i,t) end
        bb:blitFrom(t.image,x+t.x,y+t.y,0,0,t.w,t.h)
    end
    local top=y+self.mid
    bb:paintRect(x,top,w,self.bar,black)
    for n,key in ipairs({"Exit","Undo","Game","Dice","History"}) do
        local cx=x+(n-0.5)*w/5
        if n==3 then
            bb:paintRoundedRect(int(cx-w*0.096),top+px(7),int(w*0.192),self.bar-px(14),white,px(12))
        end
        label(bb,self.tr(key),cx,top+self.bar/2,18,w*0.19,n==3 and black or white)
    end
end

function Board:changed(i)
    G_reader_settings:saveSetting("kappmagic_data",self.data)
    if not i then self:layout(); UI:setDirty(self,"ui"); return end
    local t=self.tiles[i]
    if t.image then t.image:free();t.image=nil end
    local region=Geom:new{x=t.x+self.dimen.x,y=t.y+self.dimen.y,w=t.w,h=t.h}
    UI:setDirty(self,function() return "ui",region end)
end

function Board:menu(title,rows)
    local dialog
    local buttons={}
    for i,row in ipairs(rows) do
        buttons[i]={}
        for j,spec in ipairs(row) do
            buttons[i][j]={text=spec[1],callback=function()
                UI:close(dialog)
                if spec[2] then spec[2]() end
            end}
        end
    end
    dialog=require("ui/widget/buttondialog"):new{title=title,buttons=buttons,width_factor=0.93}
    UI:show(dialog)
end

function Board:setup(count,start)
    local tr=self.tr
    local seats,life={},{}
    local function mark(n,current)
        return (n==current and "✓ " or "")..n
    end
    for i=2,6 do
        seats[#seats+1]={mark(i,count),function()
            self:setup(i,i>2 and 40 or 20)
        end}
    end
    for _k,n in ipairs({20,25,30,40,60}) do
        life[#life+1]={mark(n,start),function() self:setup(count,n) end}
    end
    self:menu(tr("Players / Starting life"),{seats,life,{
        {tr("Cancel")},{tr("Start game"),function()
            self.panel:confirm(string.format(tr("Start over with %d players at %d life?"),count,start),function()
                Match.reset(self.data,count,start)
                self.modes={}
                self:changed()
            end)
        end},
    }})
end

function Board:gameMenu()
    local d,tr=self.data,self.tr
    self:menu(string.format(tr("%d players · %d starting life"),d.players,d.start),{
        {{tr("New game"),function() self:setup(d.players,d.start) end}},
        {{tr("Choose first player"),function() self.panel:message(self:seat(math.random(d.players))) end}},
        {{tr("How to play"),function()
            self.panel:view("K-Magic",tr("Tap left to subtract or right to add. Hold for five. Tap a name to rename or rotate a seat. Tap Poison or Commander to edit a counter. Commander damage also changes life. The board shows the highest damage from a single opponent. Tap the bottom of a counter to return."))
        end}},
        {{tr("Cancel")}},
    })
end

function Board:playerMenu(i)
    local d,tr=self.data,self.tr
    self:menu(self:seat(i),{
        {{tr("Rename"),function()
            self.panel:input(tr("Player name"),self:seat(i),tr("Cancel"),tr("Save"),function(name)
                d.names[i]=name
                self:changed()
            end)
        end}},
        {{tr("Rotate seat"),function() d.flips[i]=not d.flips[i];self:changed() end}},
        {{tr("Cancel")}},
    })
end

function Board:commander(i)
    local function selectSource(j)
        self.modes[i]=j
        self:changed(i)
    end
    if self.data.players==2 then selectSource(3-i);return end
    local options={}
    for j=1,self.data.players do
        if j~=i then
            options[#options+1]={{self:seat(j).."   ·   "..Match.value(self.data,i,j),function() selectSource(j) end}}
        end
    end
    options[#options+1]={{self.tr("Cancel")}}
    self:menu(string.format(self.tr("Damage to %s from…"),self:seat(i)),options)
end

function Board:dice()
    local tr=self.tr
    local row={}
    for _k,n in ipairs({4,6,8,10,12,20}) do
        row[#row+1]={"D"..n,function() self.panel:message("D"..n.."   ·   "..math.random(n)) end}
    end
    self:menu(tr("Dice"),{row,{{tr("Coin"),function()
        self.panel:message(math.random(2)==1 and tr("Heads") or tr("Tails"))
    end}},{{tr("Cancel")}}})
end

function Board:history()
    local lines={}
    for n=#self.data.history,1,-1 do
        local e=self.data.history[n]
        lines[#lines+1]=string.format("%s   %s   ·   %s   %+d → %d",
            os.date("%H:%M",e.time),self:seat(e.seat),self:kindName(e.kind),e.delta,e.value)
    end
    if #lines==0 then self.panel:message(self.tr("No changes yet"));return end
    self.panel:view(self.tr("History"),table.concat(lines,"\n"))
end

function Board:press(ges,held)
    local x,y=ges.pos.x-self.dimen.x,ges.pos.y-self.dimen.y
    local i,u,v=Match.hit(self.tiles,x,y)
    if not i then
        if held then return true end
        local n=math.floor(x*5/self.dimen.w)+1
        if n==1 then self:onClose()
        elseif n==2 then
            local seat=Match.undo(self.data)
            if seat then self.modes[seat]=nil; self:changed(seat)
            else self.panel:message(self.tr("No changes yet")) end
        elseif n==3 then self:gameMenu()
        elseif n==4 then self:dice()
        elseif n==5 then self:history() end
    elseif v<0.195 then
        if self.modes[i] then self.modes[i]=nil; self:changed(i)
        else self:playerMenu(i) end
    elseif v>=0.825 then
        if self.modes[i] then self.modes[i]=nil; self:changed(i)
        elseif u<0.5 then self.modes[i]="poison";self:changed(i)
        else self:commander(i) end
    else
        local delta=(u<0.5 and -1 or 1)*(held and 5 or 1)
        if Match.change(self.data,i,self.modes[i] or "life",delta) then self:changed(i) end
    end
    return true
end
function Board:onTableTap(arg,ges) return self:press(ges,false) end
function Board:onTableHold(arg,ges) return self:press(ges,true) end
function Board:onClose()
    UI:close(self,"full")
    return true
end
function Board:onCloseWidget() self:release() end

return Board
