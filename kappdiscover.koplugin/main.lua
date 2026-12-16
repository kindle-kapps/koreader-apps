local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappdiscover_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappdiscover", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update K-Apps and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Discover")

    local escape = require("socket.url").escape
    local function fetch(url)
        local su = require("socketutil")
        local chunks, total = {}, 0
        local request = {
            url=url, redirect=false,
            headers={["User-Agent"]="KApps/1.0 (https://github.com/kindle-kapps/koreader-apps)", Accept="application/json"},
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
        return require("json").decode(table.concat(chunks))
    end
    local function lookup(fn)
        return p:busy(_("Loading…"),fn,_("Could not load data. Check Wi-Fi and try again."))
    end

    local key="kappdiscover_wishlist"
    local saved=G_reader_settings:readSetting(key) or {}
    local results,book,query
    local wishlist=false
    local function refresh()
        p.page=1
        p:refresh()
    end
    local function search(field,value)
        local list={}
        if lookup(function()
            local url="https://openlibrary.org/search.json?limit=16&fields=key,title,author_name,first_publish_year,ratings_average&lang="
                ..(isSpanish() and "es" or "en").."&"..field.."="..escape(value)
            for _i,d in ipairs(fetch(url).docs) do
                local id=type(d.key)=="string" and d.key:match("(OL%d+W)$")
                if id and type(d.title)=="string" then
                    local author=type(d.author_name)=="table" and d.author_name[1]
                    local line=type(author)=="string" and author or ""
                    if tonumber(d.first_publish_year) then line=line.."  ·  "..d.first_publish_year end
                    if tonumber(d.ratings_average) then line=line..string.format("  ·  ★ %.1f",d.ratings_average) end
                    list[#list+1]=saved[id] or {id=id,title=d.title,line=line,author=author}
                end
            end
        end) then
            results,query,book,wishlist=list,value,nil,false
            refresh()
        end
    end
    local function find()
        p:input(_("Title, author or ISBN"),"",_("Cancel"),_("Search"),function(q) search("q",q) end)
    end
    local function summary()
        if not book.summary and not lookup(function()
            local d=fetch("https://openlibrary.org/works/"..book.id..".json").description
            if type(d)=="table" then d=d.value end
            book.summary=type(d)=="string" and d or _("No summary available.")
            if saved[book.id] then G_reader_settings:saveSetting(key,saved) end
        end) then return end
        p:view(book.title,book.line.."\n\n"..book.summary.."\n\nhttps://openlibrary.org/works/"..book.id)
    end
    function p:render()
        if book then
            self.pin=0
            self:row({_("‹ Results"),function() book=nil; self:refresh() end})
            self:row({book.title,nil,book.line,false,24,role="hero"})
            self:row({_("Read summary"),summary,role="primary"})
            self:row({saved[book.id] and _("Remove from wishlist") or _("Add to wishlist"),function()
                if saved[book.id] then saved[book.id]=nil else saved[book.id]=book end
                G_reader_settings:saveSetting(key,saved)
                self:refresh()
            end})
            if book.author then self:row({_("More by this author"),function() search("author",book.author) end,book.author}) end
            return
        end
        self.pin=1
        self:row({_("Explore"),function() wishlist=false;refresh() end,nil,not wishlist,role="tabs"},
            {_("Wishlist"),function() wishlist=true;refresh() end,nil,wishlist})
        local list=results
        if wishlist then
            list={}
            for _id,b in pairs(saved) do list[#list+1]=b end
            table.sort(list,function(a,b) return a.title<b.title end)
        else
            self:row({_("Search Open Library"),find,role="primary"})
            if not list then
                self:row({_("Explore by genre"),role="section"})
                for _i,g in ipairs({{_("Fantasy"),"fantasy"},{_("Science fiction"),"science fiction"},
                    {_("Mystery"),"mystery"},{_("History"),"history"}}) do
                    self:row({g[1],function() search("subject",g[2]) end})
                end
                return
            end
            self:row({query,function() results=nil;refresh() end,_("Back to genres")})
        end
        if #list==0 then self:row(wishlist and _("Your wishlist is empty.") or _("No matches")) end
        for _i,b in ipairs(list) do self:row({b.title,function() book=b;self:refresh() end,b.line}) end
    end
    p:show()
    return true
end

return App
