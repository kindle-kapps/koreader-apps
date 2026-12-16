local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapplogs_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapplogs", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Logs")
    local lines,query,mode={},"",1
    local function read()
        lines={}
        local f=io.open(require("datastorage"):getDataDir().."/crash.log","rb")
        if not f then return end
        local size=f:seek("end")
        f:seek("set",math.max(0,size-131072))
        if size>131072 then f:read("*l") end
        for line in f:lines() do
            if line:find("%S") then lines[#lines+1]=line:gsub("%z","") end
        end
        f:close()
    end
    read()
    function p:render()
        local matches={}
        for i=#lines,1,-1 do
            local s=lines[i]:lower()
            local err=s:find("error") or s:find("traceback") or s:find("failed") or s:find("fatal")
            if (mode==1 or (mode==2 and s:find("warn")) or (mode==3 and err)) and s:find(query,1,true) then
                matches[#matches+1]=i
            end
        end
        local tabs={}
        for i,label in ipairs({_("All"),_("Warnings"),_("Errors")}) do
            tabs[i]={label,function() mode=i; self.page=1; self:refresh() end,nil,i==mode}
        end
        self:row(unpack(tabs))
        self:row({query=="" and _("Search") or _("Clear filter"),function()
            if query~="" then query=""; self:refresh(); return end
            self:input(_("Search"),"",_("Cancel"),_("Search"),function(s) query=s:lower(); self:refresh() end)
        end},{_("Reload"),function() read(); self:refresh() end},{_("Export"),function()
            self:confirm(_("Save matching entries in documents? They may contain private data."),function()
                local path=Panel.documents..os.date("/KOReader-%Y%m%d-%H%M%S.txt")
                if require("libs/libkoreader-lfs").symlinkattributes(path) then return self:message(_("File exists")) end
                local f=io.open(path,"wb")
                if not f then return self:message(_("Export failed")) end
                local ok=true
                for n=#matches,1,-1 do if not f:write(lines[matches[n]],"\n") then ok=false; break end end
                self:message(f:close() and ok and path or _("Export failed"))
            end)
        end})
        self:row(string.format(_("Matches: %d · last 128 KiB"),#matches))
        for _n,i in ipairs(matches) do
            self:row({lines[i]:gsub("^%d%d/%d%d/%d%d%-%d%d:%d%d:%d%d%s*",""),function()
                self:view("K-Logs",table.concat(lines,"\n",math.max(1,i-3),math.min(#lines,i+12)))
            end,lines[i]:match("^%d%d/%d%d/%d%d%-%d%d:%d%d:%d%d")})
        end
    end
    p:show()
    return true
end

return App
