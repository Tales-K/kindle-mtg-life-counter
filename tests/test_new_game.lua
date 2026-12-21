local H = require("helper")
local NG = require("core.new_game")
local NGL = require("core.new_game_layout")

H.test("new game: starts on the last count and seating, life always 40", function()
    local s = NG.new(3, "sides")
    H.eq({ s.players, s.life, s.seating }, { 3, 40, "sides" })
    s = NG.new(nil, nil)
    H.eq({ s.players, s.life, s.seating }, { 4, 40, "rows" })
    s = NG.new(9, "circle")
    H.eq({ s.players, s.seating }, { 4, "rows" })
end)

H.test("new game: taps change the selection; tapping the selected option changes nothing", function()
    local s = NG.new(4, "rows")
    H.eq(NG.tap(s, { section = "players", value = 5 }), "changed")
    H.eq(s.players, 5)
    H.eq(NG.tap(s, { section = "players", value = 5 }), nil)
    H.eq(NG.tap(s, { section = "life", value = 20 }), "changed")
    H.eq(s.life, 20)
    H.eq(NG.tap(s, { section = "life", value = 30 }), nil)
    H.eq(s.life, 20)
    H.eq(NG.tap(s, nil), nil)
end)

H.test("new game: table layout only answers with 4 players", function()
    local s = NG.new(5, "rows")
    H.eq(NG.seating_enabled(s), false)
    H.eq(NG.tap(s, { section = "seating", value = "sides" }), nil)
    H.eq(s.seating, "rows")
    NG.tap(s, { section = "players", value = 4 })
    H.eq(NG.seating_enabled(s), true)
    H.eq(NG.tap(s, { section = "seating", value = "sides" }), "changed")
    H.eq(s.seating, "sides")
end)

H.test("new game: back and start pass through", function()
    local s = NG.new(4, "rows")
    H.eq(NG.tap(s, { id = "back" }), "back")
    H.eq(NG.tap(s, { id = "start" }), "start")
end)

H.test("new game: Game.new arguments (sides only with 4 players)", function()
    local s = NG.new(4, "sides")
    H.eq({ NG.game_args(s) }, { 4, 40, "sides" })
    NG.tap(s, { section = "players", value = 6 })
    NG.tap(s, { section = "life", value = 20 })
    H.eq({ NG.game_args(s) }, { 6, 20 })
    s = NG.new(4, "rows")
    H.eq({ NG.game_args(s) }, { 4, 40 })
end)

local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function all_rects(l)
    local out = { l.title, l.back, l.start }
    for _, name in ipairs({ "players", "life", "seating" }) do
        local s = l.sections[name]
        out[#out + 1] = s.title
        for _, o in ipairs(s.options) do out[#out + 1] = o end
    end
    return out
end

H.test("new game layout: everything on screen, nothing overlaps, targets at least 110 px tall", function()
    for _, size in ipairs({ { 1072, 1448 }, { 758, 1024 } }) do
        for _, mode in ipairs({ "row", "stacked" }) do
            local w, h = size[1], size[2]
            local l = NGL.compute(w, h, { buttons = mode })
            local rects = all_rects(l)
            for i, r in ipairs(rects) do
                H.eq(r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= h, true)
                for j = i + 1, #rects do H.eq(overlap(r, rects[j]), false) end
            end
            if w == 1072 then
                for _, r in ipairs({ l.back, l.start }) do H.eq(r.h >= 110, true) end
                for _, name in ipairs({ "players", "life", "seating" }) do
                    for _, o in ipairs(l.sections[name].options) do H.eq(o.h >= 110, true) end
                end
            end
        end
    end
end)

H.test("new game layout: options in order, sections top to bottom, buttons at the bottom", function()
    local l = NGL.compute(1072, 1448)
    local vals = {}
    for i, o in ipairs(l.sections.players.options) do vals[i] = o.value end
    H.eq(vals, { 2, 3, 4, 5, 6 })
    H.eq({ l.sections.life.options[1].value, l.sections.life.options[2].value }, { 20, 40 })
    H.eq({ l.sections.seating.options[1].value, l.sections.seating.options[2].value }, { "rows", "sides" })
    H.eq(l.sections.players.title.y < l.sections.life.title.y, true)
    H.eq(l.sections.life.title.y < l.sections.seating.title.y, true)
    H.eq(l.back.x < l.start.x and l.back.y == l.start.y, true)
    local s = NGL.compute(1072, 1448, { buttons = "stacked" })
    H.eq(s.start.y < s.back.y and s.start.w == s.back.w, true)
end)

H.test("new game layout: hit finds every option and button, nothing in the gaps", function()
    local l = NGL.compute(1072, 1448)
    for _, name in ipairs({ "players", "life", "seating" }) do
        for _, o in ipairs(l.sections[name].options) do
            H.eq(NGL.hit(l, o.x + 1, o.y + 1), { section = name, value = o.value })
            H.eq(NGL.hit(l, o.x + o.w - 1, o.y + o.h - 1), { section = name, value = o.value })
        end
        local t = l.sections[name].title
        H.eq(NGL.hit(l, t.x + 5, t.y + 5), nil)
    end
    H.eq(NGL.hit(l, l.back.x + 2, l.back.y + 2), { id = "back" })
    H.eq(NGL.hit(l, l.start.x + l.start.w - 2, l.start.y + 2), { id = "start" })
    local a, b = l.sections.players.options[1], l.sections.players.options[2]
    H.eq(NGL.hit(l, a.x + a.w + math.floor((b.x - a.x - a.w) / 2), a.y + 5), nil)
    H.eq(NGL.hit(l, 2, 2), nil)
end)
