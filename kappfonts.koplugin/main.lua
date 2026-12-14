local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappfonts_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappfonts", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Fonts")
    local fonts=require("fontlist"):getFontList()
    local favorites=G_reader_settings:readSetting("kappfonts_favorites") or {}
    local sample=G_reader_settings:readSetting("kappfonts_sample") or _("A quiet morning · 123")
    local size,only,selected=20,false,nil
    local function style(file)
        local theme=G_reader_settings:readSetting("kapps_style") or {}
        theme.font=file
        G_reader_settings:saveSetting("kapps_style",theme)
        p:refresh()
    end
    function p:render()
        if selected then
            self:row({_("Back"),function() selected=nil; self.page=1; self:refresh() end},
                {favorites[selected] and _("Unfavorite") or _("Favorite"),function()
                    favorites[selected]=not favorites[selected] or nil
                    G_reader_settings:saveSetting("kappfonts_favorites",favorites); self:refresh()
                end})
            self:row({selected:match("[^/]+$"),function() self:message(selected) end})
            for _i,n in ipairs({16,22,30}) do self:row({sample,nil,n.." px",false,n,font=selected}) end
            self:row({_("Use in K-Apps panels"),function() style(selected) end})
            return
        end
        self:row({only and _("All fonts") or _("Favorites"),function() only=not only; self:refresh() end},
            {_("Sample"),function()
                self:input(_("Preview text"),sample,_("Cancel"),_("Save"),function(s)
                    sample=s; G_reader_settings:saveSetting("kappfonts_sample",s); self:refresh()
                end)
            end},{_("Default"),function() style(nil) end})
        for _i,file in ipairs(fonts) do
            if (not only or favorites[file]) and file:lower():match("%.[ot]t[fc]$") then
                self:row({sample,function() selected=file; self.page=1; self:refresh() end,
                    file:match("[^/]+$"),favorites[file],size,font=file})
            end
        end
        if #self.rows==1 then self:row(_("No fonts here")) end
    end
    p:show()
    return true
end

return App
