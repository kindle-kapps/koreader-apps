local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapptodo_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapptodo", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok or (Panel.version or 0) < 2 then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 2.0 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Todo")
    local items = G_reader_settings:readSetting("kapptodo_items") or {}
    local lists = {"Tasks","Shopping","Habits"}
    local adds = {"Add task","Add item","Add habit"}
    local list, pending = 1,false
    local function save()
        G_reader_settings:saveSetting("kapptodo_items",items)
        p:refresh()
    end
    local function edit(item)
        p:input(_(lists[list]),item and item.text,_("Cancel"),_("Save"),function(s)
            if item then item.text=s else table.insert(items,1,{text=s,list=list}); p.page=1 end
            save()
        end)
    end
    local function isDone(item) return item.done and (item.list~=3 or item.date==os.date("%Y-%m-%d")) end
    function p:render()
        self:tabs({_(lists[1]),_(lists[2]),_(lists[3])},list,function(i) list=i; self.page=1; self:refresh() end)
        self:menu({{text=_("Pending only"),checked=pending,callback=function() pending=not pending; self.page=1; self:refresh() end}})
        self:primary(_(adds[list]),function() edit() end)
        local open,total=0,0
        for _i,item in ipairs(items) do
            if item.list==list then
                total=total+1
                if not isDone(item) then open=open+1 end
            end
        end
        self.subtitle = total>0 and string.format(_("%d of %d done"),total-open,total) or nil
        for _i,item in ipairs(items) do
            local done = isDone(item)
            if item.list==list and (not pending or not done) then
                self:item{title=item.text,check=done and true or false,muted=done,
                    on_tap=function()
                        item.done=not done
                        item.date=os.date("%Y-%m-%d")
                        save()
                    end,
                    on_hold=function()
                        Panel.ui.menu(item.text,{
                            {text=_("Edit"),callback=function() edit(item) end},
                            {text=_("Delete"),callback=function()
                                self:confirm(string.format(_("Delete “%s”?"),item.text),function()
                                    for i,v in ipairs(items) do if v==item then table.remove(items,i) break end end
                                    save()
                                end)
                            end},
                        })
                    end}
            end
        end
        if #self.rows>0 then self:note(_("Tap to check off. Long-press to edit or delete.")) end
        self:empty(pending and total>0 and _("All done here.") or _("Nothing here yet"),self.icon)
    end
    p.icon=self.path and self.path.."/icon.svg"
    p:show()
    return true
end

return App
