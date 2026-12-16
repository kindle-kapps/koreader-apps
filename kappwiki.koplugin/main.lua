local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappwiki_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappwiki", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update K-Apps and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Wiki")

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

    local key="kappwiki_articles"
    local saved=G_reader_settings:readSetting(key) or {}
    local dir=require("datastorage"):getSettingsDir().."/"
    local lang=isSpanish() and "es" or "en"
    local offline,results,article,text=false
    local function path(a)
        assert((a.lang=="en" or a.lang=="es") and tostring(a.id):match("^%d+$"))
        return dir.."kappwiki-"..a.lang.."-"..a.id..".txt"
    end
    local function api(params)
        local data=fetch("https://"..lang..".wikipedia.org/w/api.php?action=query&format=json&formatversion=2&"..params)
        return assert(data.query)
    end
    local function search()
        p:input("Wikipedia · "..lang:upper(),"",_("Cancel"),_("Search"),function(q)
            local list={}
            if lookup(function()
                for _i,a in ipairs(api("list=search&srlimit=12&srprop=wordcount&srsearch="..escape(q)).search) do
                    list[#list+1]={id=assert(tonumber(a.pageid)),title=a.title,lang=lang,words=a.wordcount}
                end
            end) then results=list;p.page=1;p:refresh() end
        end)
    end
    local function read() p:view(article.title,text) end
    local function open(a)
        local content
        local f=io.open(path(a),"rb")
        if f then content=f:read("*a"); f:close() end
        if not content then
            if offline then return p:message(_("File missing. Search again to download.")) end
            if not lookup(function()
                local page=api("prop=extracts&explaintext=1&exsectionformat=plain&pageids="..a.id).pages[1]
                assert(type(page.extract)=="string" and #page.extract>0)
                content=page.extract.."\n\nWikipedia · CC BY-SA 4.0\nhttps://"..a.lang..".wikipedia.org/?curid="..a.id
                    .."\nhttps://"..a.lang..".wikipedia.org/w/index.php?curid="..a.id.."&action=history"
            end) then return end
        end
        article,text=a,content
        p:refresh()
        read()
    end
    local function toggle()
        local file=path(article)
        local id=article.lang..article.id
        if saved[id] then
            local ok,err,code=os.remove(file)
            if not ok and code~=2 then return p:message(_("Cannot remove file")) end
            saved[id]=nil
            article,text=nil,nil
        else
            local tmp=file..".part"
            local f=io.open(tmp,"wb")
            local written=f and f:write(text)
            local closed=f and f:close()
            if not written or not closed or not os.rename(tmp,file) then
                os.remove(tmp)
                return p:message(_("Cannot save file"))
            end
            saved[id]=article
        end
        G_reader_settings:saveSetting(key,saved)
        p:refresh()
    end
    function p:render()
        if article then
            self.pin=0
            self:row({_("‹ Back"),function() article,text=nil,nil;self:refresh() end})
            self:row({article.title,nil,"Wikipedia · "..article.lang:upper(),false,24,role="hero"})
            self:row({_("Read article"),read,role="primary"})
            if saved[article.lang..article.id] then
                self:row({_("Delete offline copy"),function() self:confirm(_("Delete offline copy?"),toggle) end})
            else self:row({_("Save offline"),toggle}) end
            return
        end
        self.pin=1
        self:row({_("Search"),function() offline=false;self.page=1;self:refresh() end,nil,not offline,role="tabs"},
            {_("Offline"),function() offline=true;self.page=1;self:refresh() end,nil,offline})
        local list=results
        if offline then
            list={}
            for _id,a in pairs(saved) do list[#list+1]=a end
            table.sort(list,function(a,b) return a.title<b.title end)
        else
            self:row({_("Search Wikipedia"),search,role="primary"})
            self:row({lang=="es" and _("Spanish") or _("English"),function()
                lang=lang=="es" and "en" or "es"; results=nil; self:refresh()
            end,_("Article language")})
        end
        if not list then return end
        if #list==0 then self:row(offline and _("No saved articles") or _("No matches")) end
        for _i,a in ipairs(list) do
            self:row({a.title,function() open(a) end,a.lang:upper().." · "..string.format(_("%d words"),a.words or 0)})
        end
    end
    p:show()
    return true
end

return App
