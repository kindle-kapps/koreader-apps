local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappstudio_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappstudio", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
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
        local json=require("json").encode({columns=prefs.columns or 4,versions=prefs.show_version==true,
            size=theme.size or 18,icon=theme.icon or 54,contrast=theme.contrast or false,square=theme.square or false})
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
                and (t.size==17 or t.size==18 or t.size==19 or t.size==21) and (t.icon==44 or t.icon==54 or t.icon==62) then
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
        local columns=prefs.columns or 4
        self:menu({
            {text=_("Export"),callback=function() self:confirm(_("Write or replace documents/K-Apps-theme.json?"),export) end},
            {text=_("Import"),callback=function() self:confirm(_("Apply documents/K-Apps-theme.json?"),import) end},
            {text=_("Restore defaults"),callback=function()
                hidden={};G_reader_settings:saveSetting("kapps_hidden_widgets",hidden);theme={}; prefs.columns=4; prefs.show_version=false;apply()
            end},
        })
        self:section(_("Presets"))
        self:item{title=_("Classic"),subtitle=_("3 columns, large icons, versions"),on_tap=function() preset(3,19,54,false,false,true) end}
        self:item{title=_("Compact"),subtitle=_("4 columns, small icons, square corners"),on_tap=function() preset(4,17,44,false,true,false) end}
        self:item{title=_("Bold"),subtitle=_("3 columns, big icons, high contrast"),on_tap=function() preset(3,21,62,true,true,false) end}
        self:section(_("Apps grid"))
        self:item{title=_("Columns"),value=tostring(columns),on_tap=function() prefs.columns=columns==3 and 4 or 3;apply() end}
        self:item{title=_("Icon size"),value=(theme.icon or 54).." px",on_tap=function() theme.icon=({[44]=54,[54]=62,[62]=44})[theme.icon or 54];apply() end}
        self:item{title=_("Versions"),check=prefs.show_version==true,on_tap=function() prefs.show_version=not prefs.show_version;apply() end}
        self:section(_("Panels"))
        self:item{title=_("Panel text"),value=(theme.size or 18).." px",on_tap=function() theme.size=({[17]=19,[19]=21,[21]=17})[theme.size] or 19;apply() end}
        self:item{title=_("Font"),value=theme.font and theme.font:match("[^/]+$") or _("Choose a font in K-Fonts")}
        self:item{title=_("High contrast"),check=theme.contrast==true,on_tap=function() theme.contrast=not theme.contrast;apply() end}
        self:item{title=_("Square corners"),check=theme.square==true,on_tap=function() theme.square=not theme.square;apply() end}
        self:section(_("K-Desk widgets"))
        local labels={_("Weather"),_("Book"),_("Events"),_("Tasks")}
        for i,k in ipairs({"weather","book","events","tasks"}) do
            self:item{title=labels[i],check=not hidden[k],on_tap=function()
                hidden[k]=not hidden[k]
                G_reader_settings:saveSetting("kapps_hidden_widgets",hidden)
                self:refresh()
            end}
        end
    end
    p:show()
    return true
end

return App
