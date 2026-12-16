local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappdiagnostics_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappdiagnostics", is_doc_only = false }

local function shades(done)
    local Screen=require("device").screen
    local BB=require("ffi/blitbuffer")
    local w,h=Screen:getWidth(),Screen:getHeight()
    local Pattern=require("ui/widget/container/inputcontainer"):extend{covers_fullscreen=true,step=1}
    function Pattern:init()
        self.dimen=require("ui/geometry"):new{x=0,y=0,w=w,h=h}
        self.ges_events.Next={require("ui/gesturerange"):new{ges="tap",range=self.dimen}}
    end
    function Pattern:paintTo(bb,x,y)
        local colors={0,255,128}
        if self.step<4 then bb:paintRect(x,y,w,h,BB.Color8(colors[self.step])); return end
        for i=0,15 do
            local left=math.floor(i*w/16)
            bb:paintRect(x+left,y,math.floor((i+1)*w/16)-left,h,BB.Color8(i*17))
        end
    end
    function Pattern:onNext()
        self.step=self.step+1
        if self.step>4 then UIManager:close(self,"full"); done()
        else UIManager:setDirty(self,"full") end
        return true
    end
    UIManager:show(Pattern:new{},"full")
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Diagnostics")
    local device=require("device")
    local results=G_reader_settings:readSetting("kappdiagnostics_results") or {}
    local function record(k,ok)
        results[k]={ok=ok,at=os.date("%d/%m %H:%M")}
        G_reader_settings:saveSetting("kappdiagnostics_results",results)
        p:refresh()
    end
    local function test(key,label,fn)
        local r=results[key]
        p:row({label,fn,r and ((r.ok and _("Passed") or _("Check")).." · "..r.at) or _("Not tested")})
    end
    local hit
    function p:render()
        if hit then
            local count=0
            for i=1,16 do if hit[i] then count=count+1 end end
            self:row({string.format(_("Tap each target · %d/16"),count),nil,_("Test the entire grid")})
            for y=0,3 do
                local line={}
                for x=1,4 do
                    local i=y*4+x
                    line[x]={hit[i] and "✓" or tostring(i),function()
                        if not hit[i] and count==15 then hit=nil; record("touch",true)
                        else hit[i]=true; self:refresh() end
                    end,nil,hit[i]}
                end
                self:row(unpack(line))
            end
            self:row({_("Report a missed target"),function() hit=nil; record("touch",false) end})
            return
        end
        test("screen",_("Pixel and grayscale test"),function()
            self:confirm(_("Tap through black, white, gray and 16 shades. Look for stuck pixels and uneven areas."),function()
                shades(function()
                    local box=require("ui/widget/confirmbox"):new{
                        text=_("Did all test patterns look correct?"),ok_text=_("Passed"),cancel_text=_("Check"),
                        ok_callback=function() record("screen",true) end,cancel_callback=function() record("screen",false) end}
                    UIManager:show(box)
                end)
            end)
        end)
        test("touch",_("Touch grid"),function() hit={}; self.page=1; self:refresh() end)
        test("power",_("Check battery sensor"),function()
            local ok,n=pcall(function() return device:getPowerDevice():getCapacity() end)
            record("power",ok and type(n)=="number" and n>=0 and n<=100)
        end)
        test("wifi",_("Check Wi-Fi and DNS"),function()
            local ok=self:busy(_("Resolving example.org…"),function()
                local wifi=false
                for _i,iface in ipairs(require("ffi/netinfo"):new():retrieve()) do
                    if iface.ipv4 and (iface.wireless or iface.name=="wlan0") then wifi=true end
                end
                assert(wifi and require("socket").dns.toip("example.org"))
            end,_("Check Wi-Fi or DNS."))
            record("wifi",ok)
        end)
        self:row({_("Reset results"),function() results={}; G_reader_settings:saveSetting("kappdiagnostics_results",results); self:refresh() end})
    end
    p:show()
    return true
end

return App
