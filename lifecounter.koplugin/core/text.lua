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

-- Quebra o texto em linhas de ate max_w (width(s) = largura do trecho); palavra maior que a
-- linha fica sozinha nela.
function Text.wrap(s, max_w, width)
    local lines, cur = {}, nil
    for word in s:gmatch("%S+") do
        local try = cur and (cur .. " " .. word) or word
        if cur and width(try) > max_w then
            lines[#lines + 1] = cur
            cur = word
        else
            cur = try
        end
    end
    if cur then lines[#lines + 1] = cur end
    return lines
end

-- Maior tamanho (de max_px ate min_px) em que o texto quebrado cabe na caixa w x h; altura da
-- linha = px * line_ratio; measure(s, px) = largura. Devolve px e as linhas.
function Text.fit_lines(s, w, h, measure, line_ratio, max_px, min_px)
    local lines
    for px = math.floor(max_px), math.ceil(min_px), -1 do
        lines = Text.wrap(s, w, function(t) return measure(t, px) end)
        local ok = #lines * px * line_ratio <= h
        for _, l in ipairs(lines) do if measure(l, px) > w then ok = false end end
        if ok then return px, lines end
    end
    local px = math.ceil(min_px)
    return px, Text.wrap(s, w, function(t) return measure(t, px) end)
end

return Text
