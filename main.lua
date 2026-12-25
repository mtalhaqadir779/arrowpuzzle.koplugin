local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Game = require("game")
local T = require("ffi/util").template
local _ = require("gettext")
local Screen = Device.screen

local HELP = _([[Tap an arrow to send it off the board.

An arrow leaves in the direction its head points, and only if every square in front of the head, up to the edge, is empty. Its own tail never gets in the way.

A blocked arrow turns grey and counts as a miss. Too many misses and the level starts again.

Clear the board to reach the next level. Levels get larger and more tangled as you go.]])

local Board = InputContainer:extend{
    board = nil,
    width = nil,
    height = nil,
    blocked = nil,
    on_tap = nil,
}

function Board:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
    }
end

function Board:layout()
    local board = self.board
    local cell = math.floor(math.min(self.width / board.cols, self.height / board.rows))
    local left = self.dimen.x + math.floor((self.width - cell * board.cols) / 2)
    local top = self.dimen.y + math.floor((self.height - cell * board.rows) / 2)
    return cell, left, top
end

function Board:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local board = self.board
    local cell, left, top = self:layout()
    bb:paintRect(x, y, self.width, self.height, Blitbuffer.COLOR_WHITE)
    bb:paintBorder(left - 2, top - 2, cell * board.cols + 4, cell * board.rows + 4, 2, Blitbuffer.COLOR_BLACK)
    local thick = math.max(3, math.floor(cell / 8))
    local function centre(c)
        return left + (c[1] - 1) * cell + math.floor(cell / 2), top + (c[2] - 1) * cell + math.floor(cell / 2)
    end
    for id, arrow in pairs(board.arrows) do
        local colour = id == self.blocked and Blitbuffer.COLOR_GRAY or Blitbuffer.COLOR_BLACK
        for i = 1, #arrow.cells - 1 do
            local x1, y1 = centre(arrow.cells[i])
            local x2, y2 = centre(arrow.cells[i + 1])
            bb:paintRect(math.min(x1, x2) - math.floor(thick / 2), math.min(y1, y2) - math.floor(thick / 2),
                math.abs(x2 - x1) + thick, math.abs(y2 - y1) + thick, colour)
        end
        -- The head: a triangle drawn as a stack of one-pixel bars.
        local hx, hy = centre(arrow.cells[1])
        local dx, dy = arrow.dir[1], arrow.dir[2]
        local long, half = math.floor(cell * 0.42), math.floor(cell * 0.3)
        for step = 0, long do
            local wide = math.floor(half * (long - step) / long)
            local px, py = hx + dx * (step - math.floor(long / 4)), hy + dy * (step - math.floor(long / 4))
            if dx ~= 0 then
                bb:paintRect(px, py - wide, 1, 2 * wide + 1, colour)
            else
                bb:paintRect(px - wide, py, 2 * wide + 1, 1, colour)
            end
        end
    end
end

function Board:onTap(_, ges)
    local cell, left, top = self:layout()
    local col = math.floor((ges.pos.x - left) / cell) + 1
    local row = math.floor((ges.pos.y - top) / cell) + 1
    local id = Game.arrowAt(self.board, col, row)
    if id then
        self.on_tap(id)
    end
    return true
end

local PuzzleScreen = InputContainer:extend{
    covers_fullscreen = true,
}

function PuzzleScreen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.level = G_reader_settings:readSetting("arrowpuzzle_level", 1)
    self.misses_allowed = G_reader_settings:readSetting("arrowpuzzle_misses", 3)
    self.title_bar = TitleBar:new{
        width = self.dimen.w,
        title = _("Arrow puzzle"),
        with_bottom_line = true,
        left_icon = "appbar.menu",
        left_icon_tap_callback = function() self:showMenu() end,
        close_callback = function() UIManager:close(self) end,
    }
    self.status = TextWidget:new{ text = " ", face = Font:getFace("cfont", 22) }
    self.buttons = ButtonTable:new{
        width = self.dimen.w - 2 * Size.padding.large,
        buttons = { {
            { text = _("Start level again"), callback = function() self:start(_("Started again.")) end },
            { text = _("Close"), callback = function() UIManager:close(self) end },
        } },
    }
    local used = self.title_bar:getSize().h + self.status:getSize().h + self.buttons:getSize().h
        + 4 * Size.padding.large
    local width, height = self.dimen.w - 2 * Size.padding.large, self.dimen.h - used
    self.ratio = height / width
    self.board_widget = Board:new{
        board = Game.new(self.level, self.ratio),
        width = width,
        height = height,
        on_tap = function(id) self:tapped(id) end,
    }
    self[1] = FrameContainer:new{
        width = self.dimen.w,
        height = self.dimen.h,
        padding = 0,
        bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "center",
            self.title_bar,
            VerticalSpan:new{ width = Size.padding.large },
            CenterContainer:new{ dimen = Geom:new{ w = self.dimen.w, h = self.status:getSize().h }, self.status },
            VerticalSpan:new{ width = Size.padding.large },
            self.board_widget,
            VerticalSpan:new{ width = Size.padding.large },
            self.buttons,
        },
    }
    self:start()
