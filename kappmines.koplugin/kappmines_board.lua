local Board = {}

local MINE = -1
Board.MINE = MINE

function Board.randomSource(seed)
    -- Keep the Park-Miller generator local to the game.
    local modulus = 2147483647
    local state = math.floor(seed) % (modulus - 1) + 1
    return function(first, last)
        state = state * 48271 % modulus
        return first + math.floor((state - 1) * (last - first + 1) / (modulus - 1))
    end
end

local function neighbors(board, index)
    local row = math.floor((index - 1) / board.columns) + 1
    local column = (index - 1) % board.columns + 1
    local nearby = {}
    for r = math.max(1, row - 1), math.min(board.rows, row + 1) do
        for c = math.max(1, column - 1), math.min(board.columns, column + 1) do
            local cell = (r - 1) * board.columns + c
            if cell ~= index then nearby[#nearby + 1] = cell end
        end
    end
    return nearby
end

function Board.new(rows, columns, mines)
    assert(rows >= 1 and rows == math.floor(rows))
    assert(columns >= 1 and columns == math.floor(columns))
    assert(mines >= 1 and mines == math.floor(mines) and mines < rows * columns - 9)
    local cells = {}
    for index = 1, rows * columns do cells[index] = "covered" end
    return {
        rows = rows,
        columns = columns,
        mines = mines,
        cells = cells,
        flags = 0,
        remaining = #cells - mines,
        status = "ready",
    }
end

local function placeMines(board, first, random)
    local excluded = { [first] = true }
    for _k, index in ipairs(neighbors(board, first)) do excluded[index] = true end

    local candidates, values = {}, {}
    for index = 1, #board.cells do
        values[index] = 0
        if not excluded[index] then candidates[#candidates + 1] = index end
    end
    -- Sample uniformly with a partial Fisher-Yates shuffle.
    for offset = 1, board.mines do
        local pick = random(offset, #candidates)
        candidates[offset], candidates[pick] = candidates[pick], candidates[offset]
        values[candidates[offset]] = MINE
    end
    for offset = 1, board.mines do
        for _k, index in ipairs(neighbors(board, candidates[offset])) do
            if values[index] ~= MINE then values[index] = values[index] + 1 end
        end
    end
    board.values = values
    board.status = "active"
end

local function openSafeCells(board, seeds)
    local changed = {}
    local function open(index)
        local state = board.cells[index]
        if state ~= "open" and state ~= "flag" then
            board.cells[index] = "open"
            board.remaining = board.remaining - 1
            changed[#changed + 1] = index
        end
    end
    for _k, index in ipairs(seeds) do open(index) end
    local head = 1
    while head <= #changed do
        local index = changed[head]
        if board.values[index] == 0 then
            for _k, nearby in ipairs(neighbors(board, index)) do open(nearby) end
        end
        head = head + 1
    end
    if board.remaining == 0 then
        board.status = "won"
        -- Show every mine as flagged once the game is won.
        for index, value in ipairs(board.values) do
            if value == MINE and board.cells[index] ~= "flag" then
                board.cells[index] = "flag"
                changed[#changed + 1] = index
            end
        end
        board.flags = board.mines
    end
    return changed
end

local function openCells(board, indices)
    for _k, index in ipairs(indices) do
        if board.values[index] == MINE then
            board.status = "lost"
            board.exploded = index
            return { index }
        end
    end
    return openSafeCells(board, indices)
end

function Board.reveal(board, index, random)
    local state = board.cells[index]
    if not state or state == "flag" or state == "open" then return {} end
    if board.status == "ready" then placeMines(board, index, random or math.random) end
    if board.status ~= "active" then return {} end
    return openCells(board, { index })
end

function Board.chord(board, index)
    if board.status ~= "active" or board.cells[index] ~= "open" or board.values[index] == 0 then return {} end
    local flags, covered = 0, {}
    for _k, nearby in ipairs(neighbors(board, index)) do
        local state = board.cells[nearby]
        if state == "flag" then
            flags = flags + 1
        elseif state ~= "open" then
            covered[#covered + 1] = nearby
        end
    end
    if flags ~= board.values[index] then return {} end
    return openCells(board, covered)
end

function Board.mark(board, index, questions)
    if board.status ~= "ready" and board.status ~= "active" then return {} end
    local state = board.cells[index]
    if state == "covered" then
        board.cells[index] = "flag"
        board.flags = board.flags + 1
    elseif state == "flag" then
        board.cells[index] = questions and "question" or "covered"
        board.flags = board.flags - 1
    elseif state == "question" then
        board.cells[index] = "covered"
    else
        return {}
    end
    return { index }
end

function Board.clearQuestions(board)
    local changed = {}
    for index, state in ipairs(board.cells) do
        if state == "question" then
            board.cells[index] = "covered"
            changed[#changed + 1] = index
        end
    end
    return changed
end

return Board
