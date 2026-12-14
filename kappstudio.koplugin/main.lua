local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappstudio_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappstudio", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Studio")
    local prefs=G_reader_settings:readSetting("kapps_prefs") or {}
    local theme=G_reader_settings:readSetting("kapps_style") or {}
    local hidden=G_reader_settings:readSetting("kapps_hidden_widgets") or {}
    local file=Panel.documents.."/K-Apps-theme.json"
    local function apply()
        G_reader_settings:saveSetting("kapps_style",theme)
        G_reader_settings:saveSetting("kapps_prefs",prefs)
        p:refresh()
    end
    local function preset(columns,size,icon,contrast,square,versions)
        prefs.columns,prefs.show_version=columns,versions
        theme={size=size,icon=icon,contrast=contrast,square=square,font=theme.font}
        apply()
    end
    local function export()
        local json=require("json").encode({columns=prefs.columns or 3,versions=prefs.show_version~=false,
            size=theme.size or 19,icon=theme.icon or 54,contrast=theme.contrast or false,square=theme.square or false})
        local f=io.open(file..".tmp","wb")
        if f then
            local ok=f:write(json)
            if f:close() and ok and os.rename(file..".tmp",file) then p:message(file);return end
        end
        p:message(_("Could not save theme"))
    end
    local function import()
        local f=io.open(file,"rb")
        if f then
            local ok,t=pcall(require("json").decode,f:read(4096) or "")
            f:close()
            if ok and type(t)=="table" and (t.columns==3 or t.columns==4)
                and (t.size==17 or t.size==19 or t.size==21) and (t.icon==44 or t.icon==54 or t.icon==62) then
                preset(t.columns,t.size,t.icon,t.contrast==true,t.square==true,t.versions~=false)
                return
            end
        end
        p:message(_("Missing or invalid theme in documents"))
    end
    local launcher=self.ui and self.ui.kapps
    function p:cleanup()
        if launcher and launcher.screen and UIManager:isWidgetShown(launcher.screen) then
            launcher.screen.page=1;launcher.screen:refresh()
        end
    end
    function p:render()
        self:row({_("Classic"),function() preset(3,19,54,false,false,true) end},
            {_("Compact"),function() preset(4,17,44,false,true,false) end},
            {_("Bold"),function() preset(3,21,62,true,true,false) end})
        self:row({_("Grid"),function() prefs.columns=(prefs.columns or 3)==3 and 4 or 3;apply() end,
            string.format(_("%d columns"),prefs.columns or 3)},
            {_("Versions"),function() prefs.show_version=prefs.show_version==false;apply() end,nil,prefs.show_version~=false})
        self:row({_("Icons"),function() theme.icon=({[44]=54,[54]=62,[62]=44})[theme.icon or 54];apply() end,(theme.icon or 54).." px"},
            {_("Panel text"),function() theme.size=({[17]=19,[19]=21,[21]=17})[theme.size or 19];apply() end,(theme.size or 19).." px"})
        self:row({_("High contrast"),function() theme.contrast=not theme.contrast;apply() end,nil,theme.contrast},
            {_("Square corners"),function() theme.square=not theme.square;apply() end,nil,theme.square})
        self:row({_("Preview · 123"),nil,theme.font and theme.font:match("[^/]+$") or _("Choose a font in K-Fonts")})
        self:row({_("Export"),function() self:confirm(_("Write or replace documents/K-Apps-theme.json?"),export) end},
            {_("Import"),function() self:confirm(_("Apply documents/K-Apps-theme.json?"),import) end})
        local widgets={}
        for i,k in ipairs({"weather","book","events","tasks"}) do
            local labels={_("Weather"),_("Book"),_("Events"),_("Tasks")}
            widgets[i]={labels[i],function()
                hidden[k]=not hidden[k]
                G_reader_settings:saveSetting("kapps_hidden_widgets",hidden)
                self:refresh()
            end,"K-Desk",not hidden[k],16}
        end
        self:row(unpack(widgets))
        self:row({_("Restore defaults"),function() hidden={};G_reader_settings:saveSetting("kapps_hidden_widgets",hidden);theme={}; prefs.columns=3; prefs.show_version=true;apply() end})
    end
    p:show()
    return true
end

return App
