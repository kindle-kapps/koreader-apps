local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kappclipboard_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kappclipboard", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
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
    local function send(s)
        if s=="" or #s>32768 then return p:message(_("Use plain text up to 32 KiB.")) end
        local file=dir.."kapps-out.txt"
        local f=io.open(file..".tmp","wb")
        if not f then return p:message(_("Write failed")) end
        local ok=f:write(s)
        if f:close() and ok and os.rename(file..".tmp",file) then
            p:message(_("Ready for the PC companion. The text stays on disk until collected or cleared."))
        else p:message(_("Write failed")) end
    end
    local function qr(s)
        if #s<1 or #s>512 then return p:message(_("QR limit: 512 bytes")) end
        local size=require("device").screen:scaleBySize(450)
        UIManager:show(require("ui/widget/qrmessage"):new{text=s,width=size,height=size})
    end
    local function pin(s)
        if #s>32768 then return p:message(_("Use plain text up to 32 KiB.")) end
        if s=="" then return end
        for _i,v in ipairs(saved) do if v==s then return end end
        table.insert(saved,1,s); save()
    end
    function p:render()
        local s=input.getClipboardText() or ""
        self:menu({
            {text=_("Edit"),callback=function() self:input(_("Edit"),s,_("Cancel"),_("Save"),set) end},
            {text=_("Clear"),callback=function() set("") end},
            {text=_("From PC"),callback=receive},
            {text=_("To PC"),callback=function() send(s) end},
            {text=_("Show as QR"),callback=function() qr(s) end},
            {text=_("Clear exchange files"),callback=function()
                os.remove(dir.."kapps-in.txt"); os.remove(dir.."kapps-out.txt"); os.remove(dir.."kapps-out.txt.tmp")
                self:refresh()
            end},
        })
        self:hero{label=_("KOReader clipboard"),value=s~="" and s or _("Empty clipboard"),value_size=20,
            on_tap=function() self:view("K-Clipboard",s) end}
        if s~="" then self:primary(_("Pin"),function() pin(s) end) end
        if #saved>0 then self:section(_("Pinned")) end
        for i,v in ipairs(saved) do
            self:item{title=v,subtitle=v==s and _("In the clipboard") or _("Tap to copy"),chevron=false,
                on_tap=function() set(v); self.page=1; self:refresh() end,
                on_hold=function() Panel.ui.menu(_("Pinned text"),{{text=_("Unpin"),callback=function() table.remove(saved,i); save() end}}) end}
        end
        if #saved>0 then self:note(_("Long-press a pinned text to unpin it.")) end
    end
    p:show()
    return true
end

return App
