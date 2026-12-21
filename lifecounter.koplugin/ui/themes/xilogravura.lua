-- Tema Xilogravura: implementa design/themes/06-xilogravura (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "xilogravura",
    fonts = {
        regular = "fonts/C059-Roman.otf",         -- os "0" e "English"
        bold = "fonts/C059-Bold.otf",             -- botoes, rotulos, caixinhas
        number = "fonts/C059-Bold.otf",           -- vida
        brand = "fonts/URWBookman-Demi.otf",      -- "SAMV", "NOVA PARTIDA"
    },
}

return T
