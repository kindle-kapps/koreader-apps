local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapptransfer_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapptransfer", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Transfer")
    local server, last, link_dialog
    local function closeLink()
        if link_dialog and UIManager:isWidgetShown(link_dialog) then
            UIManager:close(link_dialog)
        end
        link_dialog = nil
    end
    local function showLink(qr)
        if not server then return end
        local size = require("device").screen:scaleBySize(420)
        if qr then
            link_dialog = require("ui/widget/qrmessage"):new{ text=server.url, width=size, height=size }
        else
            link_dialog = require("ui/widget/textviewer"):new{ title="K-Transfer", text=server.url }
        end
        UIManager:show(link_dialog)
    end
    local function stop()
        closeLink()
        if server then server:close(); server=nil end
        UIManager:unschedule(p.poll)
    end
    p.cleanup = stop
    function p:onSuspend() stop(); self:refresh() end
    function p.poll()
        if not server then return end
        local ok, running, name = pcall(server.poll,server)
        if not ok or not running then stop(); p:refresh(); return end
        if name then
            last = name
            closeLink()
            p:refresh()
        end
        UIManager:scheduleIn(server.client and 0.02 or 0.25,p.poll)
    end
    local function start()
        local html = string.format([[<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<style>body{font:18px system-ui;margin:10vw auto;width:85vw;max-width:32rem}input,button{display:block;font:inherit;max-width:100%%;margin:2em 0}button{background:black;color:white;border:0;border-radius:8px;padding:1em 2em}</style>
<h1>K-Transfer</h1><p>EPUB · PDF · CBZ · TXT · MOBI · AZW3 · FB2 · DJVU<br>128 MiB</p>
<input id="book" type="file"><button id="send">%s</button><output></output>
<script>
const b=document.querySelector('button'),o=document.querySelector('output');
b.onclick=async()=>{const f=document.querySelector('input').files[0];if(!f)return;
b.disabled=true;o.textContent='…';
try{const r=await fetch(location.pathname,{method:'POST',headers:{'X-Filename':encodeURIComponent(f.name)},body:f});
o.textContent=r.ok?'%s':r.status===409?'%s':'%s';}catch(e){o.textContent='%s'}finally{b.disabled=false}}
</script>]],_("Send"),_("Received"),_("File already exists"),_("Upload failed"),_("Upload failed"))
        local ok, value = pcall(function() return require("kapptransfer_server").start(Panel.documents,html) end)
        if not ok then p:message(_("Connect to Wi-Fi and try again.")); return end
        server=value
        p:refresh()
        p.poll()
    end
    function p:render()
        self:row({_("Trusted Wi-Fi only"),nil,_("Unencrypted HTTP · 10 minutes")})
        if server then
            self:row({_("Show QR code"),function() showLink(true) end},
                {_("View address"),function() showLink(false) end})
            self:row({_("Stop receiving"),function() stop(); self:refresh() end})
        else
            self:row({_("Start receiving"),start})
        end
        self:row({"EPUB · PDF · CBZ · TXT",nil,"MOBI · AZW3 · FB2 · DJVU   /   128 MiB"})
        if last then self:row({last,nil,_("Received")}) end
    end
    p:show()
    return true
end

return App
