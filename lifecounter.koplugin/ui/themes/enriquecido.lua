-- Tema Enriquecido: implementa design/themes/05-enriquecido (o vale da SAMV com vida; mockups e
-- NOTAS.md no checkout principal). Nas telas de menu, o vale em cinza; na partida, cada painel e um
-- pedaco do vale (ceu e montanhas em cima, rio embaixo) que muda de estacao com a vida:
-- primavera (> 75% da vida inicial), verao (> 45%), outono (> 25%), inverno; noite com a caveira.
-- Imagens em assets/enriquecido/ (tools/theme_assets/enriquecido, a partir de tools/ do design):
--   valley.png, header.png, river_foot.png   telas de menu (cinza)
--   sky_<estacao>_<w>x<h>.png                ceu do painel em fileiras, por largura (1 bit)
--   sky_<estacao>_x.png, mini_<estacao>.png  mesa em X: ponta dos triangulos e vinheta lateral (1 bit)
--   waves(_w).png, lily(_n).png, mountain(_w).png   ondas, vitoria-regia, icone do MENU (1 bit)
-- Na partida tudo e preto e branco chapado: sem hachura (o modo rapido do e-ink faz moire).
local Blitbuffer = require("ffi/blitbuffer")
local Base = require("ui/themes/base")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Images = require("ui/images")
local Pure = require("ui/pure")

local BLACK, WHITE, GRAY, DARK_GRAY = Base.BLACK, Base.WHITE, Base.GRAY, Base.DARK_GRAY
local LIGHT = Blitbuffer.Color8(0xBB)
local TH = { threshold = 128 }

local function rnd(v) return math.floor(v + 0.5) end

local T = Base:extend{
    id = "enriquecido",
    fonts = {
        regular = "fonts/Lato-Regular.ttf",
        bold = "fonts/URWBookman-Demi.otf",       -- titulos, botoes, nomes, "voce"
        number = "fonts/C059-Bold.otf",           -- vida, quadradinhos, "SAMV", tempo
        plain = "fonts/C059-Roman.otf",           -- zeros dos quadradinhos
        italic = "fonts/URWBookman-DemiItalic.otf", -- "MTG Life Counter", "duelo"
        black = "fonts/Lato-Black.ttf",           -- lema, selo "v28 disponivel"
    },
    header_ratio = 0.45,
    menu_margin = 0.065,
    menu_refresh = "full",
}

---------------------------------------------------------------------------------------------------
-- Preto e branco puros (ui/pure): o texto do KOReader sai com borda suavizada (cinza); na tela de
-- jogo cada buffer desenhado passa por bw no fim; bw_region desenha numa copia do pedaco da tela.
local bw = Pure.region
local function bw_region(bb, x, y, w, h, fn)
    Pure.on_copy(bb, { x = x, y = y, w = w, h = h }, 0, fn)
end

-- Estacao do painel pela vida em relacao a vida inicial.
function T.season(ctx)
    if ctx.out then return "noite" end
    local f = ctx.life / math.max(1, ctx.starting_life or 40)
    if f > 0.75 then return "primavera" end
    if f > 0.45 then return "verao" end
    if f > 0.25 then return "outono" end
    return "inverno"
end

-- Ondas do rio: tira horizontal (waves.png) cortada na largura pedida, centrada em cy.
function T:waves(bb, x, cy, w, white)
    local img = Images.get(self:asset(white and "waves_w.png" or "waves.png"), nil, nil, TH)
    if not img then return end
    local iw, ih = img:getWidth(), img:getHeight()
    w = math.min(math.floor(w), iw)
    if w > 0 then bb:alphablitFrom(img, math.floor(x), math.floor(cy - ih / 2), 0, 0, w, ih) end
end

-- Plaquinha com o nome ("P1"), ou a etiqueta "P1 comeca".
function T:plate(bb, ctx, x, cy, size, fg, bg, center)
    if ctx.starter then
        return Draw.badge(bb, x, cy, I18n.t("starts_badge", { player = ctx.label }), math.floor(size * 1.1), fg, bg, center and "center" or "left")
    end
    return T.tag(bb, ctx.label, x, cy, size, fg, bg, center)
end

