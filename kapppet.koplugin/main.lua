local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapppet_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapppet", is_doc_only = false }

local function stats()
    local db
    local ok,a,b=pcall(function()
        local path=require("datastorage"):getSettingsDir().."/statistics.sqlite3"
        if not require("libs/libkoreader-lfs").attributes(path) then return 0,0 end
        db=require("lua-ljsqlite3/init").open(path)
        local total,today=db:rowexec([[SELECT COALESCE(SUM(duration),0),
            COALESCE(SUM(CASE WHEN start_time>=strftime('%s','now','localtime','start of day','utc') THEN duration ELSE 0 END),0)
            FROM page_stat_data]])
        return math.floor(tonumber(total)/60),math.floor(tonumber(today)/60)
    end)
    if db then db:close() end
    if ok then return a,b end
    return 0,0
end

local sprite=require("kapppet_sprite")

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Pet")
    local pet=G_reader_settings:readSetting("kapppet_profile") or {name="Milo",hat=1}
    local minutes,today=stats()
    pet.grown=minutes>=300
    G_reader_settings:saveSetting("kapppet_profile",pet)
    local function save() G_reader_settings:saveSetting("kapppet_profile",pet);p:refresh() end
    local hats={_("None"),_("Bow"),_("Crown")}
    local thresholds={0,30,180}
    local function unlock(i)
        if minutes>=thresholds[i] then pet.hat=i;save()
        else p:message(string.format(_("Read %d more minutes to unlock."),thresholds[i]-minutes)) end
    end
    function p:render()
        self:row({widget=sprite(pet.hat,today>0,minutes>=300)})
        self:row({pet.name,function() self:input(_("Name"),pet.name,_("Cancel"),_("Save"),function(s) pet.name=s; save() end) end,
            today>=30 and _("Delighted") or today>0 and _("Playful") or _("Sleepy")})
        self:row({string.format(_("Level %d · %d min"),math.floor(minutes/60)+1,minutes),nil,
            string.format(_("%d min until next level"),60-minutes%60),false,19,minutes%60/60})
        self:row({string.format(_("Today · %d / 30 min"),today),nil,_("Read to wake your companion"),false,18,math.min(1,today/30)})
        local buttons={}
        for i,name in ipairs(hats) do
            buttons[i]={name,function() unlock(i) end,minutes<thresholds[i] and thresholds[i].." min" or "✓",pet.hat==i}
        end
        self:row(unpack(buttons))
        self:row({_("Show on K-Sleep info screen"),function() pet.sleep=not pet.sleep;save() end,nil,pet.sleep})
        self:row({_("Milestones"),function()
            self:view("K-Pet",_("Saved reading time counts toward growth. Every hour adds a level. At 30 minutes you earn a bow, at 3 hours a crown, and at 5 hours your companion grows a tail. Enable reading statistics in KOReader."))
        end})
    end
    p:show()
    return true
end

return App
