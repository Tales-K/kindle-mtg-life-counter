local H = require("helper")
local TL = require("core.theme_layout")

H.test("theme picker layout: seven options and Back on screen, top to bottom, at least 110 px tall", function()
    for _, size in ipairs({ { 1072, 1448 }, { 758, 1024 } }) do
        local w, h = size[1], size[2]
        local l = TL.compute(7, w, h)
        H.eq(#l.options, 7)
        local prev = l.title
        for _, r in ipairs(l.options) do
            H.eq(r.y >= prev.y + prev.h, true)
            if w == 1072 then H.eq(r.h >= 110, true) end
            prev = r
        end
        H.eq(l.back.y >= prev.y + prev.h, true)
        H.eq(l.back.y + l.back.h <= h, true)
    end
end)

H.test("theme picker layout: hit returns the option index or back", function()
    local l = TL.compute(7, 1072, 1448)
    for i, r in ipairs(l.options) do
        H.eq(TL.hit(l, r.x + 1, r.y + 1), { index = i })
        H.eq(TL.hit(l, r.x + r.w - 1, r.y + r.h - 1), { index = i })
    end
    H.eq(TL.hit(l, l.back.x + 3, l.back.y + 3), { id = "back" })
    H.eq(TL.hit(l, 536, l.title.y + 5), nil)
end)
