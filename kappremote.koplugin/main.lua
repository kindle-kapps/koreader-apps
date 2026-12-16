local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappremote_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappremote", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update K-Apps and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Remote")

    local dir=require("datastorage"):getSettingsDir().."/"
    local function session()
        local stamp=require("libs/libkoreader-lfs").attributes(dir.."kapps-remote.session","modification")
        if not stamp or math.abs(os.time()-stamp)>20 then return end
        local f=io.open(dir.."kapps-remote.session","rb")
        if not f then return end
        local token=f:read(64)
        f:close()
        if token and #token==32 and token:match("^%x+$") then return token end
    end
    local profiles={
        {_("Music"),{
            {"play",_("Play / pause")},
            {"prev",_("Previous"),"next",_("Next")},
            {"down",_("Volume −"),"up",_("Volume +")},
            {"mute",_("Mute")},
        }},
        {_("Slides"),{
            {"start",_("Start presentation")},
            {"back",_("Previous"),"forward",_("Next")},
            {"blank",_("Black screen"),"endshow",_("End")},
        }},
        {_("Desktop"),{
            {"switch",_("Switch window")},
            {"left",_("Snap left"),"right",_("Snap right")},
            {"desktop",_("Show desktop")},
        }},
    }
    local tab=1
    local labels={}
    for _i,group in ipairs(profiles) do
        for _j,r in ipairs(group[2]) do
            labels[r[1]]=r[2]
            if r[3] then labels[r[3]]=r[4] end
        end
    end
    local custom=G_reader_settings:readSetting("kappremote_pad") or {"play","mute","down","up","switch","desktop"}
    local editing,slot=false,nil
    local nextId=0
    local function send(action)
        local token=session()
        if not token then return p:message(_("Start Remote on the PC first.")) end
        local base=dir.."kapps-remote-"..token
        for n=1,8 do
            local serial=math.max(nextId,os.time()*100)+n
            local file=base.."-"..string.format("%012d",serial)
            local existing=io.open(file,"rb")
            if existing then existing:close()
            else
                local tmp=base..".part"
                local f=io.open(tmp,"wb")
                local ok=f and f:write(action,"\n")
                local closed=f and f:close()
                if ok and closed and os.rename(tmp,file) then nextId=serial;return end
                os.remove(tmp)
                break
            end
        end
        p:message(_("Remote busy. Check the PC connection."))
    end
    local function action(code,label)
        return {label,function()
            if slot then
                custom[slot]=code
                G_reader_settings:saveSetting("kappremote_pad",custom)
                slot,tab=nil,4
                p:refresh()
            else send(code) end
        end}
    end
    function p:render()
        if tab==4 then
            local function tile(i)
                return {labels[custom[i]],function()
                    if editing then slot=i;tab=1;self:refresh() else send(custom[i]) end
                end}
            end
            self:row({_("‹ Profiles"),function() tab=1;editing=false;self:refresh() end},
                {editing and _("Done") or _("Edit"),function() editing=not editing;self:refresh() end})
            if editing then self:row(_("Choose a button to replace")) end
            for i=1,6,2 do self:row(tile(i),tile(i+1)) end
            return
        end
        local tabs={}
        for i,group in ipairs(profiles) do
            tabs[i]={group[1],function() tab=i;self.page=1;self:refresh() end,nil,i==tab,role="tabs"}
        end
        self.pin=1
        self:row(unpack(tabs))
        for i,r in ipairs(profiles[tab][2]) do
            local button=action(r[1],r[2])
            if i==1 then button.role="primary" end
            if r[3] then self:row(button,action(r[3],r[4])) else self:row(button) end
        end
        if slot then
            self:row({_("Choose an action · Cancel"),function() slot=nil;tab=4;self:refresh() end})
            return
        end
        self:row({_("My pad"),function() tab=4;self:refresh() end},{_("Connect PC"),function()
            self:view("K-Remote",_("In Kindle Manager open K-Apps and start K-Remote. Disable test mode to send shortcuts to the active window."))
        end,"Windows · SSH"})
    end
    p:show()
    return true
end

return App