-- Plaquinha arredondada com texto (etiqueta do jogador, ou o "-3" ao lado dela). Devolve a largura.
function T.tag(bb, text, x, cy, size, fg, bg, center)
    local tw = Draw.text_width(text, size, "bold")
    local padx, h = math.floor(size * 0.45), math.floor(size * 1.45)
    local w = tw + 2 * padx
    local r = { x = math.floor(center and x - w / 2 or x), y = math.floor(cy - h / 2), w = w, h = h }
    Draw.fill_round(bb, r, fg, math.floor(h * 0.25))
    local lw = math.max(3, rnd(size * 0.1))
    Draw.fill_round(bb, { x = r.x + lw, y = r.y + lw, w = r.w - 2 * lw, h = r.h - 2 * lw }, bg, math.floor(h * 0.25) - lw)
    Draw.text(bb, r.x + r.w / 2, cy, text, size, { bold = true, color = fg })
    return w
end

-- Vitoria-regia com a gota e o numero do veneno.
function T:lily(bb, cx, cy, w, poison, night)
    local h = rnd(w * 108 / 132)
    self:image(bb, night and "lily_n.png" or "lily.png", rnd(cx - w / 2), rnd(cy - h / 2), w, h, TH)
    local fg = night and WHITE or BLACK
    local s = h * 0.36
    Draw.drop(bb, cx - w * 0.17, cy - h * 0.04, s, fg)
    Draw.text(bb, cx + w * 0.14, cy - h * 0.02, tostring(poison), rnd(h * 0.42), { font = "number", color = fg })
end

-- Pedras do dano de comandante: borda grossa e numero em negrito quando > 0; "voce" cheio.
function T:cells(bb, ctx, fg, bg)
    local k = ctx.g.k
    local inset, radius = rnd(3 * k), rnd(14 * k)
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            Draw.fill_round(bb, r, fg, radius)
            Draw.text(bb, cx, cy, I18n.t("you"), math.min(28 * k, r.h * 0.42, r.w * 0.24), { bold = true, color = bg })
        else
            Draw.fill_round(bb, r, bg, radius)
            local v = c.value
            if v > 0 then
                Draw.border_round(bb, r, math.max(3, rnd(5 * k)), fg, radius)
                local digits = #tostring(v)
                Draw.text(bb, cx, cy, tostring(v), math.min(50 * k, r.h * 0.7, digits > 1 and r.w * 0.5 / (digits - 1) or r.w * 0.6),
                    { font = "number", color = fg })
            else
                Draw.border_round(bb, r, math.max(2, rnd(3 * k)), fg, radius)
                Draw.text(bb, cx, cy, "0", math.min(36 * k, r.h * 0.5), { font = "plain", color = fg })
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo: mesa em fileiras

local SKY_WIDTHS = { 1036, 500, 322 }

-- Faixa do ceu: imagem da largura exata, se houver; senao a mais proxima esticada.
function T:sky(bb, season, x, y, w, h)
    local name = string.format("sky_%s_%dx%d.png", season, w, h)
    if not Images.size(self:asset(name)) then
        local best = SKY_WIDTHS[1]
        for _, sw in ipairs(SKY_WIDTHS) do
            if math.abs(sw - w) < math.abs(best - w) then best = sw end
        end
        name = string.format("sky_%s_%dx155.png", season, best)
    end
    self:image(bb, name, x, y, w, h, TH)
end

