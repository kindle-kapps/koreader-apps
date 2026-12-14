local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappstorage_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappstorage", is_doc_only = false }

local function fmt(n)
    if n>=1073741824 then return string.format("%.2f GiB",n/1073741824) end
    if n>=1048576 then return string.format("%.1f MiB",n/1048576) end
    return string.format("%.1f KiB",n/1024)
end
local function hash(path)
    local update = require("ffi/sha2").sha256()
    local f = assert(io.open(path,"rb"))
    while true do
        local chunk, err = f:read(65536)
        if not chunk then f:close(); assert(not err); break end
        update(chunk)
    end
    return update()
end

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Storage")
    local files, groups, dup = {}, {}, {}
    local tab = 1
    local function scan()
        files, groups, dup = {}, {}, {}
        Panel.walk(Panel.documents,function(path,size,name)
            local ext = (name:match("%.([%w]+)$") or "—"):upper()
            groups[ext] = (groups[ext] or 0)+size
            files[#files+1] = {path=path,size=size,name=name}
        end)
        table.sort(files,function(a,b) return a.size>b.size end)
    end
    local function select(n)
        if n==3 and not p:busy(_("Comparing files…"),function()
            dup = {}
            local hashes = {}
            for i,f in ipairs(files) do
                local prev, nextfile = files[i-1], files[i+1]
                if f.size>0 and ((prev and f.size==prev.size) or (nextfile and f.size==nextfile.size)) then
                    local digest = hash(f.path)
                    if hashes[digest] then dup[#dup+1] = {f,hashes[digest]} else hashes[digest]=f end
                end
            end
        end,_("Could not compare files")) then return end
        tab, p.page = n, 1
        p:refresh()
    end
    p:busy(_("Reading documents…"),scan,_("Could not scan documents"))
    function p:render()
        local usage = require("util").diskUsage(Panel.documents)
        if usage.available and usage.total>0 then
            self:row({string.format(_("%s free of %s"),fmt(usage.available),fmt(usage.total)),nil,nil,false,20,usage.used/usage.total})
        end
        self:row({_("Formats"),function() select(1) end,nil,tab==1},
            {_("Largest"),function() select(2) end,nil,tab==2},
            {_("Duplicates"),function() select(3) end,nil,tab==3})
        if tab==1 then
            local keys={}
            for ext in pairs(groups) do keys[#keys+1]=ext end
            table.sort(keys,function(a,b) return groups[a]>groups[b] end)
            for _i,ext in ipairs(keys) do
                self:row({ext.."    "..fmt(groups[ext]),nil,nil,false,18,groups[ext]/math.max(1,groups[keys[1]])})
            end
        elseif tab==2 then
            for _i,f in ipairs(files) do
                self:row({f.name,function() self:view(f.name,f.path) end,fmt(f.size)})
            end
        else
            if #dup==0 then self:row(_("No identical copies")) end
            for _i,pair in ipairs(dup) do
                self:row({pair[1].name,function() self:view(_("Duplicates"),pair[1].path.."\n\n"..pair[2].path) end,fmt(pair[1].size)})
            end
        end
    end
    p:show()
    return true
end

return App
