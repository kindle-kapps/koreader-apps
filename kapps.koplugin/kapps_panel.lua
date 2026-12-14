-- Shared, paged e-ink panels. Each app owns its model and actions.
local Device = require("device")
local Screen = Device.screen
local UI = require("ui/uimanager")
local Input = require("ui/widget/container/inputcontainer")
local Geom = require("ui/geometry")
local Range = require("ui/gesturerange")
local Frame = require("ui/widget/container/framecontainer")
local Center = require("ui/widget/container/centercontainer")
local H = require("ui/widget/horizontalgroup")
local V = require("ui/widget/verticalgroup")
local Text = require("ui/widget/textwidget")
local Font = require("ui/font")
local BB = require("ffi/blitbuffer")
local Size = require("ui/size")
local function px(n) return Screen:scaleBySize(n) end
local function rect(w, h) return Geom:new{ x=0, y=0, w=w, h=h } end
local Cell = Input:extend{}
function Cell:init()
    self.ges_events.Tap = { Range:new{ ges="tap", range=function() return self.dimen end } }
end
function Cell:onTap()
    if self.action then self.action() end
    return true
end

local Panel = Input:extend{ version=1.4, covers_fullscreen=true }
function Panel.open(app, title)
    local name = app.name .. "_screen"
    local ok, sui = pcall(require, "infra/sui_core")
    if ok and sui.BarInjection and sui.BarInjection.register then
        if not app.panel_registered then
            sui.BarInjection.register{ id=app.name, widget_name=name, active_action_id="kapps_open", is_pageable=false }
            app.panel_registered = true
        end
    else
        sui = nil
    end
    return Panel:new{ name=name, title=title, sui=sui, page=1 }
end

function Panel:init()
    self.dimen = rect(Screen:getWidth(), Screen:getHeight())
    self.ges_events.Swipe = { Range:new{ ges="swipe", range=self.dimen } }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self.body = Frame:new{ padding=0, margin=0, bordersize=0, background=BB.COLOR_WHITE }
    self[1] = self.body
end

