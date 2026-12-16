local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappbattery_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappbattery", is_doc_only = false }

local function sample()
    local power = require("device"):getPowerDevice()
    local level = power and power:getCapacity()
    if not level or level < 0 or level > 100 then return {} end
    local h = G_reader_settings:readSetting("kappbattery_history") or {}
    local t, charging = os.time(), power:isCharging() and true or false
    local prev = h[#h]
    if not prev or prev.level ~= level or prev.charging ~= charging or t-prev.time >= 1800 or t < prev.time then
        h[#h+1] = {level=level, time=t, charging=charging}
        if #h > 240 then table.remove(h,1) end
        G_reader_settings:saveSetting("kappbattery_history", h)
    end
    return h
end

function App:init()
    self.tick = function()
        sample()
        UIManager:scheduleIn(1800, self.tick)
    end
    UIManager:scheduleIn(10, self.tick)
end
function App:onCloseWidget()
    UIManager:unschedule(self.tick)
end
function App:onSuspend() sample() end
App.onResume = App.onSuspend
App.onCharging = App.onSuspend
App.onNotCharging = App.onSuspend

local function read(path)
    local f=io.open(path,"r")
    if not f then return "" end
    local text=f:read(16384)
    f:close()
    return text or ""
end

local function system(p, processes)
    local device=require("device")
    local memory=read("/proc/meminfo")
    local function kb(key) return tonumber(memory:match(key..":%s*(%d+)")) or 0 end
    local total,free=kb("MemTotal"),kb("MemAvailable")
    if free==0 then free=kb("MemFree")+kb("Buffers")+kb("Cached") end
    local temp=tonumber(read("/sys/class/thermal/thermal_zone0/temp"))
    local uptime=tonumber(read("/proc/uptime"):match("[%d.]+"))
    local cpu=read("/proc/cpuinfo")
    local firmware=read("/etc/prettyversion.txt"):match("[^\n]+")
    p:row({device.model or "Kindle",nil,firmware or require("version"):getCurrentRevision()})
    if total>0 then
        p:row({string.format(_("RAM · %.0f of %.0f MiB used"),(total-free)/1024,total/1024),nil,nil,false,18,1-free/total})
    end
    local disk=require("util").diskUsage("/mnt/us")
    if disk.total and disk.total>0 then
        p:row({string.format(_("%.2f GiB available"),disk.available/2^30),nil,nil,false,18,disk.used/disk.total})
    end
    local load=read("/proc/loadavg"):match("^[%d. ]+")
    p:row({cpu:match("model name%s*:%s*([^\n]+)") or cpu:match("Hardware%s*:%s*([^\n]+)") or "CPU",
        function() p:view("CPU",cpu:gsub("Serial%s*:[^\n]*","")) end,
        string.format(_("Load (1, 5, 15 min) · %s"),load or "—")})
    if temp then p:row({string.format("%.1f °C",temp>1000 and temp/1000 or temp),nil,_("Thermal sensor")}) end
    if uptime then p:row({string.format("%d h %02d min",uptime/3600,uptime/60%60),nil,_("Uptime")}) end
    p:row({_("Processes"),processes})
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-System")
    local tab=1
    local function switch(n) tab=n; p.page=1; p:refresh() end
    function p:render()
        local history = sample()
        local last = history[#history]
        self:row({_("Update"), function() self:refresh() end},
            {_("Battery"),function() switch(1) end,nil,tab==1},
            {_("Device"),function() switch(2) end,nil,tab==2})
        if tab==2 then
            system(self,function()
                local tasks={}
                for pid in require("libs/libkoreader-lfs").dir("/proc") do
                    if pid:match("^%d+$") then
                        local name=read("/proc/"..pid.."/status"):match("Name:%s*([^\n]+)")
                        if name then tasks[#tasks+1]=name.."   ·   "..pid end
                    end
                end
                table.sort(tasks)
                self:view(_("Processes"),table.concat(tasks,"\n"))
            end)
            return
        end
        if not last then self:row(_("Battery unavailable")); return end
        self:row({last.level.." %", nil, last.charging and _("Charging") or _("On battery"), false, 30, last.level/100})
        local first = last
        for i=#history-1,1,-1 do
            local prev = history[i]
            if prev.charging or first.level > prev.level or last.time-prev.time > 7*86400 then break end
            first = prev
        end
        local hours, loss = (last.time-first.time)/3600, first.level-last.level
        if not last.charging and loss >= 2 and hours >= 0.5 then
            self:row({string.format(_("About %.1f h left"), last.level*hours/loss), nil,
                string.format(_("%.2f %% per hour, including sleep"), loss/hours)})
        elseif not last.charging then
            self:row({_("Learning your usage"), nil, _("Needs 30 minutes and a 2% drop")})
        end
        for i=#history,1,-1 do
            local s = history[i]
            local mark = s.charging and " +" or ""
            self:row({os.date("%d/%m  %H:%M",s.time).."    "..s.level.." %"..mark, nil, nil, false, 17, s.level/100})
        end
    end
    p:show()
    return true
end

return App
