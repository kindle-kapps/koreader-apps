local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappbackup_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappbackup", is_doc_only = false }

local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local function copy(from,to,size)
    assert(util.makePath(to:match("^(.+)/")))
    local input = assert(io.open(from,"rb"))
    local output = io.open(to,"wb")
    if not output then input:close(); error("Cannot create backup file") end
    local ok,err = pcall(function()
        while true do
            local bytes,reason = input:read(65536)
            if not bytes then assert(not reason); break end
            assert(output:write(bytes))
        end
    end)
    input:close()
    assert(output:close())
    assert(ok,err)
    assert(lfs.attributes(to,"size")==size)
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Backup")
    local storage = require("datastorage")
    local base = storage:getDataDir()
    local root = base.."/backups"
    local function create()
        local name = os.date("%Y-%m-%d_%H-%M-%S")
        local dest = root.."/"..name
        local stage = dest..".partial"
        assert(util.makePath(root))
        assert(not lfs.attributes(dest) and lfs.mkdir(stage))
        local function tree(dir, prefix, accept)
            if not lfs.attributes(dir) then return end
            Panel.walk(dir,function(path,size)
                local relative = path:sub(#dir+2)
                if not accept or accept(relative) then copy(path,stage.."/"..prefix.."/"..relative,size) end
            end,true)
        end
        local out = stage.."/koreader"
        assert(util.makePath(out.."/settings"))
        local settings = assert(io.open(out.."/settings.reader.lua","wb"))
        assert(settings:write("return "..require("dump")(G_reader_settings.data,nil,true)))
        assert(settings:close())
        tree(storage:getDocSettingsDir(),"koreader/docsettings")
        tree(storage:getDocSettingsHashDir(),"koreader/hashdocsettings")
        tree(Panel.documents,"documents",function(s) return s:find("%.sdr/") end)
        tree(base.."/plugins","koreader/plugins",function(s) return s:match("^kapp[%w_]*%.koplugin/") end)
        tree(storage:getSettingsDir(),"koreader/settings",function(s) return s:match("^[^/]+%.lua$") end)
        local file = storage:getSettingsDir().."/statistics.sqlite3"
        if lfs.attributes(file) then
            local db = require("lua-ljsqlite3/init").open(file)
            local ok,err = pcall(function() db:exec("VACUUM INTO '"..out:gsub("'","''").."/settings/statistics.sqlite3'") end)
            db:close()
            assert(ok,err)
        end
        assert(os.rename(stage,dest))
    end
    function p:render()
        self:row({_("Create backup"),function()
            self:confirm(_("Copy saved data and KApps? Settings may contain private information. Books are excluded."),function()
                if self:busy(_("Copying…"),create,_("Copy failed. Check free space and any .partial folders.")) then
                    self.page=1
                    self:refresh()
                    self:message(_("Backup complete. Copy it to your computer."))
                end
            end)
        end})
        self:row({_("Local backups"),nil,"koreader/backups/"})
        local names = {}
        if lfs.attributes(root) then
            for name in lfs.dir(root) do
                if name:match("^%d%d%d%d%-%d%d%-%d%d_%d%d%-%d%d%-%d%d$") then names[#names+1]=name end
            end
        end
        table.sort(names)
        for i=#names,1,-1 do
            local name=names[i]
            self:row({name,function()
                self:view(name,"koreader/backups/"..name.."\n\n".._("To restore, close KOReader and copy the desired folders back from a computer. Keep a copy of the current data first."))
            end})
        end
    end
    p:show()
    return true
end

return App
