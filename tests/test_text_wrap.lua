local H = require("helper")
local Text = require("core.text")

-- Largura de mentira: 10 px por letra no tamanho 10 (escala com o tamanho).
local function measure(s, px) return #s * px end

H.test("text: wrap breaks on spaces and keeps every word", function()
    H.eq(Text.wrap("Talvez Magic nao seja pra ti.", 130, function(s) return measure(s, 10) end),
        { "Talvez Magic", "nao seja pra", "ti." })
end)

H.test("text: fit_lines picks the biggest size whose lines fit the box", function()
    local px, lines = Text.fit_lines("aa bb cc dd", 100, 60, measure, 1.2, 40, 6)
    -- 20 px: "aa bb" tem 100 de largura; 2 linhas x 24 = 48 <= 60
    H.eq(px, 20)
    H.eq(lines, { "aa bb", "cc dd" })
end)

H.test("text: fit_lines stops at the minimum size", function()
    local px = Text.fit_lines("palavragrande", 10, 10, measure, 1.2, 40, 6)
    H.eq(px, 6)
end)
