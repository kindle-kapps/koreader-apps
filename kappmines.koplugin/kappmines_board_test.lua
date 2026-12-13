-- Run with luajit kappmines.koplugin/kappmines_board_test.lua.
local directory = arg[0]:match("^(.*[/\\])") or "./"
local Board = dofile(directory .. "kappmines_board.lua")

local first_random, same_random = Board.randomSource(17), Board.randomSource(17)
for offset = 1, 25 do
    local pick = first_random(offset, 30)
    assert(pick >= offset and pick <= 30 and pick == same_random(offset, 30))
end

-- A column of mines isolates the safe cells on the right.
local function start()
    local board = Board.new(4, 4, 4)
    assert(board.values == nil and board.status == "ready")
    local choices = { 1, 3, 7, 11 }
    local changed = Board.reveal(board, 1, function(index, limit)
        assert(choices[index] >= index and choices[index] <= limit)
        return choices[index]
    end)
    for _k, index in ipairs({ 1, 2, 5, 6 }) do assert(board.values[index] ~= Board.MINE) end
    assert(board.values[1] == 0 and board.values[3] == Board.MINE)
    assert(#changed == 8 and board.remaining == 4 and board.status == "active")
    assert(board.cells[13] == "open" and board.cells[14] == "open" and board.cells[4] == "covered")
    return board
end

local center = Board.new(8, 8, 10)
Board.mark(center, 20, false)
assert(#Board.reveal(center, 20) == 0 and center.values == nil)
Board.reveal(center, 28)
for _k, index in ipairs({ 19, 20, 21, 27, 28, 29, 35, 36, 37 }) do
    assert(center.values[index] ~= Board.MINE)
end
local count = 0
for _k, value in ipairs(center.values) do
    if value == Board.MINE then count = count + 1 end
end
assert(count == 10 and center.cells[20] == "flag" and center.flags == 1)

local winning = start()
Board.reveal(winning, 4)
Board.mark(winning, 3, true)
assert(#Board.chord(winning, 4) == 0)
Board.mark(winning, 7, true)
assert(winning.flags == 2 and #Board.chord(winning, 4) == 1 and winning.cells[8] == "open")
Board.reveal(winning, 12)
Board.reveal(winning, 16)
assert(winning.status == "won" and winning.remaining == 0)
assert(winning.flags == winning.mines)
for index, value in ipairs(winning.values) do
    if value == Board.MINE then assert(winning.cells[index] == "flag") end
end
assert(#Board.mark(winning, 11, false) == 0)

local losing = start()
Board.reveal(losing, 4)
Board.mark(losing, 3, false)
Board.mark(losing, 8, false)
Board.chord(losing, 4)
assert(losing.status == "lost" and losing.exploded == 7 and losing.cells[8] == "flag")
assert(#Board.reveal(losing, 12) == 0)
local direct = start()
Board.reveal(direct, 3)
assert(direct.status == "lost" and direct.exploded == 3)

local marks = Board.new(4, 4, 1)
Board.mark(marks, 1, true)
assert(marks.flags == 1 and marks.cells[1] == "flag")
Board.mark(marks, 1, true)
assert(marks.flags == 0 and marks.cells[1] == "question")
Board.mark(marks, 1, true)
assert(marks.flags == 0 and marks.cells[1] == "covered")
Board.mark(marks, 1, false)
Board.mark(marks, 1, false)
assert(marks.flags == 0 and marks.cells[1] == "covered")
Board.mark(marks, 1, true)
Board.mark(marks, 1, true)
local cleared = Board.clearQuestions(marks)
assert(#cleared == 1 and cleared[1] == 1 and marks.cells[1] == "covered")

print("OK")
