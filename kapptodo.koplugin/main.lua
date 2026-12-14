local Widget = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local ES = require("kapptodo_es")
local function isSpanish()
    local lang = G_reader_settings:readSetting("kapps_language")
    if lang ~= "es" and lang ~= "en" then lang = G_reader_settings:readSetting("language") or "en" end
    return lang:sub(1, 2) == "es"
end
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local App = Widget:extend{ name = "kapptodo", is_doc_only = false }

function App:onKAppLaunch()
    local ok, Panel = pcall(require, "kapps_panel")
    if not ok then
        UIManager:show(require("ui/widget/infomessage"):new{ text = _("Update Apps to version 1.3 and restart KOReader.") })
        return true
    end
    local p = Panel.open(self, "K-Todo")
    local items = G_reader_settings:readSetting("kapptodo_items") or {}
    local lists = {_("Tasks"),_("Shopping"),_("Habits")}
    local list, pending = 1,false
    local function save()
        G_reader_settings:saveSetting("kapptodo_items",items)
        p:refresh()
    end
    local function edit(item)
        p:input(lists[list],item and item.text,_("Cancel"),_("Save"),function(s)
            if item then item.text=s else table.insert(items,1,{text=s,list=list}); p.page=1 end
            save()
        end)
    end
    function p:render()
        local buttons = {}
        for i,label in ipairs(lists) do
            buttons[i]={label,function() list=i; self.page=1; self:refresh() end,nil,list==i}
        end
        self:row(unpack(buttons))
        self:row({_("Add"),function() edit() end},
            {pending and _("Show all") or _("Pending only"),function() pending=not pending; self:refresh() end})
        for i,item in ipairs(items) do
            local done = item.done and (list~=3 or item.date==os.date("%Y-%m-%d"))
            if item.list==list and (not pending or not done) then
                self:row({item.text,function() edit(item) end,done and _("Done") or _("Edit")},
                    {done and _("Undo") or _("Complete"),function()
                        item.done=not done
                        item.date=os.date("%Y-%m-%d")
                        save()
                    end,nil,done},
                    {_("Delete"),function()
                        self:confirm(string.format(_("Delete “%s”?"),item.text),function() table.remove(items,i); save() end)
                    end})
            end
        end
        if #self.rows==2 then self:row(_("Nothing here yet")) end
    end
    p:show()
    return true
end

return App
