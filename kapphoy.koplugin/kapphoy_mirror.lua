local UI=require("ui/uimanager")
local Input=require("ui/widget/container/inputcontainer")
local Screen=require("device").screen
local BB=require("ffi/blitbuffer")
local path=require("datastorage"):getSettingsDir().."/kapps-screen.png"
local Mirror=Input:extend{name="kapphoy_mirror",covers_fullscreen=true}

function Mirror:init()
    self.dimen=Screen:getSize()
    self.ges_events.Close={require("ui/gesturerange"):new{ges="tap",range=self.dimen}}
    self.label=require("ui/widget/textwidget"):new{text=self.hint,face=require("ui/font"):getFace("cfont",18),max_width=self.dimen.w}
    self.poll=function()
        if self.closed then return end
        if UI:getTopmostVisibleWidget()==self then
            local file=io.open(path,"rb")
            local bytes
            if file then
                bytes=file:read(524289)
                file:close()
            end
            if bytes~=self.bytes then
                self.bytes=bytes
                if self.image then self.image:free();self.image=nil end
                if bytes and #bytes<=524288 and bytes:sub(1,8)=="\137PNG\r\n\26\n"
                    and bytes:sub(17,24)=="\0\0\2\88\0\0\3\32" then
                    local ok,img=pcall(function() return require("ui/renderimage"):renderImageData(bytes,#bytes,false) end)
                    if ok and img then
                        local scale=math.min(self.dimen.w/600,self.dimen.h/800)
                        self.image=img:scale(math.floor(600*scale),math.floor(800*scale))
                        img:free()
                    end
                end
                UI:setDirty(self,"ui")
            end
        end
        UI:scheduleIn(2,self.poll)
    end
    UI:nextTick(self.poll)
end

function Mirror:paintTo(bb,x,y)
    local w,h=self.dimen.w,self.dimen.h
    bb:paintRect(x,y,w,h,BB.COLOR_WHITE)
    local img=self.image
    if img then
        local iw,ih=img:getWidth(),img:getHeight()
        bb:blitFrom(img,x+math.floor((w-iw)/2),y+math.floor((h-ih)/2),0,0,iw,ih)
    else
        self.label:paintTo(bb,x+math.floor((w-self.label:getSize().w)/2),y+math.floor(h/2))
    end
end
function Mirror:onClose() UI:close(self,"full");return true end
function Mirror:onCloseWidget()
    self.closed=true
    UI:unschedule(self.poll)
    if self.image then self.image:free() end
    self.label:free()
end
return Mirror
