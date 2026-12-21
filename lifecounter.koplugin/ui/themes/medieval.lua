-- Tema Medieval: implementa design/themes/03-medieval (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "medieval",
    fonts = {
        regular = "fonts/C059-Roman.otf",         -- texto dos botoes, "voce", zeros
        bold = "fonts/P052-Bold.otf",             -- nomes P1..., botoes fortes
        number = "fonts/P052-Bold.otf",           -- vida e numeros
        italic = "fonts/C059-Italic.otf",
        brand = "fonts/URWBookman-Demi.otf",      -- "SAMV" na faixa
        script = "fonts/Z003-MediumItalic.otf",   -- capitulares, titulo "Nova partida"
    },
}

return T
