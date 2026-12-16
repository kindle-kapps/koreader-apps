local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapprandom_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapprandom", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Random")
    local books, choice = {}, nil
    local status, minutes, topic = 1,0,""
    local labels = {_("Unfinished"),_("Not started"),_("In progress"),_("All books")}
    p:busy(_("Looking for books…"),function()
        Panel.books(function(path,title,data,props)
            local read = tonumber(data.percent_finished) or 0
            local done = read>=1 or (data.summary or {}).status=="complete"
            local pages = tonumber(data.doc_pages or props.pages)
            books[#books+1] = {path=path,title=title,authors=props.authors or "",
                text=(title.." "..path.." "..tostring(props.keywords or "").." "..(props.authors or "")):lower(),
                status=done and 4 or (read>0 and 3 or 2),
                left=pages and math.max(0,math.ceil(pages*(1-read)))}
        end)
    end,_("Could not read the library"))
    local function pick()
        local pool = {}
        for _i,b in ipairs(books) do
            if (status==4 or status==b.status or (status==1 and b.status~=4))
                and (minutes==0 or (b.left and b.left*2<=minutes)) and b.text:find(topic,1,true) then
                pool[#pool+1]=b
            end
        end
        local n = #pool>0 and math.random(#pool)
        if #pool>1 and pool[n]==choice then n=n%#pool+1 end
        choice = n and pool[n] or nil
    end
    local function again() pick(); p.page = 1; p:refresh() end
    pick()
    function p:render()
        if choice then
            self:hero{label=_("Your next book"),value=choice.title,value_size=26,
                caption=(choice.authors~="" and choice.authors or nil),on_tap=function() self:view(choice.title,choice.path) end}
            if choice.left then self:note(string.format(_("Pages left: %d"),choice.left)) end
            self:button(_("Pick again"),again)
            self:primary(_("Read"),function()
                local path=choice.path
                self:onClose()
                UIManager:nextTick(function()
                    local reader=require("apps/reader/readerui")
                    if reader.instance then reader.instance:switchDocument(path) else reader:showReader(path) end
                end)
            end)
        else
            self:hero{label=_("Your next book"),value=_("No match. Try a broader filter."),value_size=20}
        end
        self:section(_("Filters"))
        self:item{title=_("Reading status"),value=labels[status],on_tap=function() status=status%4+1; again() end}
        self:item{title=_("Length"),subtitle=_("At 2 min per page"),value=minutes==0 and _("Any length") or minutes.." min",
            on_tap=function()
                minutes=({[0]=30,[30]=60,[60]=120,[120]=240})[minutes] or 0
                again()
            end}
        self:item{title=_("Topic, author or folder"),value=topic~="" and topic or _("Any"),on_tap=function()
            if topic~="" then topic=""; again(); return end
            self:input(_("Topic, author or folder"),"",_("Cancel"),_("Filter"),function(s) topic=s:lower(); again() end)
        end}
        if minutes>0 then self:note(_("Only books with known page counts")) end
    end
    p:show()
    return true
end

return App