function T:panel(bb, ctx)
    local g, pw, ph = ctx.g, ctx.w, ctx.h
    local k = g.k
    local night = ctx.out
    local fg, bg = BLACK, WHITE
    if night then fg, bg = WHITE, BLACK end
    bb:fill(bg)
    local b = g.border
    local lw = math.max(3, rnd(7 * k))
    local x0 = b.inset + lw + 4
    local sw = 2 * math.floor((pw - 1) / 2) - 2 * x0
    local sh = rnd(172 * k) - x0
    local sx = math.floor((pw - sw) / 2)
    self:sky(bb, T.season(ctx), sx, x0, sw, sh)
    local y1 = x0 + sh
    Draw.rect(bb, sx, y1, sw, math.max(3, rnd(4 * k)), fg)

    -- Rio: tres linhas de ondas atras da vitoria-regia e das pedras.
    local s = g.strip
    local yr = s.y - rnd(22 * k)
    Draw.rect(bb, sx, yr - rnd(4 * k), sw, math.max(2, rnd(3 * k)), fg)
    for _, y in ipairs({ yr + rnd(14 * k), s.y + s.h * 0.5, ph - x0 - rnd(16 * k) }) do
        self:waves(bb, sx, y, sw, night)
    end
    Draw.border_round(bb, { x = b.inset, y = b.inset, w = pw - 2 * b.inset, h = ph - 2 * b.inset }, lw, night and BLACK or fg, b.radius)
    if night then
        Draw.border_round(bb, { x = b.inset + lw + 2, y = b.inset + lw + 2, w = pw - 2 * (b.inset + lw + 2), h = ph - 2 * (b.inset + lw + 2) },
            2, WHITE, math.max(4, b.radius - lw - 2))
    end
    self:plate(bb, ctx, x0 + rnd(10 * k), x0 + rnd(36 * k), g.label.size, fg, bg)

    local i = g.icon
    local lily_w = math.min(rnd(124 * k), 2 * (i.cx - b.inset - lw))
    self:lily(bb, i.cx, i.cy, lily_w, ctx.poison, night)
    self:cells(bb, ctx, fg, bg)

    local gy = math.floor((y1 + yr) / 2)
    Draw.minus(bb, g.glyph.dx, gy, g.glyph.size, fg)
    Draw.plus(bb, pw - g.glyph.dx, gy, g.glyph.size, fg)
    local avail = yr - y1 - rnd(36 * k)
    local px = math.floor(avail / Draw.cap("number"))
    if ctx.out and ctx.quip then
        Base.quip_panel(bb, Base.quip_rows_area(ctx, g.glyph.dx, g.glyph.size, y1 + rnd(14 * k), yr - rnd(14 * k)), ctx, fg,
            function(cx, cy, s) Draw.skull(bb, cx, cy, s, fg, bg) end, { ratio = 0.36 })
    elseif ctx.out then
        Draw.skull(bb, pw / 2, gy, math.min(g.skull, avail), fg, bg)
    else
        local txt = tostring(ctx.life)
        px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, avail, "number")
        Draw.text(bb, pw / 2, gy, txt, px, { font = "number", color = fg })
    end
    if ctx.delta then
        -- O numero ocupa a altura toda entre a paisagem e a faixa: o "-3" vai numa plaquinha a
        -- direita da etiqueta, em vez de em cima do numero.
        local size = g.label.size
        local lx = x0 + rnd(10 * k)
        local label_w = Draw.text_width(ctx.label, size, "bold") + 2 * math.floor(size * 0.45)
        T.tag(bb, ctx.delta, lx + label_w + rnd(size * 0.35), x0 + rnd(36 * k), size, fg, bg, false)
    end
    bw(bb)
end

-- Faixa do MENU: margens de rio, botao com a montanha e o tempo nas plaquinhas.
function T:center_bar(bb, c)
    bw_region(bb, c.x, c.y, c.w, c.h, function(t)
        local k = c.h / 86
        t:fill(WHITE)
        self:waves(t, 0, rnd(8 * k), c.w)
        self:waves(t, 0, c.h - rnd(9 * k), c.w)
        local bw_, pad = math.floor(250 * k), math.floor(8 * k)
        local btn = { x = math.floor((c.w - bw_) / 2), y = pad, w = bw_, h = c.h - 2 * pad }
        local r = math.floor(btn.h / 2)
        Draw.fill_round(t, btn, BLACK, r)
        local lw = math.max(3, rnd(5 * k))
        Draw.fill_round(t, { x = btn.x + lw, y = btn.y + lw, w = btn.w - 2 * lw, h = btn.h - 2 * lw }, WHITE, r - lw)
        local ih = rnd(btn.h * 0.62)
        local iw = rnd(ih * 120 / 84)
        local label = I18n.t("menu_button")
        local px = rnd(30 * k)
        local tw = Draw.text_width(label, px, "bold")
        local gap = rnd(14 * k)
        local x0 = btn.x + math.floor((btn.w - iw - gap - tw) / 2)
        self:image(t, "mountain.png", x0, rnd(c.h / 2 - ih / 2), iw, ih, TH)
        Draw.text(t, x0 + iw + gap, c.h / 2, label, px, { bold = true, align = "left" })
    end)
end

function T.clock_spots(self, kind, l)
    local spots = Base.clock_spots(self, kind, l)
    if kind ~= "sides" then
        for _, sp in ipairs(spots) do sp.pill = true end
    end
    return spots
end

