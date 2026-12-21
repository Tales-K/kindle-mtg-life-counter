-- Tema Enriquecido: implementa design/themes/05-enriquecido (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "enriquecido",
    fonts = {
        regular = "fonts/Lato-Regular.ttf",
        bold = "fonts/URWBookman-Demi.otf",       -- titulos, botoes, nomes, "voce"
        number = "fonts/C059-Bold.otf",           -- vida, quadradinhos, "SAMV", tempo
        italic = "fonts/URWBookman-DemiItalic.otf", -- "MTG Life Counter", "duelo"
        black = "fonts/Lato-Black.ttf",           -- lema, selo "v28 disponivel"
    },
}

return T
