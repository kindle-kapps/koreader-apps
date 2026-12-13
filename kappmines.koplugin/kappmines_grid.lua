local Blitbuffer = require("ffi/blitbuffer")
local Board = require("kappmines_board")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")

local PLUGIN_DIR = debug.getinfo(1, "S").source:match("^@(.*)[/\\][^/\\]*$") or "plugins/kappmines.koplugin"
local Grid = InputContainer:extend{}

function Grid:init()
    local edge = self.edge
    self.border = math.max(1, Size.border.thin)
    self.dimen = Geom:new{ w = self.board.columns * edge + self.border, h = self.board.rows * edge + self.border }
    -- Cache the grid so header repaints don't draw any cells again.
    self.buffer = Blitbuffer.new(self.dimen.w, self.dimen.h, Blitbuffer.TYPE_BB8)
    self.buffer:fill(Blitbuffer.COLOR_DARK_GRAY)
    self.numbers = {}
    local face = Font:getFace("cfont", 22)
    for number = 1, 8 do
        self.numbers[number] = TextWidget:new{ text = tostring(number), face = face, bold = true, max_width = edge }
    end
    self.symbols = {
        question = TextWidget:new{ text = "?", face = face, bold = true, max_width = edge },
    }
    local icon_size = math.floor(edge * 0.6)
    for _k, name in ipairs({ "mine", "flag", "wrong" }) do
        self.symbols[name] = ImageWidget:new{
            file = PLUGIN_DIR .. "/kappmines_" .. name .. ".svg",
            width = icon_size, height = icon_size, is_icon = true, alpha = true,
        }
    end
    local function range() return self.dimen end
    self.ges_events = {
        GridTap = { GestureRange:new{ ges = "tap", range = range } },
        GridHold = { GestureRange:new{ ges = "hold", range = range } },
    }
    for index = 1, #self.board.cells do self:drawCell(index) end
end

function Grid:cellPosition(index)
    return ((index - 1) % self.board.columns) * self.edge,
        math.floor((index - 1) / self.board.columns) * self.edge
end

function Grid:drawCell(index)
    local board = self.board
    local state, value = board.cells[index], board.values and board.values[index]
    local color = state == "open" and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_GRAY
    local symbol = state == "open" and self.numbers[value] or self.symbols[state]
    local exploded = board.exploded == index
    if board.status == "lost" then
        if value == Board.MINE then
            color = Blitbuffer.COLOR_WHITE
            symbol = self.symbols.mine
        elseif state == "flag" then
            symbol = self.symbols.wrong
        end
    end
    local x, y = self:cellPosition(index)
    local border = self.border
    local edge = self.edge
    self.buffer:paintRect(x + border, y + border, edge - border, edge - border, color)
    if exploded then
        local inset = border * 2
        self.buffer:paintRect(x + border, y + border, edge - border, edge - border, Blitbuffer.COLOR_BLACK)
        self.buffer:paintRect(x + border + inset, y + border + inset,
            edge - border - inset * 2, edge - border - inset * 2, Blitbuffer.COLOR_LIGHT_GRAY)
    end
    if symbol then
        local size = symbol:getSize()
        symbol:paintTo(self.buffer, x + math.floor((edge - size.w) / 2), y + math.floor((edge - size.h) / 2))
    end
end

function Grid:updateCells(indices)
    local regions = {}
    -- Group changed cells into horizontal runs without refreshing untouched cells.
    table.sort(indices)
    local last
    for _k, index in ipairs(indices) do
        self:drawCell(index)
        local x, y = self:cellPosition(index)
        x, y = self.dimen.x + x + self.border, self.dimen.y + y + self.border
        if last and last.y == y and last.x + last.w + self.border == x then
            last.w = last.w + self.edge
        else
            -- Leave the unchanged horizontal grid lines between refresh regions.
            last = Geom:new{ x = x, y = y, w = self.edge - self.border, h = self.edge - self.border }
            regions[#regions + 1] = last
        end
    end
    return regions
end

function Grid:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    bb:blitFrom(self.buffer, x, y, 0, 0, self.dimen.w, self.dimen.h)
end

function Grid:press(gesture, held)
    local column = math.floor((gesture.pos.x - self.dimen.x) / self.edge) + 1
    local row = math.floor((gesture.pos.y - self.dimen.y) / self.edge) + 1
    if row >= 1 and row <= self.board.rows and column >= 1 and column <= self.board.columns then
        self.on_press((row - 1) * self.board.columns + column, held)
    end
    return true
end

function Grid:onGridTap(_args, gesture) return self:press(gesture, false) end
function Grid:onGridHold(_args, gesture) return self:press(gesture, true) end

function Grid:free()
    if self.buffer then
        self.buffer:free()
        self.buffer = nil
        for _k, widget in pairs(self.numbers) do widget:free() end
        for _k, widget in pairs(self.symbols) do widget:free() end
    end
end

return Grid