-- Tempo: numa plaquinha com borda (fileiras) ou so o texto (mesa em X), na cor do fundo.
function T.clock(_, bb, sp, text)
    local t = Blitbuffer.new(sp.w, sp.h, bb:getType())
    t:blitFrom(bb, 0, 0, sp.x, sp.y, sp.w, sp.h)
    local dark = t:getPixel(math.floor(sp.w / 2), 1):getColor8().a < 128
    t = Draw.orient(t, (360 - sp.rotation) % 360)
    local w, h = t:getWidth(), t:getHeight()
    local fg = dark and WHITE or BLACK
    if sp.pill then
        local ph = math.floor(h * 0.66)
        local r = { x = 2, y = math.floor((h - ph) / 2), w = w - 4, h = ph }
        Draw.fill_round(t, r, BLACK, math.floor(ph / 2))
        Draw.fill_round(t, { x = r.x + 3, y = r.y + 3, w = r.w - 6, h = r.h - 6 }, WHITE, math.floor(ph / 2) - 3)
        fg = BLACK
    end
    Draw.text(t, w / 2, h / 2, text, sp.px, { font = "number", color = fg })
    t = Draw.orient(t, sp.rotation)
    bw(t)
    bb:blitFrom(t, sp.x, sp.y, 0, 0, sp.w, sp.h)
    t:free()
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo: mesa em X

