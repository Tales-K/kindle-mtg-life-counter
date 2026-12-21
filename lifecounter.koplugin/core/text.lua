-- Texto UTF-8 para os temas (sem KOReader): letras uma a uma e MAIUSCULAS com acentos.
local Text = {}

-- Letras (caracteres UTF-8) do texto, em ordem.
function Text.chars(s)
    local t = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

-- Minuscula -> maiuscula acentuadas do portugues (string.upper so mexe no ASCII).
Text.UP = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í",
            ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ü"] = "Ü", ["ç"] = "Ç" }

local is_up = {}
for _, u in pairs(Text.UP) do is_up[u] = true end

function Text.upper(s)
    return (s:upper():gsub("\195[\128-\191]", function(c) return Text.UP[c] or c end))
end

-- Uma letra e maiuscula (ASCII ou acentuada do portugues)?
function Text.is_upper(ch)
    return ch:match("^%u$") ~= nil or is_up[ch] == true
end

return Text
