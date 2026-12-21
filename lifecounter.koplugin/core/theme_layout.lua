-- Geometria da tela de temas: titulo, uma opcao por tema (de cima para baixo) e Voltar. Parte pura.
local TL = {}

function TL.compute(n, w, h)
    local margin = math.floor(w * 0.08)
    local title = { x = 0, y = math.floor(h * 0.025), w = w, h = math.floor(h * 0.08) }
    local gap = math.floor(h * 0.01)
    local back_h = math.floor(h * 0.08)
    local back = { x = margin, y = h - math.floor(h * 0.025) - back_h, w = w - 2 * margin, h = back_h }
    local top = title.y + title.h + gap
    local bottom = back.y - 2 * gap
    local oh = math.min(math.floor(h * 0.11), math.floor((bottom - top - (n - 1) * gap) / n))
    local block = n * oh + (n - 1) * gap
    local y = top + math.floor((bottom - top - block) / 2)
    local options = {}
    for i = 1, n do
        options[i] = { x = margin, y = y, w = w - 2 * margin, h = oh }
        y = y + oh + gap
    end
    return { title = title, options = options, back = back, w = w, h = h }
end

local function inside(r, x, y)
    return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
end

-- { index = i } (opcao i), { id = "back" } ou nil.
function TL.hit(layout, x, y)
    for i, r in ipairs(layout.options) do
        if inside(r, x, y) then return { index = i } end
    end
    if inside(layout.back, x, y) then return { id = "back" } end
    return nil
end

return TL