function T:side_panel(bb, ctx)
    local g, uw, uh = ctx.g, ctx.w, ctx.h
    local k = g.k
    local night = ctx.out
    local fg, bg = BLACK, WHITE
    bb:fill(WHITE)
    if night then
        fg, bg = WHITE, BLACK
        Draw.trapezoid(bb, uw / 2, 0, uh, 0, uw / 2 + 1, BLACK)
    end
    local season = T.season(ctx)
    local lateral = ctx.seat == "left" or ctx.seat == "right"
    local n = g.number
    -- Ponta do triangulo (cima e baixo): a paisagem, entre o circulo do meio e o numero.
    if not lateral then
        local w, h = rnd(440 * k), rnd(150 * k)
        local y = n.y - rnd(16 * k) - h
        self:image(bb, string.format("sky_%s_x.png", season), rnd(uw / 2 - w / 2), y, w, h, TH)
        Draw.rect(bb, uw / 2 - w / 2, y + h, w, math.max(3, rnd(4 * k)), fg)
    end

    -- Faixa: borda, rio, vitoria-regia e pedras.
    local s = g.strip
    Draw.fill_round(bb, s, bg, s.radius)
    local inner = s.radius
    for _, f in ipairs({ 0.2, 0.5, 0.8 }) do
        self:waves(bb, s.x + inner, s.y + s.h * f, s.w - 2 * inner, night)
    end
    Draw.border_round(bb, s, math.max(3, rnd(5 * k)), fg, s.radius)
    local i = g.icon
    local lily_w = rnd(110 * k)
    self:lily(bb, i.cx, i.cy, lily_w, ctx.poison, night)
    self:cells(bb, ctx, fg, bg)
    if lateral then
        -- nome na ponta esquerda da faixa e uma vinheta da estacao na direita
        local left = i.cx - lily_w / 2 - s.x
        local size = rnd(40 * k)
        if ctx.delta then
            -- O "-3" vai numa plaquinha a direita da etiqueta (perto do numero ele ficaria por baixo
            -- do algarismo); as duas juntas ficam centradas no espaco antes da vitoria-regia.
            local pad = 2 * math.floor(size * 0.45)
            local gap = rnd(size * 0.35)
            local lw = Draw.text_width(ctx.label, size, "bold") + pad
            local total = lw + gap + Draw.text_width(ctx.delta, size, "bold") + pad
            local x0 = s.x + math.max(0, math.floor((left - total) / 2))
            self:plate(bb, ctx, x0, s.y + s.h / 2, size, fg, bg, false)
            T.tag(bb, ctx.delta, x0 + lw + gap, s.y + s.h / 2, size, fg, bg, false)
        else
            self:plate(bb, ctx, s.x + math.floor(left / 2), s.y + s.h / 2, size, fg, bg, true)
        end
        local mx = g.minimap.x + g.minimap.w + rnd(12 * k)
        local mw = s.x + s.w - rnd(14 * k) - mx
        local mh = s.h - rnd(24 * k)
        local vw = math.min(mw, rnd(mh * 230 / 150))
        if vw > 40 then
            local vh = rnd(vw * 150 / 230)
            local r = { x = mx + math.floor((mw - vw) / 2), y = s.y + math.floor((s.h - vh) / 2), w = vw, h = vh }
            self:image(bb, string.format("mini_%s.png", season), r.x, r.y, r.w, r.h, TH)
            Draw.border_round(bb, r, math.max(2, rnd(3 * k)), fg, 0)
        end
    else
        self:plate(bb, ctx, uw / 2, g.label.cy, g.label.size, fg, bg, true)
    end

    Draw.minus(bb, g.minus.cx, g.minus.cy, g.glyph, fg)
    Draw.plus(bb, g.plus.cx, g.plus.cy, g.glyph, fg)
    local number_px = g.skull / Draw.CAP
    if night and ctx.quip then
        Base.quip_panel(bb, Base.quip_sides_area(ctx, g.glyph), ctx, fg, function(cx, cy, s) Draw.skull(bb, cx, cy, s, fg, bg) end,
            { ratio = 0.4 })
    elseif night then
        Draw.skull(bb, uw / 2, g.gy, g.skull, fg, bg)
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        Draw.text(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta and not lateral then
        -- Em cima e embaixo a paisagem fica entre a etiqueta e o numero, sem espaco para o "-3":
        -- ele vai numa plaquinha igual, a direita da etiqueta (nos lados, ver acima).
        local size = g.label.size
        local label_w = Draw.text_width(ctx.label, size, "bold") + 2 * math.floor(size * 0.45)
        T.tag(bb, ctx.delta, uw / 2 + label_w / 2 + rnd(size * 0.35), g.label.cy, size, fg, bg, false)
    end
    bw(bb)
end

-- Rios ondulados no lugar das diagonais (borda preta, miolo branco, tracejado no meio) e o lago
-- do MENU no centro.
local river_cache = {}
local function river_rows(l)
    local key = l.w .. "x" .. l.h
    if river_cache[key] then return river_cache[key] end
    local k = l.w / 1072
    local amp, period = 9 * k, 150 * k
    local xs = {}
    for y = 0, l.h - 1 do
        xs[y] = (y + 0.5) * l.w / l.h + amp * math.sin(2 * math.pi * y / period)
    end
    river_cache[key] = xs
    return xs
end

function T:sides_decorate(bb, l)
    local k = l.w / 1072
    local hw, edge, dash = rnd(15 * k), math.max(3, rnd(4 * k)), math.max(2, rnd(3 * k))
    local seg = rnd(16 * k)
    local xs = river_rows(l)
    for y = 0, l.h - 1 do
        local on = math.floor(y / seg) % 2 == 0
        for _, x in ipairs({ xs[y], l.w - xs[y] }) do
            local x0 = math.floor(x - hw)
            bb:paintRect(x0, y, 2 * hw, 1, BLACK)
            bb:paintRect(x0 + edge, y, 2 * hw - 2 * edge, 1, WHITE)
            if on then bb:paintRect(math.floor(x - dash / 2), y, dash, 1, BLACK) end
        end
    end
    local m = l.menu
    local mk = m.r / 64
    Draw.ellipse(bb, m.cx, m.cy, m.r, m.r, BLACK)
    Draw.ellipse(bb, m.cx, m.cy, m.r - rnd(6 * mk), m.r - rnd(6 * mk), WHITE)
    -- tracejado por dentro da borda
    local rr = m.r - rnd(14 * mk)
    for j = 0, 23 do
        local a = 2 * math.pi * (j + 0.25) / 24
        Draw.rect(bb, m.cx + rr * math.cos(a) - 2, m.cy + rr * math.sin(a) - 2, math.max(4, rnd(5 * mk)), math.max(4, rnd(5 * mk)), BLACK)
    end
    local iw, ih = rnd(70 * mk), rnd(49 * mk)
    self:image(bb, "mountain.png", rnd(m.cx - iw / 2), rnd(m.cy - ih / 2 - 6 * mk), iw, ih, TH)
    self:waves(bb, rnd(m.cx - 30 * mk), rnd(m.cy + 26 * mk), rnd(60 * mk))
end

-- Sorteio: pedra branca de borda grossa (o resultado em preto cheio).
function T.dice(_, bb, r, text, final)
    bw_region(bb, r.x, r.y, r.w, r.h, function(t)
        local k = r.w / 240
        local fg, bg = BLACK, WHITE
        if final then fg, bg = WHITE, BLACK end
        local rad = math.floor(36 * k)
        Draw.fill_round(t, { x = 0, y = 0, w = r.w, h = r.h }, BLACK, rad)
        local a = rnd(9 * k)
        Draw.fill_round(t, { x = a, y = a, w = r.w - 2 * a, h = r.h - 2 * a }, WHITE, rad - a)
        local b2 = rnd(15 * k)
        Draw.fill_round(t, { x = b2, y = b2, w = r.w - 2 * b2, h = r.h - 2 * b2 }, BLACK, rad - b2)
        local c = rnd(19 * k)
        Draw.fill_round(t, { x = c, y = c, w = r.w - 2 * c, h = r.h - 2 * c }, bg, rad - c)
        Draw.text(t, r.w / 2, r.h / 2, text, 100 * k, { font = "number", color = fg })
    end)
end

function T:field(bb, ctx)
    Base.field(self, bb, ctx)
    local f = ctx.l.field
    local y = f.y + f.h - rnd(30 * ctx.k)
    self:waves(bb, f.x + rnd(30 * ctx.k), y, f.w - rnd(60 * ctx.k))
    bw(bb)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido)

