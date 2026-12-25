-- Board logic only, no KOReader modules, so it can be run and checked on its own.
local Game = {}

local DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

-- Own generator: a level must come out the same on every device.
local function rng(seed)
    local state = seed % 2147483647
    if state <= 0 then state = state + 2147483646 end
    return function(n)
        state = (state * 48271) % 2147483647
        return state % n + 1
    end
end

-- A level's size is a number of squares: 6 across on a typical portrait
-- screen at level 1, growing quickly to 12 and then by one every 30 levels up
-- to 16. ratio is the height of the space for the board over its width; the
-- same number of squares is laid out to fit it, so a level is as hard on a
-- landscape screen as on a portrait one.
function Game.size(level, ratio)
    local across = 6 + math.floor((level - 1) / 2)
    if across > 12 then
        across = 12 + math.min(math.floor((level - 13) / 30), 4)
    end
    ratio = math.max(0.5, math.min(ratio or 1.15, 1.7))
    local cols = math.floor(math.sqrt(across * across * 1.15 / ratio) + 0.001)
    return cols, math.max(3, math.floor(cols * ratio + 0.001))
end

-- Cells straight ahead of the head, up to the edge.
local function ahead(board, col, row, dir)
    local cells = {}
    col, row = col + dir[1], row + dir[2]
    while col >= 1 and col <= board.cols and row >= 1 and row <= board.rows do
        cells[#cells + 1] = (row - 1) * board.cols + col
        col, row = col + dir[1], row + dir[2]
    end
    return cells
end

function Game.arrowAt(board, col, row)
    if col >= 1 and col <= board.cols and row >= 1 and row <= board.rows then
        return board.grid[(row - 1) * board.cols + col]
    end
end

function Game.canLeave(board, id)
    local arrow = board.arrows[id]
    for _, cell in ipairs(ahead(board, arrow.cells[1][1], arrow.cells[1][2], arrow.dir)) do
        if board.grid[cell] then
            return false
        end
    end
    return true
end

function Game.remove(board, id)
    for _, cell in ipairs(board.arrows[id].cells) do
        board.grid[(cell[2] - 1) * board.cols + cell[1]] = nil
    end
    board.arrows[id] = nil
    board.left = board.left - 1
end

local function hitsItself(board, arrow)
    local own = {}
    for _, cell in ipairs(arrow.cells) do
        own[(cell[2] - 1) * board.cols + cell[1]] = true
    end
    for _, index in ipairs(ahead(board, arrow.cells[1][1], arrow.cells[1][2], arrow.dir)) do
        if own[index] then
            return true
        end
    end
    return false
end

-- The head points away from the second cell, so its direction reads at a glance.
local function aim(arrow)
    local head, neck = arrow.cells[1], arrow.cells[2]
    arrow.dir = { head[1] - neck[1], head[2] - neck[2] }
end

local function turnAround(arrow)
    local cells = arrow.cells
    for i = 1, math.floor(#cells / 2) do
        cells[i], cells[#cells + 1 - i] = cells[#cells + 1 - i], cells[i]
    end
    aim(arrow)
end

-- The board is first packed with winding arrows laid at random, with no
-- thought for whether they can leave. Then it is played through: whenever
-- nothing can move, a stuck arrow is turned around so that it can leave, or
-- taken off if none can be, until the whole board clears. Packing first is
-- what makes a board dense and its arrows depend on each other.
-- Whether the board can be cleared, found by playing a copy of it.
local function clears(board)
    local play = { cols = board.cols, rows = board.rows, grid = {}, arrows = {}, left = 0 }
    for index, id in pairs(board.grid) do play.grid[index] = id end
    for id, arrow in pairs(board.arrows) do
        play.arrows[id] = arrow
        play.left = play.left + 1
    end
    local moved = true
    while moved and play.left > 0 do
        moved = false
        for id in pairs(board.arrows) do
            if play.arrows[id] and Game.canLeave(play, id) then
                Game.remove(play, id)
                moved = true
            end
        end
    end
    return play.left == 0
end

function Game.new(level, ratio)
    local cols, rows = Game.size(level, ratio)
    local board = { level = level, cols = cols, rows = rows, grid = {}, arrows = {}, left = 0 }
    local pick = rng(level * 7919 + 13)
    local longest = math.min(3 + math.floor(level / 10), 8)
    local count, misses = 0, 0
    local function place(arrow)
        count = count + 1
        board.arrows[count] = arrow
        for _, cell in ipairs(arrow.cells) do
            board.grid[(cell[2] - 1) * cols + cell[1]] = count
        end
    end
    while misses < 200 do
        local c, r = pick(cols), pick(rows)
        local cells, taken = { { c, r } }, { [(r - 1) * cols + c] = true }
        if board.grid[(r - 1) * cols + c] then
            cells = {}
        end
        for _ = 2, #cells == 1 and 1 + pick(longest) or 0 do
            local tries, moved = { 1, 2, 3, 4 }, false
            for i = 4, 1, -1 do
                local j = pick(i)
                local d = DIRS[tries[j]]
                tries[j] = tries[i]
                local nc, nr = c + d[1], r + d[2]
                local index = (nr - 1) * cols + nc
                if nc >= 1 and nc <= cols and nr >= 1 and nr <= rows and not board.grid[index] and not taken[index] then
                    c, r, moved = nc, nr, true
                    taken[index] = true
                    cells[#cells + 1] = { nc, nr }
                    break
                end
            end
            if not moved then break end
        end
        local arrow = #cells >= 2 and { cells = cells }
        if arrow then
            aim(arrow)
            if hitsItself(board, arrow) then
                turnAround(arrow)
            end
        end
        if arrow and not hitsItself(board, arrow) then
            place(arrow)
        else
            misses = misses + 1
        end
    end
    -- Bare heads in some of the gaps, pointing where something is in the way.
    for index = 1, cols * rows do
        if not board.grid[index] and pick(3) > 1 then
            local c, r = (index - 1) % cols + 1, math.floor((index - 1) / cols) + 1
            local first = pick(4)
            for turn = 0, 3 do
                local dir = DIRS[(first + turn - 1) % 4 + 1]
                local blocked = false
                for _, cell in ipairs(ahead(board, c, r, dir)) do
                    blocked = blocked or board.grid[cell] ~= nil
                end
                if blocked then
                    place({ cells = { { c, r } }, dir = dir })
                    break
                end
            end
        end
    end

    local play = { cols = cols, rows = rows, grid = {}, arrows = {}, left = count }
    for index, id in pairs(board.grid) do play.grid[index] = id end
    for id, arrow in pairs(board.arrows) do play.arrows[id] = arrow end
    local function sweep()
        local moved = true
        while moved do
            moved = false
            for id = 1, count do
                if play.arrows[id] and Game.canLeave(play, id) then
                    Game.remove(play, id)
                    moved = true
                end
            end
        end
    end
    sweep()
    while play.left > 0 do
        local stuck = {}
        for id = 1, count do
            if play.arrows[id] then stuck[#stuck + 1] = id end
        end
        -- Prefer a change that frees an arrow on the spot; only when no
        -- stuck arrow can be freed that way is one taken off the board.
        local first, freed = pick(#stuck), false
        for turn = 0, #stuck - 1 do
            local id = stuck[(first + turn - 1) % #stuck + 1]
            local arrow = board.arrows[id]
            if #arrow.cells >= 2 then
                turnAround(arrow)
                freed = not hitsItself(board, arrow) and Game.canLeave(play, id)
                if not freed then
                    turnAround(arrow)
                end
            else
                local was = arrow.dir
                for _, dir in ipairs(DIRS) do
                    arrow.dir = dir
                    freed = Game.canLeave(play, id)
                    if freed then break end
                end
                if not freed then
                    arrow.dir = was
                end
            end
            if freed then break end
        end
        if not freed then
            local id = stuck[first]
            Game.remove(play, id)
            Game.remove(board, id)
        end
        sweep()
    end
    -- Later levels start with fewer arrows free: an arrow that could leave at
    -- once is turned to face something, as long as the board still clears.
    local bury = math.min(math.floor(level / 3), 40)
    local first = pick(count)
    for turn = 0, count - 1 do
        local id = (first + turn - 1) % count + 1
        local arrow = board.arrows[id]
        if bury > 0 and arrow and Game.canLeave(board, id) then
            local buried = false
            if #arrow.cells >= 2 then
                turnAround(arrow)
                buried = not hitsItself(board, arrow) and not Game.canLeave(board, id) and clears(board)
                if not buried then
                    turnAround(arrow)
                end
            else
                local was = arrow.dir
                for _, dir in ipairs(DIRS) do
                    arrow.dir = dir
                    buried = not Game.canLeave(board, id) and clears(board)
                    if buried then break end
                end
                if not buried then
                    arrow.dir = was
                end
            end
            if buried then
                bury = bury - 1
            end
        end
    end
    board.left = 0
    for _ in pairs(board.arrows) do
        board.left = board.left + 1
    end
    return board
end

return Game
