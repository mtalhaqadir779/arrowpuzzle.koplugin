-- Plays generated levels to the end to prove they can be cleared.
-- Run from the plugin folder: luajit tests/check_levels.lua [how many levels]
package.path = "./?.lua;" .. package.path
local Game = require("game")
local count = tonumber(arg[1]) or 500

for _, ratio in ipairs{ 0.55, 0.8, 1.0, 1.15, 1.33, 1.7 } do
    for level = 1, count do
        local board = Game.new(level, ratio)
        while board.left > 0 do
            local free = {}
            for id in pairs(board.arrows) do
                if Game.canLeave(board, id) then
                    free[#free + 1] = id
                end
            end
            assert(#free > 0, ("level %d cannot be cleared at ratio %s"):format(level, ratio))
            for _, id in ipairs(free) do
                Game.remove(board, id)
            end
        end
    end
end
print(("%d levels on 6 screen shapes: all can be cleared"):format(count))
