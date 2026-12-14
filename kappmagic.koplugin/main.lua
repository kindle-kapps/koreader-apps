local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappmagic_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappmagic", is_doc_only = false }

local function fetch(url)
    local su=require("socketutil")
    local http=require("socket.http")
    local chunks={}
    local request={url=url,headers={["User-Agent"]="KApps-Magic/1.0 (KOReader)",Accept="application/json,image/jpeg"},
        sink=require("ltn12").sink.table(chunks)}
    su:set_timeout(8,20)
    local ok,result,status=pcall(http.request,request)
    su:reset_timeout()
    assert(ok and result and status==200)
    return table.concat(chunks)
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Magic")
    local data=G_reader_settings:readSetting("kappmagic_data") or {decks={{name=_("My deck"),cards={}}},favorites={},players=2,life={20,20,20,20},damage={}}
    local tab,card,deck,player=1,nil,data.decks[1],1
    local function save() G_reader_settings:saveSetting("kappmagic_data",data);p:refresh() end
    local function switch(n) tab=n;p.page=1;p:refresh() end
    local function search()
        p:input(_("Card name · Scryfall"),"",_("Cancel"),_("Search"),function(name)
            if p:busy(_("Searching…"),function()
                local body=fetch("https://api.scryfall.com/cards/named?fuzzy="..require("socket.url").escape(name))
                local c=require("json").decode(body)
                assert(c and c.id and c.name)
                local text,images={},{}
                for _i,face in ipairs(c.card_faces or {c}) do
                    text[#text+1]=table.concat({face.name,face.mana_cost or "",face.type_line or "",face.oracle_text or "",
                        face.power and face.power.."/"..face.toughness or face.loyalty or ""},"\n")
                    if face.image_uris then images[#images+1]=face.image_uris.normal end
                end
                if c.image_uris and #images==0 then images[1]=c.image_uris.normal end
                local prices=c.prices or {}
                -- KOReader's JSON decoder represents null with a sentinel.
                for k,v in pairs(prices) do if type(v)~="string" then prices[k]=nil end end
                card={id=c.id,name=c.name,text=table.concat(text,"\n\n"),images=images,
                    price=(prices.eur or "—").." EUR · "..(prices.usd or "—").." USD",date=os.date("%Y-%m-%d"),edition=c.set_name}
            end,_("No unique match or network unavailable.")) then switch(1) end
        end)
    end
    local function picture(url)
        local image
        if p:busy(_("Loading image…"),function()
            assert(url:match("^https://cards%.scryfall%.io/"))
            local bytes=fetch(url)
            image=assert(require("ui/renderimage"):renderImageData(bytes,#bytes,false))
        end,_("Image unavailable")) then
            UIManager:show(require("ui/widget/imageviewer"):new{image=image,image_disposable=true,title_text=card.name})
        end
    end
    local function show(c) card=c;switch(1) end
    local function adjust(i,n) data.life[i]=data.life[i]+n;save() end
    function p:render()
        local buttons={}
        for i,label in ipairs({_("Cards"),_("Decks"),_("Game")}) do
            buttons[i]={label,function() switch(i) end,nil,i==tab}
        end
        self:row(unpack(buttons))
        if tab==1 then
            self:row({_("Search Scryfall"),search})
            if card then
                self:row({card.name,function() self:view(card.name,card.text.."\n\n"..card.edition) end,card.price.." · "..card.date})
                local images={}
                for i,url in ipairs(card.images) do images[i]={string.format(_("Image %d"),i),function() picture(url) end} end
                if #images>0 then self:row(unpack(images)) end
                self:row({data.favorites[card.id] and _("Unfavorite") or _("Favorite"),function()
                    if data.favorites[card.id] then data.favorites[card.id]=nil else data.favorites[card.id]=card end
                    save()
                end},{_("Add one"),function()
                    local item=deck.cards[card.id] or {card=card,n=0}
                    item.n=item.n+1; deck.cards[card.id]=item;save()
                end,deck.name.." · "..(deck.cards[card.id] and deck.cards[card.id].n or 0)})
            end
            self:row(_("Offline favorites"))
            for _id,c in pairs(data.favorites) do self:row({c.name,function() show(c) end,c.edition}) end
        elseif tab==2 then
            self:row({_("New deck"),function()
                self:input(_("Deck name"),"",_("Cancel"),_("Save"),function(name)
                    deck={name=name,cards={}};table.insert(data.decks,1,deck);save()
                end)
            end},{_("Copy list"),function()
                local lines={}
                for _id,item in pairs(deck.cards) do lines[#lines+1]=item.n.." "..item.card.name end
                table.sort(lines);require("device/input").setClipboardText(table.concat(lines,"\n"));self:message(_("Copied"))
            end})
            for _i,d in ipairs(data.decks) do
                local count=0
                for _id,item in pairs(d.cards) do count=count+item.n end
                self:row({d.name,function() deck=d;self:refresh() end,tostring(count),d==deck})
            end
            for id,item in pairs(deck.cards) do
                self:row({item.card.name,function() show(item.card) end,"× "..item.n},{"−",function()
                    item.n=item.n-1;if item.n==0 then deck.cards[id]=nil end;save()
                end},{"+",function() item.n=item.n+1;save() end})
            end
        else
            self:row({string.format(_("Players: %d"),data.players),function() data.players=data.players==4 and 2 or data.players+1; player=1; save() end},
                {_("Reset"),function() self:confirm(_("Reset life and commander damage?"),function()
                    local n=data.players>2 and 40 or 20;data.life={n,n,n,n};data.damage={};save()
                end) end})
            for i=1,data.players do
                self:row({"−",function() adjust(i,-1) end},{tostring(data.life[i]),function() player=i; self:refresh() end,
                    "P"..i,player==i,27},{"+",function() adjust(i,1) end})
            end
            self:row({"D6",function() self:message(tostring(math.random(6))) end},{"D20",function() self:message(tostring(math.random(20))) end},
                {_("Coin"),function() self:message(math.random(2)==1 and _("Heads") or _("Tails")) end})
            self:row(string.format(_("Commander damage to P%d"),player))
            for i=1,data.players do
                if i~=player then
                    local key=i.."-"..player
                    local n=data.damage[key] or 0
                    self:row({"−",function() if n>0 then data.damage[key]=n-1;adjust(player,1) end end},
                        "P"..i.." · "..n,{"+",function() data.damage[key]=n+1;adjust(player,-1) end})
                end
            end
        end
    end
    p:show()
    return true
end

return App
