local H = require("helper")
local SL = require("core.start_layout")

local ALL = { "continue", "new", "update", "theme", "language", "exit" }

local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

H.test("start layout: header 35-45% of the height, then the rows, then the footer, nothing overlaps", function()
    for _, ratio in ipairs({ 0.3, 0.35, 0.38, 0.42, 0.45, 0.6 }) do
        for _, ids in ipairs({ ALL, { "new", "update", "theme", "language", "exit" } }) do
            local l = SL.compute(ids, 1072, 1448, { header = ratio })
            H.eq(l.header.y, 0)
            H.eq(l.header.h >= math.floor(1448 * 0.35) and l.header.h <= math.floor(1448 * 0.45), true)
            H.eq(#l.rows, #ids)
            local prev = l.header
            for i, r in ipairs(l.rows) do
                H.eq(r.id, ids[i])
                H.eq(r.y >= prev.y + prev.h, true)
                H.eq(r.h >= 110, true)
                H.eq(r.x > 0 and r.x + r.w < 1072, true)
                prev = r
            end
            H.eq(overlap(prev, l.footer), false)
            H.eq(l.footer.y + l.footer.h <= 1448, true)
        end
    end
end)

H.test("start layout: the theme's header ratio is used when the rows still fit", function()
    H.eq(SL.compute(ALL, 1072, 1448, { header = 0.4 }).header.h, math.floor(1448 * 0.4))
    H.eq(SL.compute(ALL, 1072, 1448).header.h, math.floor(1448 * SL.DEFAULT_HEADER))
end)

H.test("start layout: hit returns the id of the row under the point, nil elsewhere", function()
    local l = SL.compute(ALL, 1072, 1448)
    for _, r in ipairs(l.rows) do
        H.eq(SL.hit(l, r.x + 1, r.y + 1), r.id)
        H.eq(SL.hit(l, r.x + r.w - 1, r.y + r.h - 1), r.id)
    end
    H.eq(SL.hit(l, 536, 100), nil)
    H.eq(SL.hit(l, 2, l.rows[1].y + 5), nil)
    H.eq(SL.hit(l, 536, l.rows[1].y + l.rows[1].h + 1), nil)
end)