-- Fundo branco; na tela inicial, o rio com os patos embaixo de tudo.
function T:menu_background(bb, w, h, screen)
    bb:paintRect(0, 0, w, h, WHITE)
    if screen == "start" then
        local fh = math.floor(72 * w / 1072)
        self:image(bb, "river_foot.png", 0, h - fh, w, fh)
    end
end

-- O vale com a faixa "SAMV"; embaixo, o lema e "MTG Life Counter · vN" (do rodape).
function T:start_header(bb, r)
    local text_h = math.floor(78 * r.w / 1072)
    self:image(bb, "valley.png", r.x, r.y, r.w, r.h - text_h)
    local cy = r.y + r.h - text_h + math.floor(text_h * 0.3)
    local px = math.floor(text_h * 0.3)
    local lema = "SOCIEDADE AMIGOS MAGIC DO VALE"
    local tw = T.spaced(bb, r.x + r.w / 2, cy, lema, px, "black", BLACK, 0.18)
    local lw = math.floor(r.w * 0.06)
    local gap = math.floor(px * 0.8)
    Draw.rect(bb, r.x + r.w / 2 - tw / 2 - gap - lw, cy - 2, lw, 4, BLACK)
    Draw.rect(bb, r.x + r.w / 2 + tw / 2 + gap, cy - 2, lw, 4, BLACK)
    self._sub_cy = r.y + r.h - math.floor(text_h * 0.22)
end

-- Texto com espaco entre as letras (track em fracao do tamanho), centrado em cx.
T.spaced = Draw.spaced_center

-- "MTG Life Counter · vN" logo abaixo do lema (o "SAMV" ja esta na faixa do vale).
function T:footer(bb, r, text)
    local cy = self._sub_cy or (r.y + r.h / 2)
    local name, ver = text:match("^SAMV (.-)%s*·%s*(.+)$")
    if not name then
        return Draw.text(bb, r.x + r.w / 2, cy, text, math.floor(r.h * 0.5), { font = "italic", color = DARK_GRAY })
    end
    local px = math.floor(r.h * 0.6)
    local vpx = math.floor(px * 0.75)
    local sep = " · " .. ver
    local w1 = Draw.text_width(name, px, "italic")
    local w2 = Draw.text_width(sep, vpx, "regular")
    local x0 = r.x + math.floor((r.w - w1 - w2) / 2)
    Draw.text(bb, x0, cy, name, px, { font = "italic", align = "left" })
    Draw.text(bb, x0 + w1, cy, sep, vpx, { font = "regular", color = DARK_GRAY, align = "left" })
end

-- Cabecalho com o vale e o titulo na faixa de pergaminho.
function T:screen_title(bb, r, text)
    local w = bb:getWidth()
    local h = math.floor(180 * w / 1072)
    self:image(bb, "header.png", 0, 0, w, h)
    local cy = math.floor(h * 0.6)
    local bwid = math.floor(w * 0.5)
    Draw.centered(bb, { x = math.floor((w - bwid) / 2), y = cy - math.floor(h * 0.2), w = bwid, h = math.floor(h * 0.4) },
        text, math.floor(h * 0.3), "bold")
end

-- Triangulo cheio apontando para a direita (icone de "continuar").
local function play(bb, cx, cy, s, color)
    local h = s
    for y = 0, h - 1 do
        local t = 1 - math.abs((y + 0.5) - h / 2) / (h / 2)
        Draw.rect(bb, cx - s * 0.35, cy - h / 2 + y, s * 0.8 * t, 1, color)
    end
end

