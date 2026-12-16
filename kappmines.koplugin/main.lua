local Blitbuffer = require("ffi/blitbuffer")
local Board = require("kappmines_board")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local Grid = require("kappmines_grid")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconButton = require("ui/widget/iconbutton")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local OverlapGroup = require("ui/widget/overlapgroup")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local time = require("ui/time")
local Screen = Device.screen

local ES = require("kappmines_es")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate an English source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

local SCREEN_NAME = "kappmines_screen"
local SETTINGS_KEY = "kappmines"
local PRESETS = {
    { key = "easy", title = "Easy", rows = 8, columns = 8, mines = 10 },
    { key = "medium", title = "Medium", rows = 10, columns = 12, mines = 20 },
    { key = "hard", title = "Hard", rows = 12, columns = 12, mines = 35 },
}

local function formatTime(seconds)
    seconds = math.floor(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function checked(text, selected)
    return selected and "✓  " .. text or text
end

local function within(value, low, high)
    return value and value >= low and value <= high and value == math.floor(value)
end

local Label = WidgetContainer:extend{}

function Label:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    if self.background then bb:paintRect(x, y, self.dimen.w, self.dimen.h, self.background) end
    local size = self[1]:getSize()
    local dx = self.left and 0 or math.floor((self.dimen.w - size.w) / 2)
    self[1]:paintTo(bb, x + dx, y + math.floor((self.dimen.h - size.h) / 2))
end

local function label(text, width, height, size, bold, color, left)
    return Label:new{
        dimen = Geom:new{ w = width, h = height },
        left = left,
        TextWidget:new{ text = text, face = Font:getFace("cfont", size), bold = bold, fgcolor = color, max_width = width },
    }
end

local Action = InputContainer:extend{}

function Action:init()
    self.ges_events = { Press = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end

function Action:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    self[1]:paintTo(bb, x, y)
end

function Action:onPress()
    self.callback()
    return true
end

local function action(title, width, height, callback)
    local border = Size.border.thin
    local padding = Screen:scaleBySize(4)
    local caption = label(title, width - 2 * (border + padding), height - 2 * (border + padding), 16, true)
    return Action:new{
        dimen = Geom:new{ w = width, h = height },
        callback = callback,
        caption = caption[1],
        FrameContainer:new{
            bordersize = border, padding = padding, margin = 0, radius = Size.radius.button,
            color = Blitbuffer.COLOR_DARK_GRAY, background = Blitbuffer.COLOR_WHITE,
            caption,
        },
    }
end

local MinesScreen = InputContainer:extend{ name = SCREEN_NAME, covers_fullscreen = true }

function MinesScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self.settings = self.plugin.settings
    self.board = self.settings.board
    self.tick = function() self:updateClock() end
    self.body = FrameContainer:new{
        padding = 0, bordersize = 0, margin = 0, background = Blitbuffer.COLOR_WHITE,
        self:build(),
    }
    self[1] = self.body
end

function MinesScreen:layout()
    local width, height = Screen:getWidth(), Screen:getHeight()
    if self.plugin.with_bars then height = self.plugin.simpleui.getContentHeight() end
    local function scale(pixels) return Screen:scaleBySize(pixels) end
    local inner = width - 2 * scale(16)
    local title, subtitle, controls, gap = scale(44), scale(18), scale(44), scale(6)
    local board_height = height - title - subtitle - controls - 4 * gap
    return width, height, inner, board_height, title, subtitle, controls, gap
end

function MinesScreen:subtitle()
    if self.board.status == "lost" then return _("Mine hit · × marks a wrong flag") end
    if self.board.status == "won" then
        local elapsed = formatTime(self.settings.elapsed)
        if self.settings.new_best then return string.format(_("Won in %s · New best time"), elapsed) end
        return string.format(_("Won in %s"), elapsed)
    end
    return string.format(_("%s · %d × %d"), self:difficultyName(), self.board.rows, self.board.columns)
end

function MinesScreen:difficultyName()
    for _k, preset in ipairs(PRESETS) do
        if preset.key == self.settings.difficulty then return _(preset.title) end
    end
    return _("Custom")
end

function MinesScreen:modeName()
    return self.settings.tap_flags and _("Flag") or _("Reveal")
end

function MinesScreen:minesLeft()
    local remaining = self.board.mines - self.board.flags
    return string.format(remaining == 1 and _("%d mine left") or _("%d mines left"), remaining)
end

function MinesScreen:build()
    local width, height, inner, board_height, title_h, sub_h, controls_h, gap = self:layout()
    local title_row = OverlapGroup:new{
        dimen = Geom:new{ w = inner, h = title_h },
        label("K-Minesweeper", inner, title_h, 28, true, nil, true),
    }
    if not self.plugin.with_bars then
        title_row[2] = IconButton:new{
            icon = "close", width = Screen:scaleBySize(24), height = Screen:scaleBySize(24),
            padding = Screen:scaleBySize(10), overlap_align = "right",
            callback = function() self:onClose() end,
        }
    end

    local slot_width = math.floor((inner - 3 * gap) / 4)
    local mode_width = slot_width + Screen:scaleBySize(26)
    local settings_width = inner - mode_width - 2 * slot_width - 3 * gap
    local stat_line = math.floor(controls_h / 2)
    local show_timer = self.settings.show_timer
    self.mines_label = label(self:minesLeft(), slot_width, show_timer and controls_h - stat_line or controls_h, 16, true)
    self.clock_label = show_timer and label(formatTime(self:elapsed()), slot_width, stat_line, 15, false,
        Blitbuffer.COLOR_GRAY_6) or nil
    if self.clock_label then self.clock_label.background = Blitbuffer.COLOR_WHITE end
    local stats = VerticalGroup:new{ self.mines_label, self.clock_label }
    local finished = self.board.status == "won" or self.board.status == "lost"
    self.mode_button = action(finished and _("Change difficulty") or self:modeName(), mode_width, controls_h,
        function()
            if finished then self:showDifficulty() else self:setTapMode(not self.settings.tap_flags) end
        end)

    local edge = math.floor(math.min(
        (inner - Size.border.thin) / self.board.columns,
        (board_height - Size.border.thin) / self.board.rows,
        Screen:scaleBySize(64)
    ))
    self.grid = Grid:new{ board = self.board, edge = edge, on_press = function(index, held) self:play(index, held) end }
    return CenterContainer:new{
        dimen = Geom:new{ w = width, h = height },
        VerticalGroup:new{
            VerticalSpan:new{ width = gap },
            title_row,
            label(self:subtitle(), inner, sub_h, 15, false, Blitbuffer.COLOR_GRAY_6, true),
            VerticalSpan:new{ width = gap },
            HorizontalGroup:new{
                stats,
                HorizontalSpan:new{ width = gap },
                self.mode_button,
                HorizontalSpan:new{ width = gap },
                action(_("New game"), slot_width, controls_h, function() self:requestGame() end),
                HorizontalSpan:new{ width = gap },
                action(_("Settings"), settings_width, controls_h, function() self:showSettings() end),
            },
            VerticalSpan:new{ width = gap },
            CenterContainer:new{ dimen = Geom:new{ w = inner, h = board_height }, self.grid },
            VerticalSpan:new{ width = gap },
        },
    }
end

function MinesScreen:refresh(kind)
    self.body[1]:free()
    self.body[1] = self:build()
    UIManager:setDirty(self, kind, kind == "ui" and self.body.dimen or nil)
end

function MinesScreen:elapsed()
    local duration = self.started_at and time.to_number(time.now() - self.started_at) or 0
    return self.settings.elapsed + duration
end

function MinesScreen:save(flush)
    G_reader_settings:saveSetting(SETTINGS_KEY, self.settings)
    if flush then G_reader_settings:flush() end
end

function MinesScreen:scheduleClock()
    if self.clock_label and (self.started_at or self.covered) then UIManager:scheduleIn(1, self.tick) end
end

function MinesScreen:updateClock()
    -- Time does not count while a dialog or another screen covers the game.
    local covered = UIManager:getTopmostVisibleWidget() ~= self
    if covered and self.started_at then
        self.settings.elapsed = self:elapsed()
        self.started_at = nil
        self.covered = true
    elseif not covered and self.covered then
        self.covered = nil
        if self.board.status == "active" then self.started_at = time.now() end
    end
    if self.clock_label and self.started_at and not covered then
        local text = formatTime(self:elapsed())
        if text ~= self.clock_label[1].text then
            self.clock_label[1]:setText(text)
            local region = self.clock_label.dimen
            UIManager:widgetRepaint(self.clock_label, region.x, region.y)
            UIManager:setDirty(nil, "fast", region)
        end
    end
    self:scheduleClock()
end

function MinesScreen:resumeClock()
    if self.board.status == "active" and not self.started_at then
        self.started_at = time.now()
        self:scheduleClock()
    end
end

function MinesScreen:pauseClock()
    UIManager:unschedule(self.tick)
    self.settings.elapsed = self:elapsed()
    self.started_at = nil
    self.covered = nil
end

function MinesScreen:onSuspend()
    self:pauseClock()
    self:save(true)
end

function MinesScreen:onResume()
    self:resumeClock()
end

function MinesScreen:onClose()
    UIManager:close(self)
    return true
end

function MinesScreen:onCloseWidget()
    self:pauseClock()
    self:save(true)
    self:free()
    self.plugin.screen = nil
end

function MinesScreen:bestKey()
    if self.settings.difficulty ~= "custom" then return self.settings.difficulty end
    return string.format("custom/%dx%d/%d", self.board.rows, self.board.columns, self.board.mines)
end

function MinesScreen:play(index, held)
    local changed
    local previous_flags = self.board.flags
    if self.board.cells[index] == "open" then
        if held or not self.settings.chord then return end
        changed = Board.chord(self.board, index)
    elseif self.settings.tap_flags ~= held then
        changed = Board.mark(self.board, index, self.settings.questions)
    else
        changed = Board.reveal(self.board, index, self.plugin.random)
    end
    if #changed == 0 then return end
    if self.board.status == "won" or self.board.status == "lost" then
        self:pauseClock()
        if self.board.status == "won" then
            local key, elapsed = self:bestKey(), math.floor(self.settings.elapsed)
            local best = self.settings.best[key]
            self.settings.new_best = best == nil or elapsed < best
            if self.settings.new_best then self.settings.best[key] = elapsed end
        end
        self:save(true)
        self:refresh("full")
        return
    end
    self:resumeClock()
    self:save()
    local regions = self.grid:updateCells(changed)
    if #regions > 3 then
        UIManager:setDirty(self, "ui", self.grid.dimen)
    else
        for _k, region in ipairs(regions) do UIManager:setDirty(self, "ui", region) end
    end
    if previous_flags ~= self.board.flags then
        self.mines_label[1]:setText(self:minesLeft())
        UIManager:setDirty(self, "ui", self.mines_label.dimen)
    end
end

function MinesScreen:setTapMode(flags)
    self.settings.tap_flags = flags
    self:save()
    if self.board.status ~= "won" and self.board.status ~= "lost" then
        self.mode_button.caption:setText(self:modeName())
        UIManager:setDirty(self, "ui", self.mode_button.dimen)
    end
end

function MinesScreen:newGame(difficulty, rows, columns, mines)
    self:pauseClock()
    self.settings.difficulty = difficulty
    self.settings.elapsed = 0
    self.settings.new_best = false
    self.board = Board.new(rows, columns, mines)
    self.settings.board = self.board
    self:save(true)
    self:refresh("full")
end

function MinesScreen:requestGame(difficulty, rows, columns, mines)
    local function start()
        if self.plugin.screen ~= self then return end
        self:newGame(difficulty or self.settings.difficulty, rows or self.board.rows,
            columns or self.board.columns, mines or self.board.mines)
    end
    if self.board.status == "active" or (self.board.status == "ready" and self.board.flags > 0) then
        UIManager:show(ConfirmBox:new{
            text = _("Replace the current game?"),
            ok_text = _("New game"), cancel_text = _("Cancel"), ok_callback = start,
        })
    else
        start()
    end
end

function MinesScreen:showDifficulty()
    local dialog
    local buttons = {}
    for _k, preset in ipairs(PRESETS) do
        local selected = self.settings.difficulty == preset.key
        local title = string.format(_("%s · %d × %d · %d mines"), _(preset.title), preset.rows, preset.columns, preset.mines)
        buttons[#buttons + 1] = { {
            text = checked(title, selected),
            callback = function()
                UIManager:close(dialog)
                if not selected or self.board.status == "lost" or self.board.status == "won" then
                    self:requestGame(preset.key, preset.rows, preset.columns, preset.mines)
                end
            end,
        } }
    end
    buttons[#buttons + 1] = { {
        text = checked(_("Custom"), self.settings.difficulty == "custom"),
        callback = function()
            UIManager:close(dialog)
            self:showCustom()
        end,
    } }
    buttons[#buttons + 1] = { { text = _("Cancel"), callback = function() UIManager:close(dialog) end } }
    dialog = ButtonDialog:new{ title = _("Change difficulty"), title_align = "center", buttons = buttons }
    UIManager:show(dialog)
end

function MinesScreen:showCustom()
    local min_size = 4
    local _width, _height, inner, board_height = self:layout()
    local target = Screen:scaleBySize(44)
    local max_rows = math.max(min_size, math.min(16, math.floor((board_height - Size.border.thin) / target)))
    local max_columns = math.max(min_size, math.min(16, math.floor((inner - Size.border.thin) / target)))
    local dialog
    local rows = math.min(self.board.rows, max_rows)
    local columns = math.min(self.board.columns, max_columns)
    local function apply()
        local fields = dialog:getFields()
        local new_rows, new_columns, mines = tonumber(fields[1]), tonumber(fields[2]), tonumber(fields[3])
        if not within(new_rows, min_size, max_rows) or not within(new_columns, min_size, max_columns) then
            UIManager:show(InfoMessage:new{ text = _("Enter whole numbers within the row and column limits.") })
            return
        end
        local max_mines = new_rows * new_columns - 10
        if not within(mines, 1, max_mines) then
            UIManager:show(InfoMessage:new{ text = string.format(_("Enter 1 to %d mines."), max_mines) })
            return
        end
        UIManager:close(dialog)
        self:requestGame("custom", new_rows, new_columns, mines)
    end
    dialog = MultiInputDialog:new{
        title = _("Custom game"),
        fields = {
            { description = string.format(_("Rows (%d–%d)"), min_size, max_rows), text = tostring(rows), input_type = "number" },
            { description = string.format(_("Columns (%d–%d)"), min_size, max_columns), text = tostring(columns), input_type = "number" },
            { description = _("Mines (leave at least 10 safe squares)"),
                text = tostring(math.min(self.board.mines, rows * columns - 10)), input_type = "number" },
        },
        buttons = { {
            { text = _("Cancel"), id = "close", callback = function() UIManager:close(dialog) end },
            { text = _("New game"), callback = apply },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function MinesScreen:showSettings()
    local settings, dialog = self.settings
    local function option(title, key, update)
        return { {
            text = checked(title, settings[key]),
            callback = function()
                UIManager:close(dialog)
                settings[key] = not settings[key]
                if update then update() end
                self:save()
                self:showSettings()
            end,
        } }
    end
    local function setMode(flags)
        UIManager:close(dialog)
        self:setTapMode(flags)
        self:showSettings()
    end
    dialog = ButtonDialog:new{
        title = _("Settings"),
        title_align = "center",
        buttons = {
            { {
                text = string.format(_("Difficulty: %s"), self:difficultyName()),
                callback = function() UIManager:close(dialog); self:showDifficulty() end,
            } },
            {
                { text = checked(_("Tap to reveal"), not settings.tap_flags), callback = function() setMode(false) end },
                { text = checked(_("Tap to flag"), settings.tap_flags), callback = function() setMode(true) end },
            },
            option(_("Chord on numbers"), "chord"),
            option(_("Question marks"), "questions", function()
                if not settings.questions then
                    for _k, region in ipairs(self.grid:updateCells(Board.clearQuestions(self.board))) do
                        UIManager:setDirty(self, "ui", region)
                    end
                end
            end),
            option(_("Show timer"), "show_timer", function()
                UIManager:unschedule(self.tick)
                self:refresh("ui")
                self:scheduleClock()
            end),
            { {
                text = _("Reset best times"),
                callback = function()
                    UIManager:close(dialog)
                    UIManager:show(ConfirmBox:new{
                        text = _("Reset all best times?"),
                        ok_text = _("Reset best times"), cancel_text = _("Cancel"),
                        ok_callback = function()
                            settings.best = {}
                            settings.new_best = false
                            self:save(true)
                            if self.board.status == "won" then self:refresh("ui") end
                        end,
                    })
                end,
            } },
            { { text = _("Close"), callback = function() UIManager:close(dialog) end } },
        },
    }
    UIManager:show(dialog)
end

local Mines = WidgetContainer:extend{ name = "kappmines", is_doc_only = false }

function Mines:init()
    self.random = Board.randomSource(time.realtime())
    local ok, UI = pcall(require, "infra/sui_core")
    if ok and UI.getContentHeight and UI.BarInjection and UI.BarInjection.register then
        UI.BarInjection.register{
            id = "kappmines", widget_name = SCREEN_NAME, active_action_id = "kapps_open", is_pageable = false,
        }
        self.simpleui = UI
        self.with_bars = true
    end
end

-- A saved board from an older version or a damaged settings file must not stop the app from opening.
local STATUSES = { ready = true, active = true, won = true, lost = true }
local function validBoard(board)
    if type(board) ~= "table" or not STATUSES[board.status] then return false end
    if type(board.rows) ~= "number" or type(board.columns) ~= "number" or type(board.mines) ~= "number" then return false end
    if type(board.flags) ~= "number" or type(board.remaining) ~= "number" then return false end
    if type(board.cells) ~= "table" or #board.cells ~= board.rows * board.columns then return false end
    if board.status ~= "ready" and (type(board.values) ~= "table" or #board.values ~= #board.cells) then return false end
    return true
end

function Mines:onKAppLaunch()
    if self.screen then return true end
    self.settings = G_reader_settings:readSetting(SETTINGS_KEY) or {
        difficulty = "easy", elapsed = 0, tap_flags = false, chord = true, questions = false,
        show_timer = true, best = {},
    }
    local settings = self.settings
    if type(settings.elapsed) ~= "number" then settings.elapsed = 0 end
    if type(settings.best) ~= "table" then settings.best = {} end
    if not validBoard(settings.board) then settings.board = nil; settings.elapsed = 0 end
    local new_game = self.settings.board == nil
    if new_game then
        local preset = PRESETS[1]
        self.settings.board = Board.new(preset.rows, preset.columns, preset.mines)
    end
    self.screen = MinesScreen:new{ plugin = self }
    UIManager:show(self.screen, new_game and "full" or "ui")
    self.screen:resumeClock()
    return true
end

return Mines
