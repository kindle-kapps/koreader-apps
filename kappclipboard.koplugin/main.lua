local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappclipboard_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappclipboard", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or not Panel.version then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.4 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Clipboard")
    local input=require("device").input or require("device/input")
    local saved=G_reader_settings:readSetting("kappclipboard_saved") or {}
    local dir=require("datastorage"):getSettingsDir().."/"
    local function set(s) input.setClipboardText(s); p:refresh() end
    local function save() G_reader_settings:saveSetting("kappclipboard_saved",saved); p:refresh() end
    local function receive()
        local path=dir.."kapps-in.txt"
        local f=io.open(path,"rb")
        if not f then return p:message(_("Send text with the PC companion first.")) end
        local s=f:read(32769) or ""
        f:close()
        if #s>32768 or s:find("%z") then return p:message(_("Use plain text up to 32 KiB.")) end
        set(s)
        os.remove(path)
    end
    function p:render()
        local s=input.getClipboardText() or ""
        self:row({s~="" and s or _("Empty clipboard"),function() self:view("K-Clipboard",s) end,_("KOReader clipboard")})
        self:row({_("Edit"),function() self:input(_("Edit"),s,_("Cancel"),_("Save"),set) end},
            {_("Pin"),function()
                if #s>32768 then return self:message(_("Use plain text up to 32 KiB.")) end
                if s=="" then return end
                for _i,v in ipairs(saved) do if v==s then return end end
                table.insert(saved,1,s); save()
            end},{_("Clear"),function() set("") end})
        self:row({_("From PC"),receive},{_("To PC"),function()
            if s=="" or #s>32768 then return self:message(_("Use plain text up to 32 KiB.")) end
            local file=dir.."kapps-out.txt"
            local f=io.open(file..".tmp","wb")
            if not f then return self:message(_("Write failed")) end
            local ok=f:write(s)
            if f:close() and ok and os.rename(file..".tmp",file) then
                self:message(_("Ready for the PC companion. The text stays on disk until collected or cleared."))
            else self:message(_("Write failed")) end
        end},{"QR",function()
            if #s<1 or #s>512 then return self:message(_("QR limit: 512 bytes")) end
            local size=require("device").screen:scaleBySize(450)
            UIManager:show(require("ui/widget/qrmessage"):new{text=s,width=size,height=size})
        end})
        self:row({_("Clear exchange files"),function()
            os.remove(dir.."kapps-in.txt"); os.remove(dir.."kapps-out.txt"); os.remove(dir.."kapps-out.txt.tmp")
            self:refresh()
        end})
        for i,v in ipairs(saved) do
            self:row({v,function() set(v); self.page=1; self:refresh() end,_("Copy")},
                {_("Unpin"),function() table.remove(saved,i); save() end})
        end
    end
    p:show()
    return true
end

return App