-- Botao de cantos redondos e borda de 6 px; principal em preto; icone conforme o botao.
function T:menu_button(bb, r, text, state)
    state = state or {}
    local k = r.h / 120
    local rad = rnd(26 * k)
    local fg = BLACK
    if state.primary or state.selected then
        Draw.fill_round(bb, r, BLACK, rad)
        fg = WHITE
    elseif state.disabled then
        Draw.border_round(bb, r, 3, GRAY, rad)
        fg = GRAY
    else
        Draw.border_round(bb, r, math.max(3, rnd(6 * k)), BLACK, rad)
    end
    local px = math.floor(r.h * 0.42)
    local icon = (state.id == "continue" or state.id == "start") and "play" or (state.id == "back" and "back" or nil)
    local iw = icon and rnd(px * 1.1) or 0
    local gap = icon and rnd(px * 0.45) or 0
    local cy = r.y + r.h / 2
    local tw = Draw.text_width(text, px, "bold")
    local badge_w, bpx = 0, math.floor(px * 0.6)
    if state.badge then badge_w = Draw.text_width(state.badge, bpx, "black") + bpx + rnd(px * 0.5) end
    local total = iw + gap + tw + badge_w
    if total > r.w - 24 then
        px = math.floor(px * (r.w - 24 - iw - gap - badge_w) / tw)
        tw = Draw.text_width(text, px, "bold")
        total = iw + gap + tw + badge_w
    end
    local x0 = r.x + math.floor((r.w - total) / 2)
    if icon == "play" then
        local bgc = fg == WHITE and BLACK or WHITE
        Draw.ellipse(bb, x0 + iw / 2, cy, iw / 2, iw / 2, fg)
        play(bb, x0 + iw / 2 + iw * 0.06, cy, iw * 0.5, bgc)
    elseif icon == "back" then
        local t = math.max(4, rnd(iw * 0.16))
        for y = 0, rnd(iw * 0.4) do
            Draw.rect(bb, x0 + iw * 0.3 + y * 0.9, cy - y - t / 2, t, t, fg)
            Draw.rect(bb, x0 + iw * 0.3 + y * 0.9, cy + y - t / 2, t, t, fg)
        end
    end
    Draw.text(bb, x0 + iw + gap, cy, text, px, { font = "bold", color = fg, align = "left" })
    if state.badge then
        Draw.badge(bb, x0 + iw + gap + tw + rnd(px * 0.5) + bpx * 0.45, cy, state.badge, bpx, fg, fg == WHITE and BLACK or WHITE, "left", "black")
    end
end

-- Idiomas lado a lado: bandeira em cima, nome embaixo; o atual com borda grossa e nome em negrito.
function T.language(_, bb, r, active)
    local gap = math.floor(r.h * 0.16)
    local half = math.floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        Draw.border_round(bb, box, on and 7 or 3, on and BLACK or GRAY, math.floor(r.h * 0.2))
        local fh = math.floor(r.h * 0.48)
        Draw.flag(bb, lang, box.x + box.w / 2, box.y + math.floor(r.h * 0.37), fh)
        Draw.text(bb, box.x + box.w / 2, box.y + math.floor(r.h * 0.8), I18n.t("lang_" .. lang),
            math.floor(r.h * 0.2), { font = on and "black" or "regular", color = on and BLACK or DARK_GRAY })
    end
end

-- Icones dos titulos de secao: pinheiro, coracao, mesa.
local function tree(bb, cx, bot, h, color)
    Draw.trapezoid(bb, cx, bot - h, bot - h * 0.22, 0, h * 0.36, color)
    Draw.rect(bb, cx - h * 0.07, bot - h * 0.24, h * 0.14, h * 0.24, color)
end

local function section_icon(bb, id, cx, cy, s, color)
    if id == "players" then
        tree(bb, cx, cy + s / 2, s, color)
    elseif id == "life" then
        local r = s * 0.27
        Draw.ellipse(bb, cx - r * 0.95, cy - s * 0.12, r, r, color)
        Draw.ellipse(bb, cx + r * 0.95, cy - s * 0.12, r, r, color)
        Draw.trapezoid(bb, cx, cy - s * 0.1, cy + s * 0.45, s * 0.5, 0, color)
    else
        local r = { x = rnd(cx - s / 2), y = rnd(cy - s / 2), w = rnd(s), h = rnd(s) }
        Draw.box(bb, r, 3, color)
        for y = 0, r.h - 1 do
            local x = y * r.w / r.h
            Draw.rect(bb, r.x + x - 1, r.y + y, 3, 1, color)
            Draw.rect(bb, r.x + r.w - x - 2, r.y + y, 3, 1, color)
        end
    end
end

-- Icone, titulo em negrito e linha pontilhada ate a borda.
function T.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local px = math.floor(r.h * 0.6)
    local cy = r.y + math.floor(r.h * 0.5)
    local s = math.floor(r.h * 0.58)
    section_icon(bb, state.id, r.x + s / 2, cy, s, fg)
    local x = r.x + s + math.floor(px * 0.35)
    local tw = Draw.text_width(text, px, "bold")
    Draw.text(bb, x, cy, text, px, { bold = true, color = fg, align = "left" })
    local x1 = r.x + r.w
    if state.note then
        local npx = math.floor(px * 0.72)
        local nw = Draw.text_width(state.note, npx, "italic")
        Draw.text(bb, x1, cy, state.note, npx, { font = "italic", color = fg, align = "right" })
        x1 = x1 - nw - math.floor(px * 0.4)
    end
    local step = 7
    for dx = x + tw + math.floor(px * 0.4), x1 - 3, step do
        Draw.rect(bb, dx, cy + math.floor(px * 0.25), 3, 3, fg)
    end
