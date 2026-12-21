-- Geometria da tela inicial (igual em todos os temas; o tema so pinta). Parte pura.
-- De cima para baixo: cabecalho com o logo (35% a 45% da altura, o tema escolhe), as linhas
-- (Continuar, Nova partida, Atualizar, Tema, Idioma, Sair; cada uma com um id) e o rodape.
local SL = {}

SL.MIN_HEADER, SL.MAX_HEADER, SL.DEFAULT_HEADER = 0.35, 0.45, 0.38
SL.MIN_ROW = 110 / 1448 -- altura minima de uma linha, em fracao da altura (alvo de toque)

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- ids: lista dos ids das linhas, na ordem. opts.header: fracao da altura para o cabecalho;
-- opts.margin: margem lateral em fracao da largura (0,03 a 0,12; padrao 0,08).
function SL.compute(ids, w, h, opts)
    opts = opts or {}
    local n = #ids
    local margin = math.floor(w * clamp(opts.margin or 0.08, 0.03, 0.12))
    local footer_h = math.floor(h * 0.035)
    local footer = { x = 0, y = h - footer_h - math.floor(h * 0.008), w = w, h = footer_h }
    local gap = math.floor(h * 0.011)
    local row_max, row_min = math.floor(h * 0.09), math.ceil(h * SL.MIN_ROW)
    local bottom = footer.y - math.floor(h * 0.008)
    local header_h = math.floor(h * clamp(opts.header or SL.DEFAULT_HEADER, SL.MIN_HEADER, SL.MAX_HEADER))
    -- Se o cabecalho pedido deixar as linhas baixas demais, ele encolhe (nunca abaixo do minimo).
    local need = n * row_min + math.max(0, n - 1) * gap + gap
    if bottom - header_h < need then header_h = math.max(math.floor(h * SL.MIN_HEADER), bottom - need) end
    local header = { x = 0, y = 0, w = w, h = header_h }
    local top = header_h + gap
    local rh = n > 0 and math.floor((bottom - top - (n - 1) * gap) / n) or 0
    if rh > row_max then rh = row_max end
    -- O bloco de linhas fica centrado no espaco entre o cabecalho e o rodape.
    local block = n * rh + math.max(0, n - 1) * gap
    local y = top + math.floor((bottom - top - block) / 2)
    local rows = {}
    for i, id in ipairs(ids) do
        rows[i] = { id = id, x = margin, y = y, w = w - 2 * margin, h = rh }
        y = y + rh + gap
    end
    return { header = header, rows = rows, footer = footer, w = w, h = h }
end

-- Id da linha no ponto (x, y), ou nil.
function SL.hit(layout, x, y)
    for _, r in ipairs(layout.rows) do
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return r.id end
    end
    return nil
end

return SL
