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
local UIK = require("kapps_ui")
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

local Panel = Input:extend{ version=2.0, covers_fullscreen=true }
Panel.ui = UIK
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
    if Device:hasKeys() then self.key_events.GoBack = { { Device.input.group.Back } } end
    self.body = Frame:new{ padding=0, margin=0, bordersize=0, background=BB.COLOR_WHITE }
    self[1] = self.body
end

-- ── Content API, called from render() ──────────────────────────────────────
-- Legacy grid line: each cell is a string or { label, callback, subtitle, selected, font_size, fraction }.
function Panel:row(...)
    self.rows[#self.rows+1] = { kind="cells", cells={...} }
end
-- Mobile list row, see kapps_ui.row: { title, subtitle, icon, value, check, on_tap, on_hold, ... }
function Panel:item(spec) self.rows[#self.rows+1] = { kind="item", spec=spec } end
function Panel:section(text) self.rows[#self.rows+1] = { kind="section", text=text } end
function Panel:hero(spec) self.rows[#self.rows+1] = { kind="hero", spec=spec } end
function Panel:stats(list, columns) self.rows[#self.rows+1] = { kind="stats", list=list, columns=columns } end
function Panel:note(text) self.rows[#self.rows+1] = { kind="note", text=text } end
function Panel:button(text, callback, style) self.rows[#self.rows+1] = { kind="button", text=text, callback=callback, style=style } end
-- Any widget: build(width) must return a fresh widget.
function Panel:widget(build) self.rows[#self.rows+1] = { kind="widget", build=build } end
function Panel:empty(text, icon, button) self.empty_state = { text=text, icon=icon, button=button } end
-- Segmented control shown under the header on every page.
function Panel:tabs(labels, selected, on_select) self.top = { labels=labels, selected=selected, on_select=on_select } end
-- The single primary action, pinned to the bottom of the screen.
function Panel:primary(text, callback) self.bottom = { text=text, callback=callback } end
-- Header: one action icon and the ⋯ menu. items: see kapps_ui.menu.
function Panel:action(icon, callback, glyph) self.head_action = { icon=icon, callback=callback, glyph=glyph } end
function Panel:menu(items) self.menu_items = items end
-- Sub-views: the header's back arrow (and the Back key) call fn instead of closing.
function Panel:back(fn) self.on_back = fn end

-- Legacy cell, restyled: tappable cells are soft gray pills, the selected one black.
local function cell(spec, w, h)
    if type(spec) ~= "table" then spec = {spec} end
    local theme = UIK.theme()
    local selected = spec[4]
    local action = spec[2]
    local fg = selected and BB.COLOR_WHITE or BB.COLOR_BLACK
    local content = V:new{ align="center" }
    local function label(s, size, bold, font)
        local face
        if font then
            local ok, f = pcall(Font.getFace,Font,font,size)
            if ok then face=f end
        end
        content[#content+1] = Text:new{ text=tostring(s):gsub("%s+", " "), max_width=w-px(16),
            face=face or Font:getFace("cfont", size), bold=bold and not face,
            fgcolor=bold and fg or (selected and BB.COLOR_WHITE or UIK.muted()) }
    end
    if spec.widget then
        content[1] = spec.widget
    else
        label(spec[1], spec[5] or theme.size or 18, true, spec.font or (not spec[5] and theme.font))
    end
    if spec[3] then label(spec[3], 14, false) end
    if spec[6] then
        content[#content+1] = require("ui/widget/verticalspan"):new{ width=px(6) }
        content[#content+1] = UIK.progress(math.floor(w*0.8), spec[6])
    end
    local m = px(3)
    local border = theme.contrast and action and Size.border.thin or 0
    return Cell:new{ action=action, dimen=rect(w,h), Center:new{ dimen=rect(w,h),
        Frame:new{ padding=0, margin=0, bordersize=border, radius=UIK.radius(px(12)), color=BB.COLOR_BLACK,
            background=selected and BB.COLOR_BLACK or (action and UIK.FILL or nil),
            Center:new{ dimen=rect(w-2*(border+m), h-2*(border+m)), content } } } }
end

function Panel:buildItem(item, w, legacy_h)
    local k = item.kind
    if k == "cells" then
        local line = H:new{}
        for i,spec in ipairs(item.cells) do
            local width = math.floor(w*i/#item.cells)-math.floor(w*(i-1)/#item.cells)
            line[i] = cell(spec, width, legacy_h)
        end
        return line
    elseif k == "item" then return UIK.row(item.spec, w)
    elseif k == "section" then return UIK.section(item.text, w)
    elseif k == "hero" then return V:new{ UIK.hero(item.spec, w), UIK.vspace(px(12)) }
    elseif k == "stats" then return V:new{ UIK.stats(item.list, w, item.columns), UIK.vspace(px(12)) }
    elseif k == "note" then return V:new{ UIK.vspace(px(8)), UIK.paragraph(item.text, 15, w, UIK.muted()), UIK.vspace(px(8)) }
    elseif k == "button" then
        return V:new{ UIK.vspace(px(8)), UIK.button(item.text, w, item.callback, item.style or "secondary"), UIK.vspace(px(8)) }
    elseif k == "widget" then return item.build(w)
    end
end

function Panel:build()
    local w = Screen:getWidth()
    local h = self.sui and self.sui.getContentHeight() or Screen:getHeight()
    local side = UIK.SIDE
    local inner = w-2*side
    self.rows, self.top, self.bottom, self.empty_state = {}, nil, nil, nil
    self.head_action, self.menu_items, self.on_back = nil, nil, nil
    self:render()
    local menu = self.menu_items
    local head = { UIK.header{ title=self.title, subtitle=self.subtitle, width=inner,
        back=function() self:goBack() end, action=self.head_action,
        menu=menu and function() UIK.menu(self.title, type(menu)=="function" and menu() or menu) end } }
    if self.top then
        head[2] = UIK.tabs(self.top.labels, self.top.selected, self.top.on_select, inner)
        head[3] = UIK.vspace(px(8))
    end
    local head_h = 0
    for _k, wdg in ipairs(head) do head_h = head_h + wdg:getSize().h end
    local bottom
    if self.bottom then
        bottom = V:new{ UIK.vspace(px(10)), UIK.button(self.bottom.text, inner, self.bottom.callback), UIK.vspace(px(12)) }
    end
    local bottom_h = bottom and bottom:getSize().h or 0
    local available = h - head_h - bottom_h
    -- Legacy grids keep their old stretch-to-fill behaviour.
    local legacy = #self.rows > 0
    for _k, item in ipairs(self.rows) do if item.kind ~= "cells" then legacy = false end end
    local legacy_h = px(self.row_height or 72)
    if legacy then
        local count = math.max(1, math.floor(available/legacy_h))
        if #self.rows > count then count = math.max(1, math.floor((available-UIK.PAGER_H)/legacy_h)) end
        legacy_h = math.min(px(112), math.floor((available-(#self.rows > count and UIK.PAGER_H or 0))/math.max(1,math.min(#self.rows,count))))
    end
    local built, heights = {}, {}
    for i, item in ipairs(self.rows) do
        -- Legacy lines have a known height: only the visible page gets built.
        if legacy then heights[i] = legacy_h else
            built[i] = self:buildItem(item, inner, legacy_h)
            heights[i] = built[i]:getSize().h
        end
    end
    local pages = UIK.paginate(heights, available)
    if #pages > 1 then pages = UIK.paginate(heights, available - UIK.PAGER_H) end
    self.pages = #pages
    self.page = math.max(1, math.min(self.page, self.pages))
    local range = pages[self.page]
    local group = V:new{ align="left" }
    for _k, wdg in ipairs(head) do group[#group+1] = wdg end
    local used = head_h
    if #self.rows == 0 and self.empty_state then
        local e = self.empty_state
        group[#group+1] = UIK.empty(inner, available, e.text, e.icon, e.button)
        used = used + available
    end
    for i = range[1], range[2] do
        group[#group+1] = built[i] or self:buildItem(self.rows[i], inner, legacy_h)
        used = used + heights[i]
    end
    used = used + bottom_h + (self.pages > 1 and UIK.PAGER_H or 0)
    group[#group+1] = UIK.vspace(math.max(0, h-used))
    if self.pages > 1 then group[#group+1] = UIK.pager(inner, self.page, self.pages, function(step) self:move(step) end) end
    if bottom then group[#group+1] = bottom end
    return Frame:new{ width=w, height=h, padding=0, padding_left=side, margin=0, bordersize=0,
        background=BB.COLOR_WHITE, group }
end

function Panel:move(step)
    local page = math.max(1, math.min(self.pages or 1, self.page + step))
    if page == self.page then return end
    self.page = page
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
function Panel:goBack()
    if self.on_back then self.on_back() else self:onClose() end
end
function Panel:onGoBack()
    self:goBack()
    return true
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
