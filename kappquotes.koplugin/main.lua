local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappquotes_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappquotes", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Quotes")
    local quotes, query = {}, ""
    p:busy(_("Reading highlights…"),function()
        Panel.books(function(path,title,data)
            for _i,a in ipairs(data.annotations or {}) do
                if a.drawer and a.text and a.text~="" then
                    quotes[#quotes+1]={title=title,text=a.text,note=a.note or "",date=a.datetime or "",path=path}
                end
            end
        end)
        table.sort(quotes,function(a,b) return a.date..a.path..a.text>b.date..b.path..b.text end)
    end,_("Could not read highlights"))
    local function show(q)
        p:view(q.title,q.text.."\n\n"..q.note.."\n"..q.date)
    end
    function p:render()
        if #quotes==0 then self:row(_("No saved highlights in documents")); return end
        local day = tonumber(os.date("%Y%j"))
        self:row({_("Daily quote"),function() show(quotes[day%#quotes+1]) end},
            {query=="" and _("Search") or _("Clear search"),function()
                if query~="" then query=""; self.page=1; self:refresh(); return end
                self:input(_("Search"),"",_("Cancel"),_("Search"),function(text)
                    query=text:lower()
                    self.page=1
                    self:refresh()
                end)
            end})
        for _i,q in ipairs(quotes) do
            if (q.title.." "..q.text.." "..q.note):lower():find(query,1,true) then
                self:row({q.text,function() show(q) end,q.title})
            end
        end
        if #self.rows==1 then self:row(_("No matches")) end
    end
    p:show()
    return true
end

return App
