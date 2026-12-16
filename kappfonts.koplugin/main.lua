local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappfonts_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappfonts", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Fonts")
    local fonts=require("fontlist"):getFontList()
    local favorites=G_reader_settings:readSetting("kappfonts_favorites") or {}
    local sample=G_reader_settings:readSetting("kappfonts_sample") or _("A quiet morning · 123")
    local only,selected=false,nil
    local function style(file)
        local theme=G_reader_settings:readSetting("kapps_style") or {}
        theme.font=file
        G_reader_settings:saveSetting("kapps_style",theme)
        p:refresh()
    end
    local function name(file) return file:match("[^/]+$") end
    function p:render()
        local theme=G_reader_settings:readSetting("kapps_style") or {}
        if selected then
            local file=selected
            self.title=name(file):gsub("%.[^.]+$","")
            self:back(function() selected=nil; self.title="K-Fonts"; self.page=1; self:refresh() end)
            self:menu({{text=_("Favorite"),checked=favorites[file] and true or false,callback=function()
                favorites[file]=not favorites[file] or nil
                G_reader_settings:saveSetting("kappfonts_favorites",favorites); self:refresh()
            end}})
            for _i,n in ipairs({16,22,30}) do
                self:item{title=sample,subtitle=n.." px",font=file,size=n,height=Panel.ui.px(n+56)}
            end
            if theme.font==file then
                self:note(_("K-Apps panels use this font."))
            else
                self:primary(_("Use in K-Apps panels"),function() style(file) end)
            end
            return
        end
        self.title="K-Fonts"
        self:menu({
            {text=_("Favorites only"),checked=only,callback=function() only=not only; self.page=1; self:refresh() end},
            {text=_("Preview text"),callback=function()
                self:input(_("Preview text"),sample,_("Cancel"),_("Save"),function(s)
                    sample=s; G_reader_settings:saveSetting("kappfonts_sample",s); self:refresh()
                end)
            end},
            {text=_("Use the default font in K-Apps panels"),enabled=theme.font~=nil,callback=function() style(nil) end},
        })
        for _i,file in ipairs(fonts) do
            if (not only or favorites[file]) and file:lower():match("%.[ot]t[fc]$") then
                self:item{title=sample,subtitle=name(file),font=file,size=20,
                    value=(favorites[file] and "★" or nil),
                    on_tap=function() selected=file; self.page=1; self:refresh() end}
            end
        end
        self:empty(only and _("No favorite fonts yet") or _("No fonts here"),self.icon)
    end
    p.icon = self.path and self.path.."/icon.svg"
    p:show()
    return true
end

return App
