local Device = require("device")
local Screen = Device.screen
local UI = require("ui/uimanager")
local Input = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local Range = require("ui/gesturerange")
local BB = require("ffi/blitbuffer")
local Text = require("ui/widget/textwidget")
local Font = require("ui/font")
local Board = Input:extend{ name="kappriftbound_table", covers_fullscreen=true, disable_double_tap=true }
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
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.ges_events.Duel={Range:new{ges="tap",range=function() return self.dimen end}}
    if Device:hasKeys() then self.key_events.Close={{Device.input.group.Back}} end
end

function Board:release()
    for _i,buffer in pairs(self.images or {}) do buffer:free() end
    self.images={}
end

function Board:seat(i)
    local w,h,d=self.dimen.w,self.height,self.game
    local bb=BB.new(w,h,BB.TYPE_BB8)
    self.images[i]=bb
    if i==1 then bb:rotate(180) end
    bb:fill(white)
    local score=d.points[i]
    label(bb,score==8 and self.winner or d.names[i],w/2,h*.105,22,w*.88)
    label(bb,score,w/2,h*.41,math.min(128,int(115*h/px(340))),w*.46)
    label(bb,"−",w*.16,h*.41,54,w*.24,gray)
    label(bb,"+",w*.84,h*.41,54,w*.24,gray)
    local step=w*.1
    for n=1,8 do
        bb:paintRoundedRect(int(step*n)+px(3),int(h*.675),int(step)-px(6),px(9),
            n<=score and black or BB.Color8(205),px(4))
    end
    for n=1,2 do
        local x=int(w*n/3)
        local width=int(w*.30)
        local y=int(h*.77)
        local bh=int(h*.20)
        local owner=d.fields[n]
        if owner==i then
            bb:paintRoundedRect(x-int(width/2),y,width,bh,black,px(9))
        else
            bb:paintBorder(x-int(width/2),y,width,bh,px(1),gray,px(9))
        end
        label(bb,self.fields[n]..(owner==i and " ✓" or owner==0 and "" or " ↑"),x,y+bh/2,16,width-px(8),owner==i and white or black)
    end
    if i==1 then bb:rotate(180) end
end

function Board:paintTo(bb,x,y)
    local w,h=Screen:getWidth(),Screen:getHeight()
    if not self.images or self.dimen.w~=w or self.dimen.h~=h then
        self:release()
        self.dimen.w,self.dimen.h=w,h
        self.height=math.floor((h-px(64))/2)
    end
    self.dimen.x,self.dimen.y=x,y
    local mid=self.height
    for i=1,2 do
        if not self.images[i] then self:seat(i) end
        bb:blitFrom(self.images[i],x,y+(i-1)*(h-mid),0,0,w,mid)
    end
    bb:paintRect(x,y+mid,w,h-2*mid,black)
    for i,title in ipairs(self.controls) do label(bb,title,x+(i-.5)*w/3,y+h/2,18,w*.31,white) end
end

function Board:changed()
    self:release()
    self.save()
    UI:setDirty(self,"ui")
end

function Board:onDuel(arg,ges)
    local d=self.game
    local x=(ges.pos.x-self.dimen.x)/self.dimen.w
    local y=ges.pos.y-self.dimen.y
    local h=self.dimen.h
    if y>=self.height and y<h-self.height then
        if x<1/3 then return self:onClose()
        elseif x<2/3 then
            local prev=table.remove(d.history)
            if prev then d.points,d.fields=prev.points,prev.fields;self:changed() end
        else
            self.panel:confirm(self.resetText,function()
                d.points,d.fields,d.history={0,0},{0,0},{}
                self:changed()
            end)
        end
        return true
    end
    local i=y<self.height and 1 or 2
    if i==1 then x,y=1-x,self.height-y else y=y-h+self.height end
    local before={points={unpack(d.points)},fields={unpack(d.fields)}}
    if y>=self.height*.75 then
        if x<.18 or x>.82 then return true end
        local n=x<.5 and 1 or 2
        d.fields[n]=d.fields[n]==i and 0 or i
    elseif y<self.height*.19 then
        self.rename(i,function() self:changed() end)
        return true
    else
        local delta=x<.5 and -1 or 1
        if delta<0 and d.points[i]==0 or delta>0 and math.max(unpack(d.points))>=8 then return true end
        d.points[i]=d.points[i]+delta
    end
    table.insert(d.history,before)
    if #d.history>64 then table.remove(d.history,1) end
    self:changed()
    return true
end
function Board:onClose()
    UI:close(self,"full")
    self.panel:refresh()
    return true
end
function Board:onCloseWidget() self:release() end

return Board