end

function PuzzleScreen:say(note)
    local text
    if self.misses_allowed > 0 then
        text = T(_("Level %1 · %2 left · misses %3 of %4"), self.level, self.board_widget.board.left,
            self.misses, self.misses_allowed)
    else
        text = T(_("Level %1 · %2 left"), self.level, self.board_widget.board.left)
    end
    self.status:setText(note and (note .. "  " .. text) or text)
end

function PuzzleScreen:start(note, refresh)
    self.misses = 0
    self.board_widget.board = Game.new(self.level, self.ratio)
    self.board_widget.blocked = nil
    self:say(note)
    UIManager:setDirty(self, refresh or "ui")
end

function PuzzleScreen:tapped(id)
    local board = self.board_widget.board
    if Game.canLeave(board, id) then
        Game.remove(board, id)
        self.board_widget.blocked = nil
        if board.left == 0 then
            self.level = self.level + 1
            G_reader_settings:saveSetting("arrowpuzzle_level", self.level)
            self:start(T(_("Level %1 cleared."), self.level - 1), "full")
            return
        end
        self:say()
    else
        self.misses = self.misses + 1
        if self.misses_allowed > 0 and self.misses >= self.misses_allowed then
            self:start(_("Too many misses, started again."))
            return
        end
        -- A blocked arrow turns grey until the next tap; nothing moves.
        self.board_widget.blocked = id
        self:say(_("Blocked."))
    end
    UIManager:setDirty(self, "ui")
end

function PuzzleScreen:goToLevel(level)
    self.level = level
    G_reader_settings:saveSetting("arrowpuzzle_level", level)
    self:start(nil, "full")
end

function PuzzleScreen:showMenu()
    local ButtonDialog = require("ui/widget/buttondialog")
    local SpinWidget = require("ui/widget/spinwidget")
    local dialog
    local function item(text, action)
        return { { text = text, align = "left", callback = function()
            UIManager:close(dialog)
            action()
        end } }
    end
    dialog = ButtonDialog:new{
        buttons = {
            item(_("How to play"), function()
                UIManager:show(require("ui/widget/infomessage"):new{ text = HELP })
            end),
            item(_("Go to level"), function()
                UIManager:show(SpinWidget:new{
                    title_text = _("Go to level"),
                    value = self.level,
                    value_min = 1,
                    value_max = 9999,
                    value_hold_step = 10,
                    ok_text = _("Go"),
                    callback = function(spin) self:goToLevel(spin.value) end,
                })
            end),
            item(_("Misses allowed"), function()
                UIManager:show(SpinWidget:new{
                    title_text = _("Misses allowed"),
                    info_text = _("How many blocked taps restart the level. 0 means no limit."),
                    value = self.misses_allowed,
                    value_min = 0,
                    value_max = 9,
                    default_value = 3,
                    callback = function(spin)
                        self.misses_allowed = spin.value
                        G_reader_settings:saveSetting("arrowpuzzle_misses", spin.value)
                        self:say()
                        UIManager:setDirty(self, "ui")
                    end,
                })
            end),
            item(_("Back to level 1"), function() self:goToLevel(1) end),
        },
    }
    UIManager:show(dialog)
end

-- The board is shaped to the screen, so a turned screen needs a new one.
function PuzzleScreen:onSetRotationMode()
    UIManager:nextTick(function()
        self:init()
        UIManager:setDirty(self, "full")
    end)
end

function PuzzleScreen:onShow()
    UIManager:setDirty(self, "full")
end

local ArrowPuzzle = WidgetContainer:extend{
    name = "arrowpuzzle",
    is_doc_only = false,
}

function ArrowPuzzle:init()
    self.ui.menu:registerToMainMenu(self)
end

function ArrowPuzzle:addToMainMenu(menu_items)
    menu_items.arrow_puzzle = {
        text = _("Arrow puzzle"),
        sorting_hint = "more_tools",
        callback = function()
            UIManager:show(PuzzleScreen:new{})
        end,
    }
end

return ArrowPuzzle