end

-- 2..6: o numero e N pinheirinhos embaixo; o escolhido em preto.
function T.player_count(_, bb, r, n, selected)
    local rad = math.floor(r.h * 0.17)
    local fg = BLACK
    if selected then
        Draw.fill_round(bb, r, BLACK, rad)
        fg = WHITE
    else
        Draw.border_round(bb, r, 5, BLACK, rad)
    end
    Draw.text(bb, r.x + r.w / 2, r.y + math.floor(r.h * 0.36), tostring(n), math.floor(r.h * 0.56), { font = "number", color = fg })
    local th = math.floor(r.h * 0.2)
    local tw = math.floor(th * 0.78)
    local x0 = r.x + r.w / 2 - (n * tw) / 2 + tw / 2
    for j = 0, n - 1 do tree(bb, x0 + j * tw, r.y + math.floor(r.h * 0.86), th, fg) end
end

function T.life_option(_, bb, r, life, label, selected)
    local rad = math.floor(r.h * 0.17)
    local fg = BLACK
    if selected then
        Draw.fill_round(bb, r, BLACK, rad)
        fg = WHITE
    else
        Draw.border_round(bb, r, 5, BLACK, rad)
    end
    local px, lpx = math.floor(r.h * 0.62), math.floor(r.h * 0.22)
    local num = tostring(life)
    local nw = Draw.text_width(num, px, "number")
    local lw = Draw.text_width(label, lpx, "italic")
    local gap = math.floor(r.h * 0.18)
    local x0 = r.x + math.floor((r.w - nw - gap - lw) / 2)
    local cy = r.y + r.h / 2
    Draw.text(bb, x0, cy, num, px, { font = "number", color = fg, align = "left" })
    Draw.text(bb, x0 + nw + gap, cy + px * 0.2, label, lpx, { font = "italic", color = fg, align = "left" })
end

-- Carta do formato: a escolhida com borda grossa, nome em negrito e o selo de marcado.
function T:seating_option(bb, r, kind, label, selected, disabled)
    local on = selected and not disabled
    local color = disabled and GRAY or BLACK
    local rad = math.floor(r.w * 0.05)
    Draw.border_round(bb, r, on and 9 or 3, on and BLACK or (disabled and LIGHT or GRAY), rad)
    local ph = math.floor(r.h * 0.74)
    local pw = math.min(math.floor(ph * 1072 / 1448), r.w - 40)
    ph = math.floor(pw * 1448 / 1072)
    local s = { x = r.x + math.floor((r.w - pw) / 2), y = r.y + math.floor(r.h * 0.05), w = pw, h = ph }
    self:preview(bb, s, kind, color)
    Draw.text(bb, r.x + r.w / 2, s.y + s.h + math.floor((r.y + r.h - s.y - s.h) / 2), label,
        math.floor(r.h * 0.075), { font = on and "bold" or "regular", color = disabled and GRAY or BLACK })
    if on then
        local cr = math.floor(r.w * 0.055)
        local cx, cy = r.x + r.w - cr - math.floor(r.w * 0.06), r.y + cr + math.floor(r.w * 0.06)
        Draw.ellipse(bb, cx, cy, cr, cr, BLACK)
        local t = math.max(4, math.floor(cr * 0.24))
        for j = 0, math.floor(cr * 0.4) do
            Draw.rect(bb, cx - cr * 0.45 + j, cy + j * 0.9 - t / 2, t, t, WHITE)
        end
        for j = 0, math.floor(cr * 0.75) do
            Draw.rect(bb, cx - cr * 0.05 + j, cy + cr * 0.36 - j * 1.05 - t / 2, t, t, WHITE)
        end
    end
end

function T:theme_option(bb, r, name, selected)
    local k = r.h / 120
    local rad = rnd(26 * k)
    local fg = BLACK
    if selected then
        Draw.fill_round(bb, r, BLACK, rad)
        fg = WHITE
    else
        Draw.border_round(bb, r, math.max(3, rnd(6 * k)), BLACK, rad)
    end
    Draw.centered(bb, r, name, math.floor(r.h * 0.42), "bold", fg)
end

return T
