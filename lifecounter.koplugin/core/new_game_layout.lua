-- Geometria da tela Nova partida (uma tela so, sem rolagem). Parte pura.
-- De cima para baixo: titulo; secao Jogadores (2..6 lado a lado); secao Vida inicial (20 | 40);
-- secao Mesa de 4 (duas previas: duas fileiras | um de cada lado); Voltar e Comecar.
-- opts.buttons: "row" (Voltar | Comecar lado a lado, padrao) ou "stacked" (Comecar em cima, largo,
-- e Voltar embaixo). Cada secao tem o retangulo do titulo e um por opcao.
local NG = require("core.new_game")

local NGL = {}

local function row(values, x, y, w, h, gap)
    local n = #values
    local ow = math.floor((w - (n - 1) * gap) / n)
    local out = {}
    for i, v in ipairs(values) do
        out[i] = { value = v, x = x + (i - 1) * (ow + gap), y = y, w = ow, h = h }
    end
    return out
end

function NGL.compute(w, h, opts)
    opts = opts or {}
    local stacked = opts.buttons == "stacked"
    local margin = math.floor(w * 0.06)
    local cw = w - 2 * margin
    local gap = math.floor(w * 0.02)
    local title = { x = 0, y = math.floor(h * 0.02), w = w, h = math.floor(h * 0.085) }
    local st_h = math.floor(h * 0.042)     -- titulo de secao
    local vgap = math.floor(h * 0.012)
    local opt_h = math.floor(h * 0.1)       -- 2..6 e 20 | 40
    local back, start
    local bottom = h - math.floor(h * 0.025)
    if stacked then
        local bh, sh = math.ceil(h * 0.077), math.floor(h * 0.095)
        back = { x = margin, y = bottom - bh, w = cw, h = bh }
        start = { x = margin, y = back.y - vgap - sh, w = cw, h = sh }
    else
        local bh = math.floor(h * 0.1)
        local bw = math.floor((cw - gap) * 0.36)
        back = { x = margin, y = bottom - bh, w = bw, h = bh }
        start = { x = margin + bw + gap, y = back.y, w = cw - bw - gap, h = bh }
    end
    -- Altura das previas da mesa: o que sobra ate os botoes, no maximo 30% da altura; a sobra
    -- que ainda ficar e repartida entre os espacos das secoes.
    local fixed = title.y + title.h + vgap + 3 * (st_h + math.floor(vgap / 2)) + 2 * (opt_h + vgap) + 2 * vgap
    local avail = start.y - fixed
    local seat_h = math.min(math.floor(h * 0.3), avail)
    local extra = math.floor((avail - seat_h) / 4)
    local y = title.y + title.h + vgap + extra
    local sections = {}
    local function section(name, values, oh)
        local s = { title = { x = margin, y = y, w = cw, h = st_h } }
        y = y + st_h + math.floor(vgap / 2)
        s.options = row(values, margin, y, cw, oh, gap)
        y = y + oh + vgap + extra
        sections[name] = s
    end
    section("players", NG.PLAYERS, opt_h)
    section("life", NG.LIVES, opt_h)
    section("seating", NG.SEATINGS, seat_h)
    return { title = title, sections = sections, back = back, start = start, w = w, h = h }
end

local function inside(r, x, y)
    return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
end

-- { section = "players"|"life"|"seating", value = ... }, { id = "back"|"start" } ou nil.
-- Nao sabe se a mesa esta ativa: quem decide e core/new_game (NG.tap).
function NGL.hit(layout, x, y)
    for _, name in ipairs({ "players", "life", "seating" }) do
        for _, o in ipairs(layout.sections[name].options) do
            if inside(o, x, y) then return { section = name, value = o.value } end
        end
    end
    if inside(layout.back, x, y) then return { id = "back" } end
    if inside(layout.start, x, y) then return { id = "start" } end
    return nil
end

return NGL
