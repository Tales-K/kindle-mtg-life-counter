-- Largura e altura de um PNG lidas do cabecalho (sem decodificar a imagem). Parte pura.
local Png = {}

local SIGNATURE = "\137PNG\r\n\26\n"

-- data: o conteudo do arquivo (basta o comeco: 24 bytes). Devolve w, h ou nil.
function Png.size(data)
    if type(data) ~= "string" or #data < 24 or data:sub(1, 8) ~= SIGNATURE or data:sub(13, 16) ~= "IHDR" then
        return nil
    end
    local function u32(i)
        local a, b, c, d = data:byte(i, i + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    return u32(17), u32(21)
end

return Png
