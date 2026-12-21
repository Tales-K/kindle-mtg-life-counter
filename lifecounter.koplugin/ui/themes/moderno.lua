-- Tema Moderno: implementa design/themes/02-moderno (mockups e NOTAS.md no checkout principal).
-- Por enquanto so as fontes do tema; o resto vem de ui/themes/base.lua (ver a API la).
local Base = require("ui/themes/base")

local T = Base:extend{
    id = "moderno",
    fonts = {
        regular = "fonts/Lato-Regular.ttf",
        bold = "fonts/Lato-Bold.ttf",       -- legendas, rotulos
        number = "fonts/Lato-Black.ttf",    -- vida e numeros
        geo = "fonts/URWGothic-Demi.otf",   -- titulos e botoes em MAIUSCULAS
    },
}

return T
