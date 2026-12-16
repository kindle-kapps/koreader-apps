local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappquotes_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

-- First `max` bytes of text without splitting a UTF-8 character.
local function clip(text, max)
    if #text <= max then return text end
    local cut = text:sub(1, max)
    local next_byte = text:byte(max + 1)
    if next_byte >= 128 and next_byte < 192 then cut = cut:gsub("[\192-\255][\128-\191]*$", "") end
    return cut
end

local App = Widget:extend{ name = "kappquotes", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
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
    local function search()
        p:input(_("Search"),query,_("Cancel"),_("Search"),function(text)
            query=text:lower()
            p.page=1
            p:refresh()
        end)
    end
    local icon = self.path and self.path.."/icon.svg"
    function p:render()
        self:empty(_("No saved highlights in documents"),icon)
        if #quotes==0 then return end
        self:action("appbar.search",search)
        if query~="" then
            self.subtitle=string.format(_("Search: %s"),query)
            self:menu({{text=_("Clear search"),callback=function() query=""; self.page=1; self:refresh() end}})
        else
            self.subtitle=#quotes==1 and _("1 highlight") or string.format(_("%d highlights"),#quotes)
            local q = quotes[tonumber(os.date("%Y%j"))%#quotes+1]
            self:widget(function(w)
                local UI = Panel.ui
                local V = require("ui/widget/verticalgroup")
                local inner = w-2*UI.px(18)
                return V:new{ UI.card(V:new{ align="left",
                    UI.text(UI.upper(_("Daily quote")),13,inner,true,UI.muted()), UI.vspace(UI.px(6)),
                    UI.paragraph("“"..clip(q.text:gsub("%s+"," "),320).."”",19,inner,nil,nil,UI.FILL), UI.vspace(UI.px(8)),
                    UI.text(q.title,15,inner,false,UI.muted()),
                }, w, UI.px(18), function() show(q) end), UI.vspace(UI.px(12)) }
            end)
            self:section(_("All highlights"))
        end
        local found = false
        for _i,q in ipairs(quotes) do
            if (q.title.." "..q.text.." "..q.note):lower():find(query,1,true) then
                found = true
                self:item{title=q.text,subtitle=q.title,on_tap=function() show(q) end}
            end
        end
        if not found then self:note(_("No matches")) end
    end
    p:show()
    return true
end

return App
