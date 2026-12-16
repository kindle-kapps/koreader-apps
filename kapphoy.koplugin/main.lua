local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapphoy_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapphoy", is_doc_only = false }

function App:init()
    require("dispatcher"):registerAction("kapphoy_open",{category="none",event="KAppLaunchHoy",title="K-Dashboard",general=true})
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Dashboard")
    local path=require("datastorage"):getSettingsDir().."/kapps-dashboard.json"
    local samples,paused={},false
    local function read()
        local f=io.open(path,"rb")
        if not f then return end
        local text=f:read(32768)
        f:close()
        local ok,d=pcall(require("json").decode,text)
        if not ok or type(d)~="table" then return end
        for _i,k in ipairs({"ram","cpu","disk","uptime","processes","at","interval"}) do
            if type(d[k])~="number" or d[k]<0 then return end
        end
        if not samples[1] or samples[1].at~=d.at then
            table.insert(samples,1,d)
            if #samples>30 then table.remove(samples) end
        end
    end
    read()
    local function mirror()
        UIManager:show(require("kapphoy_mirror"):new{
            hint=_("Start sharing in Kindle Manager. Tap to exit."),
        },"full")
    end
    function p:render()
        self.extra={{_("Refresh"),function() read();self:refresh() end},
            {paused and _("Resume") or _("Pause"),function() paused=not paused;self:refresh() end},
            {_("Setup"),function() self:view("K-Dashboard",_("Open K-Apps in Kindle Manager and start PC stats or screen sharing. Tap the shared screen to return.")) end}}
        self:row({_("PC screen"),mirror,role="primary"},{paused and _("Resume") or _("Pause"),self.extra[2][2],role="tools"})
        if not Panel.options then self:row(self.extra[1],self.extra[3]) end
        local d=samples[1]
        if not d then self:row(_("Waiting for the PC companion")); self:row({_("Setup"),self.extra[3][2],role="primary"}); return end
        local age=os.time()-d.at
        local state=math.abs(age)>math.max(90,3*d.interval) and _("Stale data") or _("Recent data")
        self:row({paused and _("Pause") or state,nil,os.date("%d/%m %H:%M:%S",d.at),role="hero"})
        for _i,key in ipairs({"cpu","ram","disk"}) do
            local value=math.min(100,d[key])
            self:row({(key=="disk" and _("System drive") or key:upper()).."   "..value.." %",nil,nil,false,20,value/100})
        end
        self:row({d.processes,nil,_("Processes")},{string.format("%d h %02d min",d.uptime/60,d.uptime%60),nil,_("Uptime")})
        if type(d.status)=="string" and d.status~="" then self:row({d.status,function() self:view("K-Dashboard",d.status) end}) end
        self:row({_("Session history"),function()
            local lines={}
            for _i,item in ipairs(samples) do
                lines[#lines+1]=string.format("%s    CPU %d %%    RAM %d %%",os.date("%H:%M:%S",item.at),item.cpu,item.ram)
            end
            self:view("K-Dashboard",table.concat(lines,"\n"))
        end})
    end
    local function poll()
        if p.closed then return end
        if not paused and UIManager:getTopmostVisibleWidget()==p then
            local prev=samples[1]
            read()
            local d=samples[1]
            if prev~=d or (d and os.time()-d.at>=math.max(90,3*d.interval) and os.time()-d.at<math.max(90,3*d.interval)+16) then p:refresh() end
        end
        UIManager:scheduleIn(5,poll)
    end
    function p:cleanup() UIManager:unschedule(poll) end
    UIManager:scheduleIn(5,poll)
    p:show()
    return true
end

App.onKAppLaunchHoy=App.onKAppLaunch
return App
