local H = require("helper")
local Quips = require("core.quips")

local function first() return 1 end

H.test("quips: 37 lines, the owner's list, none empty", function()
    H.eq(#Quips.LINES, 37)
    H.eq(Quips.LINES[1], "Dica: Mulligan existe por um motivo.")
    H.eq(Quips.LINES[37], "Quem sabe vamos embora?")
    for _, l in ipairs(Quips.LINES) do H.eq(#l > 0, true) end
end)

H.test("quips: nothing before 5 s at zero, the line after", function()
    local q = Quips.new({}, first)
    H.eq(q:text(1, 0, 100), nil)
    H.eq(q:text(1, 0, 104.9), nil)
    H.eq(q:text(1, -2, 105), Quips.LINES[1])
end)

H.test("quips: back above zero inside the 5 s cancels and spends no line", function()
    local assigned = {}
    local q = Quips.new(assigned, first)
    q:text(1, 0, 100)
    H.eq(q:text(1, 3, 103), nil)
    H.eq(next(assigned), nil)
    -- de novo a zero: os 5 s contam do zero
    H.eq(q:text(1, 0, 110), nil)
    H.eq(q:text(1, 0, 114), nil)
    H.eq(q:text(1, 0, 115), Quips.LINES[1])
end)

H.test("quips: gaining life hides it at once; back to zero shows the same line after 5 s", function()
    local seq = { 7, 20 }
    local n = 0
    local q = Quips.new({}, function() n = n + 1; return seq[n] end)
    q:text(1, 0, 0)
    local line = q:text(1, 0, 5)
    H.eq(line ~= nil, true)
    H.eq(q:text(1, 1, 6), nil)
    H.eq(q:text(1, 0, 7), nil)
    H.eq(q:text(1, 0, 12), line)
end)

H.test("quips: every line can come out, and players in one game never repeat", function()
    local seen = {}
    for pick = 1, 37 do
        local q = Quips.new({}, function(m) return math.min(pick, m) end)
        q:text(1, 0, 0)
        seen[q:text(1, 0, 5)] = true
    end
    local count = 0
    for _ in pairs(seen) do count = count + 1 end
    H.eq(count, 37)
    local q = Quips.new({}, first)
    for i = 1, 6 do q:text(i, 0, 0) end
    local used = {}
    for i = 1, 6 do
        local l = q:text(i, 0, 5)
        H.eq(used[l], nil)
        used[l] = true
    end
end)

H.test("quips: next_due says when a waiting line is due", function()
    local q = Quips.new({}, first)
    H.eq(q:next_due(100), nil)
    q:text(2, 0, 100)
    H.eq(q:next_due(101), 105)
    q:text(2, 0, 105)
    H.eq(q:next_due(106), nil)
end)

H.test("quips: a line kept in the saved game is reused", function()
    local q = Quips.new({ [3] = 12 }, first)
    q:text(3, 0, 0)
    H.eq(q:text(3, 0, 5), Quips.LINES[12])
end)
