-- Tema Fantastico: implementa design/themes/01-fantastico (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "fantastico",
    fonts = {
        regular = "fonts/P052-Roman.otf",
        bold = "fonts/P052-Bold.otf",     -- titulos, botoes, nomes
        number = "fonts/C059-Bold.otf",   -- vida, dano, veneno, 2..6, 20/40
        italic = "fonts/P052-Italic.otf",
    },
}

return T
