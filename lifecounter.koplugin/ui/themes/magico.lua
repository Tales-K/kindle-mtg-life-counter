-- Tema Magico: implementa design/themes/04-magico (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "magico",
    fonts = {
        regular = "fonts/P052-Roman.otf",         -- zeros dos quadradinhos
        bold = "fonts/URWBookman-Demi.otf",       -- botoes
        number = "fonts/URWBookman-Demi.otf",     -- vida e numeros
        italic = "fonts/P052-Italic.otf",         -- rotulos de secao, "voce", legendas
        title = "fonts/P052-Bold.otf",            -- inscricao do selo, "SAMV", MENU
    },
}

return T