function Panel:row(...)
    self.rows[#self.rows+1] = {...}
end

-- A cell is a string or { label, callback, subtitle, selected, font_size, fraction }.
local function cell(spec, w, h)
    if type(spec) ~= "table" then spec = {spec} end
    local content = V:new{ align="center" }
    local function label(s, size, bold, font)
        local face
        if font then
            local ok, f = pcall(Font.getFace,Font,font,size)
            if ok then face=f end
        end
        content[#content+1] = Text:new{ text=tostring(s):gsub("%s+", " "), max_width=w-px(12),
            face=face or Font:getFace("cfont", size), bold=bold and not face,
            fgcolor=bold and BB.COLOR_BLACK or BB.COLOR_DARK_GRAY }
    end
    local theme = G_reader_settings:readSetting("kapps_style") or {}
    if spec.widget then
        content[1] = spec.widget
    else
        label(spec[1], spec[5] or theme.size or 19, true, spec.font or (not spec[5] and theme.font))
    end
    if spec[3] then label(spec[3], 15, false) end
    if spec[6] then
        content[#content+1] = require("ui/widget/progresswidget"):new{
            width=math.floor(w*0.86), height=px(8), percentage=spec[6] }
    end
    local border = (spec[4] or (theme.contrast and spec[2])) and Size.border.thick or (spec[2] and Size.border.thin or 0)
    return Cell:new{ action=spec[2], dimen=rect(w,h),
        Frame:new{ padding=0, margin=px(2), bordersize=border, radius=theme.square and 0 or Size.radius.button,
            color=(spec[4] or theme.contrast) and BB.COLOR_BLACK or BB.COLOR_DARK_GRAY,
            Center:new{ dimen=rect(w-2*(border+px(2)), h-2*(border+px(2))), content } } }
end

function Panel:build()
    local w = Screen:getWidth()
    local h = self.sui and self.sui.getContentHeight() or Screen:getHeight()
    local inner = w-2*px(16)
    local head, foot = px(65), px(56)
    self.rows = {}
    self:render()
    local count = math.max(1, math.floor((h-head)/px(self.row_height or 72)))
    if #self.rows > count then count = math.max(1, math.floor((h-head-foot)/px(self.row_height or 72))) end
    self.pages = math.max(1, math.ceil(#self.rows/count))
    self.page = math.max(1, math.min(self.page, self.pages))
    local group = V:new{align="left"}
    local function add(cells, height)
        local line = H:new{}
        for i,spec in ipairs(cells) do
            local width = math.floor(inner*i/#cells)-math.floor(inner*(i-1)/#cells)
            line[i] = cell(spec, width, height)
        end
        group[#group+1] = line
    end
    local back = px(64)
    group[1] = H:new{
        cell({ "‹", function() self:onClose() end, nil, false, 30 }, back, head),
        cell({self.title, nil, nil, false, 28}, inner-2*back, head),
        cell({" "}, back, head),
    }
    local first = (self.page-1)*count+1
    local available = h-head-(self.pages > 1 and foot or 0)
    local height = math.min(px(112), math.floor(available/math.max(1,math.min(#self.rows,count))))
    for i=first, math.min(#self.rows, first+count-1) do add(self.rows[i], height) end
    if self.pages > 1 then
        group[#group+1] = require("ui/widget/verticalspan"):new{ width=available-height*(#group-1) }
        add({{"‹", function() self:move(-1) end}, self.page.." / "..self.pages,
            {"›", function() self:move(1) end}}, foot)
    end
    return Frame:new{ width=w, height=h, padding=0, padding_left=px(16), margin=0, bordersize=0,
        background=BB.COLOR_WHITE, group }
end

function Panel:move(step)
    self.page = self.page + step
    self:refresh()
end
function Panel:onSwipe(arg, ges)
    if ges.direction == "west" then self:move(1)
    elseif ges.direction == "east" then self:move(-1) end
    return true
end
function Panel:refresh()
    if self.closed then return end
    self.body:clear()
    self.body[1] = self:build()
    UI:setDirty(self, "ui")
end
function Panel:show()
    self.body[1] = self:build()
    UI:show(self)
end
function Panel:onClose()
    UI:close(self)
    return true
end
function Panel:onCloseWidget()
    self.closed = true
    if self.cleanup then self:cleanup() end
    self.body:clear()
end
function Panel:message(text)
    UI:show(require("ui/widget/infomessage"):new{ text=text })
end
function Panel:view(title, text)
    UI:show(require("ui/widget/textviewer"):new{ title=title, text=text })
end
function Panel:confirm(text, action)
    UI:show(require("ui/widget/confirmbox"):new{ text=text, ok_callback=action })
end
function Panel:input(title, value, cancel, save, action)
    local dialog
    local function close() UI:close(dialog) end
    dialog = require("ui/widget/inputdialog"):new{
        title=title, input=value or "", buttons={{
            { text=cancel, callback=close },
            { text=save, is_enter_default=true, callback=function()
                local s = dialog:getInputText():match("^%s*(.-)%s*$")
                close()
                if s ~= "" then action(s) end
            end },
        }},
    }
    UI:show(dialog)
    dialog:onShowKeyboard()
end
function Panel:busy(text, action, failure)
    local msg = require("ui/widget/infomessage"):new{ text=text }
    UI:show(msg)
    UI:forceRePaint()
    local ok, err = pcall(action)
    UI:close(msg)
    if not ok then
        require("logger").warn("KApps operation failed", err)
        self:message(failure)
    end
    return ok
end
-- Never follow links out of the selected library.
function Panel.walk(root, visit, include_sidecars)
    local lfs = require("libs/libkoreader-lfs")
    local function scan(dir)
        for name in lfs.dir(dir) do
            if name:sub(1,1) ~= "." then
                local path = dir.."/"..name
                local a = lfs.symlinkattributes(path)
                if a and a.mode == "directory" then
                    if include_sidecars or not name:match("%.sdr$") then scan(path) end
                elseif a and a.mode == "file" then
                    visit(path, a.size, name)
                end
            end
        end
    end
    scan(root)
end

Panel.documents = "/mnt/us/documents"
function Panel.books(visit)
    local DocSettings = require("docsettings")
    local registry = require("document/documentregistry")
    Panel.walk(Panel.documents,function(path,size,name)
        if not registry:hasProvider(path) then return end
        local data = {}
        local sidecar = DocSettings:findSidecarFile(path)
        if sidecar then
            -- Read without opening the document or triggering sidecar migration.
            local chunk = loadfile(sidecar,"t",{})
            if chunk then
                local ok, settings = pcall(chunk)
                if ok and type(settings)=="table" then data=settings end
            end
        end
        local props = data.doc_props or {}
        local title = props.title
        if not title or title=="" then title=name:gsub("%.[^.]+$","") end
        visit(path,title,data,props)
    end)
end
return Panel
