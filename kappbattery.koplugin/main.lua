local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappbattery_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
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

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Battery")
    function p:render()
        local history = sample()
        local last = history[#history]
        self:row({_("Update"), function() self:refresh() end})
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
