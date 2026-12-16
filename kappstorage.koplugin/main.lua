local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappstorage_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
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
    local p = Panel.open(self, "K-Explorer")
    local files, groups, dup = {}, {}, {}
    local tab = 0
    local dir,selection,query = Panel.documents,{},""
    local lfs=require("libs/libkoreader-lfs")
    local function copy(path,target)
        if lfs.symlinkattributes(target) or lfs.symlinkattributes(path,"mode")~="file" then return false end
        local temp=target..".kapps-part"
        if lfs.symlinkattributes(temp) then return false end
        local src=io.open(path,"rb")
        if not src then return false end
        local dest=io.open(temp,"wb")
        if not dest then src:close(); return false end
        local good=true
        while true do
            local chunk,reason=src:read(65536)
            if not chunk then good=not reason; break end
            if not dest:write(chunk) then good=false; break end
        end
        src:close()
        if dest:close() and good and not lfs.symlinkattributes(target) and os.rename(temp,target) then return true end
        os.remove(temp)
        return false
    end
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
    local function go(path)
        dir,query,p.page=path,"",1
        p:refresh()
    end
    local function browse()
        local count=0
        for path in pairs(selection) do count=count+1 end
        p:row({dir:match("[^/]+$"),function()
            if dir~=Panel.documents then go(dir:match("^(.+)/")) end
        end,_("Parent folder")},{_("New folder"),function()
            p:input(_("New folder"),"",_("Cancel"),_("Create"),function(name)
                if name:find('[/\\%c:*?"<>|]') or name:match("^%.") or name:match("%.sdr$") or not lfs.mkdir(dir.."/"..name) then
                    p:message(_("Cannot create folder"))
                else p:refresh() end
            end)
        end},{query=="" and _("Search") or _("Clear filter"),function()
            if query~="" then query=""; p:refresh(); return end
            p:input(_("Search"),"",_("Cancel"),_("Search"),function(s) query=s:lower(); p:refresh() end)
        end})
        if count>0 then
            p:row({string.format(_("Copy here (%d)"),count),function()
                p:confirm(string.format(_("Copy selected files to %s? Existing files will be skipped."),dir),function()
                    local n=0
                    if p:busy(_("Copying…"),function()
                        for path,name in pairs(selection) do
                            if copy(path,dir.."/"..name) then n=n+1;selection[path]=nil end
                        end
                        scan()
                    end,_("Copy failed")) then
                        p:refresh()
                        p:message(string.format(_("Copied: %d · skipped: %d"),n,count-n))
                    end
                end)
            end},{_("Deselect"),function() selection={};p:refresh() end})
        end
        local folders,docs={},{}
        for name in lfs.dir(dir) do
            if not name:match("^%.") and not name:match("%.sdr$") and name:lower():find(query,1,true) then
                local mode=lfs.symlinkattributes(dir.."/"..name,"mode")
                if mode=="directory" then folders[#folders+1]=name elseif mode=="file" then docs[#docs+1]=name end
            end
        end
        table.sort(folders);table.sort(docs)
        for _i,name in ipairs(folders) do p:row({name.."  ›",function() go(dir.."/"..name) end}) end
        for _i,name in ipairs(docs) do
            local path=dir.."/"..name
            p:row({name,function()
                if not require("document/documentregistry"):hasProvider(path) then p:view(name,path);return end
                p:confirm(string.format(_("Open %s?"),name),function()
                    p:onClose()
                    UIManager:nextTick(function()
                        local reader=require("apps/reader/readerui")
                        if reader.instance then reader.instance:switchDocument(path) else reader:showReader(path) end
                    end)
                end)
            end,fmt(lfs.attributes(path,"size") or 0)},{selection[path] and _("Selected") or _("Select"),function()
                if selection[path] then selection[path]=nil else selection[path]=name end
                p:refresh()
            end,nil,selection[path]~=nil})
        end
    end
    function p:render()
        local usage = require("util").diskUsage(Panel.documents)
        if usage.available and usage.total>0 then
            self:row({string.format(_("%s free of %s"),fmt(usage.available),fmt(usage.total)),nil,nil,false,20,usage.used/usage.total})
        end
        self:row({_("Files"),function() select(0) end,nil,tab==0},{_("Formats"),function() select(1) end,nil,tab==1},
            {_("Largest"),function() select(2) end,nil,tab==2},
            {_("Duplicates"),function() select(3) end,nil,tab==3})
        if tab==0 then browse()
        elseif tab==1 then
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
