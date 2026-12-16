local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappriftbound_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappriftbound", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update K-Apps and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Riftbound")

    local escape = require("socket.url").escape
    local function fetch(url,image)
        local su = require("socketutil")
        local chunks, total = {}, 0
        local request = {
            url=url, redirect=false,
            headers={["User-Agent"]="KApps/1.0 (https://github.com/kindle-kapps/koreader-apps)", Accept=image and "image/png" or "application/json"},
            sink=function(chunk)
                if chunk then
                    total=total+#chunk
                    if total>2097152 then return nil,"Response too large" end
                    chunks[#chunks+1]=chunk
                end
                return 1
            end,
        }
        local http = require("socket.http")
        su:set_timeout(8,20)
        local ok,result,status = pcall(http.request,request)
        su:reset_timeout()
        assert(ok and result and status==200,"Request failed")
        if image then return table.concat(chunks) end
        return require("json").decode(table.concat(chunks))
    end
    local function lookup(fn)
        return p:busy(_("Loading…"),fn,_("Could not load data. Check Wi-Fi and try again."))
    end

    local key="kappriftbound_data"
    local data=G_reader_settings:readSetting(key) or {
        game={names={_("Player 1"),_("Player 2")},points={0,0},fields={0,0},history={}},
        decks={{name=_("My deck"),cards={}}}, saved={},
    }
    local game=data.game
    local tab,deck,card,results=1,data.decks[1]
    local function save() G_reader_settings:saveSetting(key,data) end
    local function change(n)
        tab,card=n,nil
        p.page=1
        p:refresh()
    end
    local function play()
        local board=require("kappriftbound_board"):new{
            game=game,panel=p,save=save,winner=_("Victory"),
            fields={_("Field A"),_("Field B")},
            controls={_("Exit"),_("Undo"),_("New duel")},
            resetText=_("Reset points and battlefields?"),
            rename=function(i,done)
                p:input(_("Player name"),game.names[i],_("Cancel"),_("Save"),function(name)
                    game.names[i]=name
                    done()
                end)
            end,
        }
        UIManager:show(board,"full")
    end
    local function search()
        p:input(_("Card name in English"),"",_("Cancel"),_("Search"),function(q)
            local list={}
            if lookup(function()
                local response=fetch("https://api.riftcodex.com/cards/name?size=20&fuzzy="..escape(q))
                local items=response.items or response.data or response.cards or response
                assert(items[1] or not next(items))
                for _i,c in ipairs(items) do
                    local a=c.attributes or {}
                    local stats={}
                    for i,k in ipairs({"energy","power","might"}) do
                        local labels={_("Energy"),_("Power"),_("Might")}
                        if tonumber(a[k]) then stats[#stats+1]=labels[i].." "..a[k] end
                    end
                    local line=c.set.label.." · "..c.classification.type.." · "..c.riftbound_id
                    local url=c.media and c.media.image_url
                    if type(url)~="string" or not url:match("^https://cmsassets%.rgpub%.io/sanity/images/") then url=nil end
                    list[#list+1]={id=c.id,name=c.name,line=line,stats=table.concat(stats,"   "),text=c.text.plain,image=url}
                end
            end) then results=list;change(2) end
        end)
    end
    local function show(c) card=c;p.page=1;p:refresh() end
    local function count(c,delta)
        local entry=deck.cards[c.id] or {card=c,n=0}
        entry.n=entry.n+delta
        deck.cards[c.id]=entry.n>0 and entry or nil
        save()
        p:refresh()
    end
    local function item(c)
        p:row({c.name,function() show(c) end,c.line})
    end
    local function sorted(map)
        local list={}
        for _id,c in pairs(map) do list[#list+1]=c.card or c end
        table.sort(list,function(a,b) return a.name<b.name end)
        return list
    end
    local function picture()
        local image
        if lookup(function()
            local bytes=fetch(card.image,true)
            image=assert(require("ui/renderimage"):renderImageData(bytes,#bytes,false))
        end) then
            UIManager:show(require("ui/widget/imageviewer"):new{image=image,image_disposable=true,title_text=card.name})
        end
    end
    local function detail()
        p:row({_("‹ Back"),function() change(tab) end})
        p:row({card.name,nil,card.line,false,24,role="hero"})
        local read={_("Read card"),function()
            p:view(card.name,card.line.."\n\n"..card.stats.."\n\n"..card.text.."\n\nRiftcodex")
        end,card.stats,role="primary"}
        if card.image then p:row(read,{_("Image"),picture,role="tools"}) else p:row(read) end
        local qty=deck.cards[card.id] and deck.cards[card.id].n or 0
        p:row({"−",function() count(card,-1) end},{deck.name,nil,"× "..qty},{"+",function() count(card,1) end})
        p:row({data.saved[card.id] and _("Unfavorite") or _("Favorite"),function()
            if data.saved[card.id] then data.saved[card.id]=nil else data.saved[card.id]=card end
            save();p:refresh()
        end})
    end
    local function decks()
        p:row({_("New deck"),function()
            p:input(_("Deck name"),"",_("Cancel"),_("Save"),function(name)
                deck={name=name,cards={}}
                table.insert(data.decks,1,deck)
                save();change(3)
            end)
        end},{_("Copy list"),function()
            local lines={}
            for _i,c in ipairs(sorted(deck.cards)) do lines[#lines+1]=deck.cards[c.id].n.." "..c.name end
            if #lines>0 then
                require("device/input").setClipboardText(table.concat(lines,"\n"))
                p:message(_("Copied"))
            end
        end})
        for _i,d in ipairs(data.decks) do
            local total=0
            for _id,e in pairs(d.cards) do total=total+e.n end
            p:row({d.name,function() deck=d;change(3) end,string.format(_("%d cards"),total),d==deck})
        end
        if not next(deck.cards) then p:row(_("Add cards from the Cards tab.")) end
        for _i,c in ipairs(sorted(deck.cards)) do p:row({c.name,function() show(c) end,"× "..deck.cards[c.id].n}) end
    end
    function p:render()
        self.pin=1
        self:row({_("Duel"),function() change(1) end,nil,tab==1,role="tabs"},
            {_("Cards"),function() change(2) end,nil,tab==2},
            {_("Decks"),function() change(3) end,nil,tab==3})
        if card then detail()
        elseif tab==1 then
            self:row({game.points[1].."    ·    "..game.points[2],nil,game.names[1].."   /   "..game.names[2],false,42,role="hero"})
            self:row({_("Play 1v1"),play,role="primary"})
            self:row({_("Table help"),function()
                self:view("K-Riftbound",_("Each player faces their own score. Tap left to subtract or right to add. Tap a name to rename it. Tap a field to take or release control. Points are manual. Check the winning point before adding it. Undo also restores field changes."))
            end,_("8 points · 2 battlefields")})
        elseif tab==2 then
            self:row({_("Search Riftcodex"),search,role="primary"})
            if results then
                self:row({_("Show favorites"),function() results=nil;change(2) end})
                if #results==0 then self:row(_("No matches")) end
            elseif not next(data.saved) then self:row(_("Save cards for offline play.")) end
            for _i,c in ipairs(results or sorted(data.saved)) do item(c) end
        else decks() end
    end
    p:show()
    return true
end

return App
