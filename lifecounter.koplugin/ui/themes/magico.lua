-- Tema Magico: implementa design/themes/04-magico (circulo de invocacao; mockups e NOTAS.md no
-- checkout principal). Ceu noturno e selo arcano nas telas de menu; na partida, cada jogador tem um
-- anel pontilhado com runas atras da vida, com o - e o + como nos do anel.
-- Imagens em assets/magico/ (geradas por um script fora do plugin a partir do gen.py do design):
--   header.png, band.png, fade.png  ceu, selo e reticula das telas de menu (cinza)
--   ring_<w>x<h>.png, ring_dead_*   anel do painel em fileiras, um por tamanho (1 bit)
--   xring.png, xring_w.png          circulo da mesa em X (1 bit; o branco vai sobre quem saiu)
--   veil.png                        faixa estrelada do MENU (1 bit)
--   star.png, star_w.png            estrela de quatro pontas
-- A geometria do anel (ring_geo) e a mesma do gerador: mudar uma, mudar a outra.
local Blitbuffer = require("ffi/blitbuffer")
local ffi = require("ffi")
local Base = require("ui/themes/base")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Images = require("ui/images")
local Sides = require("core.sides")

local BLACK, WHITE, GRAY, DARK_GRAY = Base.BLACK, Base.WHITE, Base.GRAY, Base.DARK_GRAY
local LIGHT = Blitbuffer.Color8(0xBB)
local MID = Blitbuffer.Color8(0x77)
local TH = { threshold = 128 }

local function rnd(v) return math.floor(v + 0.5) end

local T = Base:extend{
    id = "magico",
    fonts = {
        regular = "fonts/P052-Roman.otf",         -- zeros dos quadradinhos
        bold = "fonts/URWBookman-Demi.otf",       -- botoes, P1, voce
        number = "fonts/URWBookman-Demi.otf",     -- vida e numeros
        italic = "fonts/P052-Italic.otf",         -- rotulos de secao, "voce", legendas
        title = "fonts/P052-Bold.otf",            -- "SAMV", titulos, MENU
    },
    header_ratio = 0.45,
    menu_margin = 0.065,
    menu_refresh = "full",
    new_game_buttons = "stacked",
}

---------------------------------------------------------------------------------------------------
-- Preto e branco puros: o texto do KOReader sai com borda suavizada (cinza); na tela de jogo cada
-- buffer desenhado passa por aqui no fim. Byte a byte (8 bits, 8 bits + alfa, RGB24/32).
local LUT = ffi.new("uint8_t[256]")
for i = 0, 255 do LUT[i] = i < 128 and 0 or 255 end
local BYTEWISE = {
    [Blitbuffer.TYPE_BB8] = true, [Blitbuffer.TYPE_BB8A] = true,
    [Blitbuffer.TYPE_BBRGB24] = true, [Blitbuffer.TYPE_BBRGB32] = true,
}
local function bw(bb)
    if not BYTEWISE[bb:getType()] then return end
    local p = ffi.cast("uint8_t*", bb.data)
    for i = 0, tonumber(bb.stride) * bb.h - 1 do p[i] = LUT[p[i]] end
end
T.bw = bw

-- Desenha fn(t) sobre uma copia do pedaco (x, y, w, h) de bb e devolve o pedaco em preto e branco.
local function bw_region(bb, x, y, w, h, fn)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    local t = Blitbuffer.new(w, h, bb:getType())
    t:blitFrom(bb, 0, 0, x, y, w, h)
    fn(t)
    bw(t)
    bb:blitFrom(t, x, y, 0, 0, w, h)
    t:free()
end

-- Estrela de quatro pontas de meia-altura s centrada em (cx, cy).
function T:star(bb, cx, cy, s, white, opts)
    s = math.max(3, rnd(s))
    self:image(bb, white and "star_w.png" or "star.png", rnd(cx - s), rnd(cy - s), 2 * s, 2 * s, opts or TH)
end

-- Circulo com borda (o no - ou + do anel).
local function node(bb, cx, cy, r, plus, fg, bg, lw)
    Draw.ellipse(bb, cx, cy, r, r, fg)
    Draw.ellipse(bb, cx, cy, r - lw, r - lw, bg)
    local s = r * 0.95
    if plus then Draw.plus(bb, cx, cy, s, fg) else Draw.minus(bb, cx, cy, s, fg) end
end

-- Tamanho da vida: o maior em que a caixa do numero cabe dentro da elipse (A, B).
local per_px = {}
local function number_px(txt, A, B)
    local n = math.max(2, #txt)
    if not per_px[n] then
        per_px[n] = { Draw.text_width(string.rep("0", n), 100, "number") / 200, Draw.cap("number") / 2 }
    end
    local a, b = per_px[n][1], per_px[n][2]
    return math.floor(1 / math.sqrt((a / A) ^ 2 + (b / B) ^ 2))
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo: mesa em fileiras

-- Anel do painel (igual ao gerador): elipse (rx, ry) centrada em (pw/2, cy), nos no angulo ang.
local geo_cache = {}
local function ring_geo(pw, ph)
    local key = pw .. "x" .. ph
    if geo_cache[key] then return geo_cache[key] end
    local k = ph / 681
    local tiny = pw < 400 * k
    local sh = rnd((tiny and 176 or 168) * k)
    local sy = ph - rnd(20 * k) - sh
    local frame = rnd(20 * k)
    local nr = rnd((tiny and 30 or 38) * k)
    local ytop, ybot = rnd(26 * k), sy - rnd(46 * k)
    local ry = math.floor((ybot - ytop) / 2)
    local tall = math.floor((pw - 1) / 2) < ry
    local rx = math.floor((pw - 1) / 2) - frame - (tall and rnd(6 * k) or nr + rnd(4 * k))
    local ang = tall and math.rad(48) or 0
    local runes = math.min(rx, ry) >= rnd(180 * k)
    local band = runes and rnd(30 * k) or rnd(8 * k)
    local clear = rnd(12 * k)
    -- Area livre para o numero: dentro das runas e, com os nos nas pontas, entre eles.
    local A = rx - band - clear
    if not tall then A = math.min(A, rx - nr - clear) end
    local g = {
        k = k, rx = rx, ry = ry, cx = pw / 2, cy = ytop + ry, nr = nr, ang = ang, pad = rnd(24 * k),
        A = A, B = ry - band - clear, sy = sy, div_y = sy - rnd(16 * k), frame = frame,
        file = string.format("ring_%dx%d.png", pw, ph),
        fallback = tall and "ring_357x681.png" or (rx > 1.6 * ry and "ring_1072x681.png" or "ring_536x681.png"),
    }
    g.nodes = {
        minus = { cx = g.cx - rx * math.cos(ang), cy = g.cy + ry * math.sin(ang) },
        plus = { cx = g.cx + rx * math.cos(ang), cy = g.cy + ry * math.sin(ang) },
    }
    geo_cache[key] = g
    return g
end

function T:ring(bb, g, dead)
    local name = (dead and "ring_dead_" or "ring_") .. g.file:sub(6)
    if not Images.size(self:asset(name)) then name = (dead and "ring_dead_" or "ring_") .. g.fallback:sub(6) end
    local w, h = 2 * (g.rx + g.pad), 2 * (g.ry + g.pad)
    self:image(bb, name, rnd(g.cx - w / 2), rnd(g.cy - h / 2), w, h, TH)
end

-- Quadradinhos do dano de comandante: "voce" cheio em italico, zeros finos, valores em negrito com
-- borda dupla.
function T:cells(bb, ctx, fg, bg, big)
    local k = ctx.g.k
    local inset, radius = math.floor(3 * k + 0.5), math.floor(12 * k + 0.5)
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            Draw.fill_round(bb, r, fg, radius)
            Draw.text(bb, cx, cy, I18n.t("you"), math.min(30 * k, r.h * 0.46, r.w * 0.3), { font = "italic", color = bg })
        else
            local v = c.value
            if v > 0 then
                Draw.border_round(bb, r, math.max(3, rnd(5 * k)), fg, radius)
                local digits = #tostring(v)
                Draw.text(bb, cx, cy, tostring(v), math.min(48 * k, r.h * 0.66, digits > 1 and r.w * 0.5 / (digits - 1) or r.w * 0.6),
                    { font = "number", color = fg })
            else
                Draw.border_round(bb, r, math.max(2, rnd(3 * k)), fg, radius)
                Draw.text(bb, cx, cy, "0", math.min(34 * k, r.h * 0.5, r.w * 0.4), { font = "regular", color = fg })
            end
        end
    end
end

-- Gota e numero do veneno.
local function poison(bb, g, ctx, fg)
    local i = g.icon
    Draw.drop(bb, i.cx, i.cy - i.drop_dy, i.drop, fg)
    Draw.text(bb, i.cx, i.cy + i.text_dy, tostring(ctx.poison), i.text_size, { font = "number", color = fg })
end

-- Linha com a estrela no meio (entre a vida e a faixa de baixo).
function T:divider(bb, x0, x1, y, k, fg, bg)
    local cx = (x0 + x1) / 2
    local s = rnd(13 * k)
    local gap = s + rnd(10 * k)
    Draw.rect(bb, x0, y - 1, cx - gap - x0, 2, fg)
    Draw.rect(bb, cx + gap, y - 1, x1 - cx - gap, 2, fg)
    self:star(bb, cx, y, s, fg == WHITE)
end

function T:panel(bb, ctx)
    local g, pw, ph = ctx.g, ctx.w, ctx.h
    local k = g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)
    local b = g.border
    local outer = { x = b.inset, y = b.inset, w = pw - 2 * b.inset, h = ph - 2 * b.inset }
    local gap = math.max(4, rnd(10 * k))
    local inner = { x = outer.x + gap, y = outer.y + gap, w = outer.w - 2 * gap, h = outer.h - 2 * gap }
    if not ctx.out then Draw.border_round(bb, outer, math.max(3, rnd(6 * k)), fg, b.radius) end
    Draw.border_round(bb, inner, 2, fg, math.max(4, b.radius - gap))

    local rg = ring_geo(pw, ph)
    self:ring(bb, rg, ctx.out)
    self:player_label(bb, ctx, g.label.x, g.label.cy, g.label.size, fg, bg, "left")
    local m = rg.frame + rnd(20 * k)
    self:divider(bb, m, pw - m, rg.div_y, k, fg, bg)
    poison(bb, g, ctx, fg)
    self:cells(bb, ctx, fg, bg)

    local lw = math.max(3, rnd(4 * k))
    node(bb, rg.nodes.minus.cx, rg.nodes.minus.cy, rg.nr, false, fg, bg, lw)
    node(bb, rg.nodes.plus.cx, rg.nodes.plus.cy, rg.nr, true, fg, bg, lw)
    local px = number_px("00", rg.A, rg.B)
    if ctx.out then
        local s = math.min(2 * rg.B, 2 * rg.A * 0.95)
        Draw.skull(bb, rg.cx, rg.cy, s, fg, bg)
    else
        local txt = tostring(ctx.life)
        px = number_px(txt, rg.A, rg.B)
        Draw.text(bb, rg.cx, rg.cy, txt, px, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = math.floor(g.label.size * 1.1 + 0.5)
        Draw.text(bb, rg.cx, Delta.place(rg.cy, px, size, g.label.cy, Draw.cap("number")), ctx.delta, size,
            { font = "number", color = fg })
    end
    bw(bb)
end

-- Faixa do MENU: ceu estrelado (1 bit), botao em pilula preta com borda branca.
function T:center_bar(bb, c)
    bw_region(bb, c.x, c.y, c.w, c.h, function(t)
        local k = c.h / 86
        t:fill(BLACK)
        self:image(t, "veil.png", 0, 0, c.w, c.h, TH)
        local bw_, pad = math.floor(260 * k), math.floor(9 * k)
        local btn = { x = math.floor((c.w - bw_) / 2), y = pad, w = bw_, h = c.h - 2 * pad }
        local r = math.floor(btn.h / 2)
        Draw.fill_round(t, btn, WHITE, r)
        local lw = math.max(2, rnd(3 * k))
        Draw.fill_round(t, { x = btn.x + lw, y = btn.y + lw, w = btn.w - 2 * lw, h = btn.h - 2 * lw }, BLACK, r - lw)
        local g2 = rnd(6 * k)
        Draw.border_round(t, { x = btn.x + g2, y = btn.y + g2, w = btn.w - 2 * g2, h = btn.h - 2 * g2 }, 2, WHITE, r - g2)
        T.spaced(t, c.w / 2, c.h / 2, I18n.t("menu_button"), rnd(36 * k), "title", WHITE, 0.22)
    end)
end

-- Texto com espaco entre as letras (centrado em cx).
function T.spaced(bb, cx, cy, text, px, role, color, track)
    local chars = {}
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local sp = px * track
    local total = 0
    local ws = {}
    for i, ch in ipairs(chars) do
        ws[i] = Draw.text_width(ch, px, role)
        total = total + ws[i]
    end
    total = total + sp * (#chars - 1)
    local x = cx - total / 2
    for i, ch in ipairs(chars) do
        Draw.text(bb, x, cy, ch, px, { font = role, color = color, align = "left" })
        x = x + ws[i] + sp
    end
end

-- Tempo de partida: em Bookman, branco sobre o ceu (fileiras) ou preto sobre o branco (mesa em X);
-- a cor sai do fundo do lugar.
function T.clock(_, bb, sp, text)
    local t = Blitbuffer.new(sp.w, sp.h, bb:getType())
    t:blitFrom(bb, 0, 0, sp.x, sp.y, sp.w, sp.h)
    local dark = t:getPixel(1, 1):getColor8().a < 128
    t = Draw.orient(t, (360 - sp.rotation) % 360)
    Draw.text(t, t:getWidth() / 2, t:getHeight() / 2, text, sp.px, { bold = true, color = dark and WHITE or BLACK })
    t = Draw.orient(t, sp.rotation)
    bw(t)
    bb:blitFrom(t, sp.x, sp.y, 0, 0, sp.w, sp.h)
    t:free()
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo: mesa em X

local XR = 124 -- raio da imagem do circulo da mesa (118 + folga), com menu.r = 64

function T:side_panel(bb, ctx)
    local g, uw, uh = ctx.g, ctx.w, ctx.h
    local k = g.k
    local fg, bg = BLACK, WHITE
    bb:fill(WHITE)
    if ctx.out then
        fg, bg = WHITE, BLACK
        Draw.trapezoid(bb, uw / 2, 0, uh, 0, uw / 2 + 1, BLACK)
    end
    -- Faixa com borda dupla.
    local s = g.strip
    Draw.border_round(bb, s, math.max(3, rnd(4 * k)), fg, s.radius)
    local gi = rnd(8 * k)
    Draw.border_round(bb, { x = s.x + gi, y = s.y + gi, w = s.w - 2 * gi, h = s.h - 2 * gi }, 2, fg, math.max(4, s.radius - gi))
    -- Etiqueta: quem senta nas laterais tem o "P2" perto do circulo do meio; vai para a ponta da faixa.
    if ctx.seat == "left" or ctx.seat == "right" then
        local x = s.x + rnd(30 * k)
        self:player_label(bb, ctx, x, s.y + s.h / 2, rnd(40 * k), fg, bg, "left")
    else
        self:player_label(bb, ctx, uw / 2, g.label.cy, g.label.size, fg, bg)
    end
    poison(bb, g, ctx, fg)
    self:cells(bb, ctx, fg, bg)

    local nr = rnd(g.glyph * 0.72)
    local lw = math.max(3, rnd(4 * k))
    node(bb, g.minus.cx, g.minus.cy, nr, false, fg, bg, lw)
    node(bb, g.plus.cx, g.plus.cy, nr, true, fg, bg, lw)
    local n = g.number
    local number_px_ = g.skull / Draw.CAP
    if ctx.out then
        Draw.skull(bb, uw / 2, g.gy, g.skull, fg, bg)
    else
        local txt = tostring(ctx.life)
        number_px_ = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        Draw.text(bb, uw / 2, g.gy, txt, number_px_, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = g.delta_size
        local cap = Draw.cap("number")
        local min_cy = rnd(XR * k * 1.1 + size)
        if ctx.seat ~= "left" and ctx.seat ~= "right" then
            min_cy = math.max(min_cy, g.label.cy + math.floor((g.label.size + size) * cap / 2 + 6 * k))
        end
        Draw.text(bb, uw / 2, Delta.place(g.gy, number_px_, size, min_cy, cap), ctx.delta, size, { font = "number", color = fg })
    end
    bw(bb)
end

-- Por cima dos triangulos: diagonais finas, o circulo de runas (branco sobre quem saiu) e o botao
-- do menu (disco preto com borda dupla e tres tracos).
function T:sides_decorate(bb, l, ctx)
    local t = math.max(3, math.floor(4 * l.w / 1072 + 0.5))
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        Draw.rect(bb, x - t / 2, y, t, 1, BLACK)
        Draw.rect(bb, l.w - x - t / 2, y, t, 1, BLACK)
    end
    local m = l.menu
    local k = m.r / 64
    local R = rnd(XR * k)
    local x0, y0 = rnd(m.cx - R), rnd(m.cy - R)
    self:image(bb, "xring.png", x0, y0, 2 * R, 2 * R, TH)
    local white = ctx and ctx.game and Images.get(self:asset("xring_w.png"), 2 * R, 2 * R, TH)
    if white then
        for _, p in ipairs(l.panels) do
            if ctx.game:status(p.index) then
                for row = y0, y0 + 2 * R - 1 do
                    local sp = Sides.span(l, p, row)
                    if sp then
                        local a, b = math.max(sp[1], x0), math.min(sp[2], x0 + 2 * R)
                        if b > a then bb:alphablitFrom(white, a, row, a - x0, row - y0, b - a, 1) end
                    end
                end
            end
        end
    end
    Draw.ellipse(bb, m.cx, m.cy, m.r, m.r, BLACK)
    Draw.ellipse(bb, m.cx, m.cy, m.r - rnd(5 * k), m.r - rnd(5 * k), WHITE)
    Draw.ellipse(bb, m.cx, m.cy, m.r - rnd(10 * k), m.r - rnd(10 * k), BLACK)
    Draw.ellipse(bb, m.cx, m.cy, m.r - rnd(14 * k), m.r - rnd(14 * k), WHITE)
    Draw.ellipse(bb, m.cx, m.cy, m.r - rnd(18 * k), m.r - rnd(18 * k), BLACK)
    local bw_, bh = math.floor(m.r * 0.72), math.max(4, math.floor(m.r * 0.12))
    for j = -1, 1 do
        Draw.fill_round(bb, { x = rnd(m.cx - bw_ / 2), y = rnd(m.cy + j * m.r * 0.27 - bh / 2), w = bw_, h = bh }, WHITE, math.floor(bh / 2))
    end
end

-- Tempo: fora do circulo de runas, em cima (girado) e embaixo.
function T.clock_spots(_, kind, l)
    if kind ~= "sides" then return Base.clock_spots(_, kind, l) end
    local m = l.menu
    local k = m.r / 64
    local w, h = math.floor(130 * k), math.floor(44 * k)
    local d = rnd((XR + 26) * k)
    local x = math.floor(m.cx - w / 2)
    return {
        { x = x, y = math.floor(m.cy + d - h / 2), w = w, h = h, rotation = 0, px = 28 * k },
        { x = x, y = math.floor(m.cy - d - h / 2), w = w, h = h, rotation = 180, px = 28 * k },
    }
end

-- Sorteio: selo branco de borda dupla (o resultado em preto cheio) com estrelas nos cantos.
function T:dice(bb, r, text, final)
    bw_region(bb, r.x, r.y, r.w, r.h, function(t)
        local k = r.w / 240
        local fg, bg = BLACK, WHITE
        if final then fg, bg = WHITE, BLACK end
        local rad = math.floor(r.w / 2)
        local box = { x = 0, y = 0, w = r.w, h = r.h }
        Draw.fill_round(t, box, BLACK, rad)
        local a = rnd(6 * k)
        Draw.fill_round(t, { x = a, y = a, w = r.w - 2 * a, h = r.h - 2 * a }, WHITE, rad - a)
        local b2 = rnd(12 * k)
        Draw.fill_round(t, { x = b2, y = b2, w = r.w - 2 * b2, h = r.h - 2 * b2 }, BLACK, rad - b2)
        local c = rnd(16 * k)
        Draw.fill_round(t, { x = c, y = c, w = r.w - 2 * c, h = r.h - 2 * c }, bg, rad - c)
        for _, dy in ipairs({ -1, 1 }) do
            self:star(t, r.w / 2, r.h / 2 + dy * r.h * 0.34, rnd(12 * k), fg == WHITE)
        end
        Draw.text(t, r.w / 2, r.h / 2, text, 96 * k, { font = "number", color = fg })
    end)
end

function T:field(bb, ctx)
    Base.field(self, bb, ctx)
    local f, k = ctx.l.field, ctx.k
    local g = rnd(12 * k)
    Draw.border_round(bb, { x = f.x + g, y = f.y + g, w = f.w - 2 * g, h = f.h - 2 * g }, 2, BLACK, math.max(4, rnd(26 * k) - g))
    bw(bb)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido)

function T.menu_background(_, bb, w, h)
    bb:paintRect(0, 0, w, h, WHITE)
end

-- Ceu com o selo arcano, "SAMV" e a reticula do preto para o branco.
function T:start_header(bb, r)
    local fh = math.floor(44 * r.w / 1072)
    local sky = { x = r.x, y = r.y, w = r.w, h = r.h - fh }
    bb:paintRect(sky.x, sky.y, sky.w, sky.h, BLACK)
    self:image(bb, "header.png", sky.x, sky.y, sky.w, sky.h, { fit = "contain" })
    self:image(bb, "fade.png", r.x, r.y + r.h - fh, r.w, fh)
end

function T.footer(_, bb, r, text)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, math.floor(r.h * 0.48), { font = "italic", color = DARK_GRAY })
end

-- Titulo em branco sobre a faixa de ceu (Nova partida, temas, menu da partida).
function T:screen_title(bb, r, text)
    local top = r.y + r.h
    bb:paintRect(0, 0, bb:getWidth(), top, BLACK)
    self:image(bb, "band.png", 0, 0, bb:getWidth(), top)
    local fh = math.floor(32 * bb:getWidth() / 1072)
    self:image(bb, "fade.png", 0, top, bb:getWidth(), fh)
    local px = math.floor(r.h * 0.5)
    local w = Draw.text_width(text, px, "title") * 1.12
    if w > r.w * 0.9 then px = math.floor(px * r.w * 0.9 / w) end
    T.spaced(bb, r.x + r.w / 2, r.y + r.h * 0.5, text, px, "title", WHITE, 0.08)
end

-- Pilula de borda dupla (fora 4 px, dentro 2,5 px a 9 px), estrela de cada lado.
function T:pill(bb, r, state)
    state = state or {}
    local k = r.h / 120
    local rad = math.floor(r.h / 2)
    local dark = state.primary or state.selected
    local fg, line = BLACK, MID
    if state.disabled then fg, line = GRAY, LIGHT end
    if dark then
        Draw.fill_round(bb, r, BLACK, rad)
        fg, line = WHITE, WHITE
    else
        Draw.fill_round(bb, r, fg, rad)
        local a = math.max(3, rnd(4 * k))
        Draw.fill_round(bb, { x = r.x + a, y = r.y + a, w = r.w - 2 * a, h = r.h - 2 * a }, WHITE, rad - a)
    end
    local g = math.max(6, rnd(9 * k))
    Draw.border_round(bb, { x = r.x + g, y = r.y + g, w = r.w - 2 * g, h = r.h - 2 * g },
        math.max(2, rnd(2.5 * k)), line, rad - g)
    return fg
end

function T:menu_button(bb, r, text, state)
    state = state or {}
    local fg = self:pill(bb, r, state)
    local k = r.h / 120
    local px = math.floor(r.h * 0.38)
    if not state.badge then
        local sx = rnd(r.h * 0.45)
        if r.w < 3.4 * r.h then sx = rnd(r.h * 0.2) end
        if not state.disabled and r.w >= 3.4 * r.h then
            self:star(bb, r.x + sx, r.y + r.h / 2, 13 * k, fg == WHITE, {})
            self:star(bb, r.x + r.w - sx, r.y + r.h / 2, 13 * k, fg == WHITE, {})
        end
        local inner = { x = r.x + 2 * sx, y = r.y, w = r.w - 4 * sx, h = r.h }
        return Draw.centered(bb, inner, text, px, "bold", fg)
    end
    -- Com o aviso de versao nova: texto a esquerda, etiqueta preta com estrela a direita.
    local bpx = math.floor(px * 0.72)
    local tw = Draw.text_width(text, px, "bold")
    local bw_ = Draw.text_width(state.badge, bpx, "bold") + math.floor(bpx * 3.2)
    local gap = math.floor(px * 0.8)
    local x0 = r.x + math.floor((r.w - tw - gap - bw_) / 2)
    local cy = r.y + r.h / 2
    Draw.text(bb, x0, cy, text, px, { font = "bold", color = fg, align = "left" })
    local badge = { x = x0 + tw + gap, y = rnd(cy - bpx * 1.05), w = bw_, h = rnd(bpx * 2.1) }
    Draw.fill_round(bb, badge, fg == WHITE and WHITE or BLACK, math.floor(badge.h / 2))
    local bc = fg == WHITE and BLACK or WHITE
    self:star(bb, badge.x + bpx * 1.1, cy, bpx * 0.45, bc == WHITE, {})
    Draw.text(bb, badge.x + bpx * 2.1, cy, state.badge, bpx, { font = "bold", color = bc, align = "left" })
end

-- Idiomas: o atual com borda grossa e texto em Bookman; o outro em italico cinza.
function T.language(_, bb, r, active)
    local gap = math.floor(r.h * 0.14)
    local half = math.floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        Draw.border_round(bb, box, on and 7 or 3, on and BLACK or GRAY, math.floor(r.h * 0.2))
        local fh = math.floor(r.h * 0.36)
        local fw = math.floor(fh * Draw.flag_ratio(lang))
        local name = I18n.t("lang_" .. lang)
        local px = math.floor(r.h * 0.27)
        local role = on and "bold" or "italic"
        local tw = Draw.text_width(name, px, role)
        local gap2 = math.floor(r.h * 0.14)
        local x0 = box.x + math.floor((box.w - fw - gap2 - tw) / 2)
        local cy = box.y + box.h / 2
        Draw.flag(bb, lang, x0 + fw / 2, cy, fh)
        Draw.text(bb, x0 + fw + gap2, cy, name, px, { font = role, color = on and BLACK or DARK_GRAY, align = "left" })
    end
end

-- Titulo de secao: italico no meio, linhas com estrelinhas nas pontas.
function T:section_title(bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local px = math.floor(r.h * 0.62)
    local cy = r.y + math.floor(r.h * 0.5)
    if state.note then text = text .. " · " .. state.note end
    local tw = Draw.text_width(text, px, "italic")
    local cx = r.x + r.w / 2
    Draw.text(bb, cx, cy, text, px, { font = "italic", color = fg })
    local gap = math.floor(px * 0.9)
    local s = math.floor(r.h * 0.2)
    local lc = state.disabled and LIGHT or MID
    Draw.rect(bb, r.x + s, cy - 1, cx - tw / 2 - gap - r.x - s, 2, lc)
    Draw.rect(bb, cx + tw / 2 + gap, cy - 1, r.x + r.w - s - (cx + tw / 2 + gap), 2, lc)
    self:star(bb, r.x + s, cy, s, false, {})
    self:star(bb, r.x + r.w - s, cy, s, false, {})
end

-- 2..6 em circulos; o escolhido preto com dois aneis de aura.
function T.player_count(_, bb, r, n, selected)
    local cx, cy = r.x + r.w / 2, r.y + r.h / 2
    local R = math.floor(math.min(r.w, r.h) / 2)
    local d = R - math.floor(R * 0.12)
    local fg = BLACK
    if selected then
        Draw.ellipse(bb, cx, cy, R, R, LIGHT)
        Draw.ellipse(bb, cx, cy, R - 3, R - 3, WHITE)
        Draw.ellipse(bb, cx, cy, R - 7, R - 7, MID)
        Draw.ellipse(bb, cx, cy, R - 10, R - 10, WHITE)
        Draw.ellipse(bb, cx, cy, d, d, BLACK)
        Draw.ellipse(bb, cx, cy, d - 8, d - 8, WHITE)
        Draw.ellipse(bb, cx, cy, d - 11, d - 11, BLACK)
        fg = WHITE
    else
        Draw.ellipse(bb, cx, cy, d, d, BLACK)
        Draw.ellipse(bb, cx, cy, d - 4, d - 4, WHITE)
    end
    Draw.text(bb, cx, cy, tostring(n), math.floor(d * 0.95), { font = "number", color = fg })
end

-- 20 Duelo / 40 Commander em pilulas: numero em Bookman e o nome em italico ao lado.
function T:life_option(bb, r, life, label, selected)
    local fg = self:pill(bb, r, { primary = selected })
    local px = math.floor(r.h * 0.55)
    local lpx = math.floor(r.h * 0.22)
    local num = tostring(life)
    local nw = Draw.text_width(num, px, "number")
    local lw = Draw.text_width(label, lpx, "italic")
    local gap = math.floor(r.h * 0.22)
    local x0 = r.x + math.floor((r.w - nw - gap - lw) / 2)
    local cy = r.y + r.h / 2
    Draw.text(bb, x0, cy, num, px, { font = "number", color = fg, align = "left" })
    Draw.text(bb, x0 + nw + gap, cy, label, lpx, { font = "italic", color = fg, align = "left" })
end

-- Carta do formato: a escolhida com borda grossa e faixa preta com o nome.
function T:seating_option(bb, r, kind, label, selected, disabled)
    local on = selected and not disabled
    local color = disabled and GRAY or BLACK
    local rad = math.floor(r.w * 0.05)
    local band = math.floor(r.h * 0.2)
    if on then
        Draw.fill_round(bb, r, BLACK, rad)
        local a = 7
        Draw.fill_round(bb, { x = r.x + a, y = r.y + a, w = r.w - 2 * a, h = r.h - a - band }, WHITE, math.max(2, rad - a))
        bb:paintRect(r.x + a, r.y + r.h - band - rad, r.w - 2 * a, rad, WHITE)
    else
        Draw.border_round(bb, r, 3, disabled and LIGHT or GRAY, rad)
    end
    local ph = r.h - band - math.floor(r.h * 0.1)
    local pw = math.min(math.floor(ph * 1072 / 1448), r.w - 40)
    ph = math.floor(pw * 1448 / 1072)
    local s = { x = r.x + math.floor((r.w - pw) / 2), y = r.y + math.floor(r.h * 0.06), w = pw, h = ph }
    self:preview(bb, s, kind, color)
    local cy = r.y + r.h - band / 2 - (on and 0 or 4)
    if on then
        Draw.text(bb, r.x + r.w / 2, cy, label, math.floor(band * 0.42), { font = "bold", color = WHITE })
    else
        Draw.text(bb, r.x + r.w / 2, cy, label, math.floor(band * 0.42), { font = "italic", color = disabled and GRAY or DARK_GRAY })
    end
end

function T:theme_option(bb, r, name, selected)
    local fg = self:pill(bb, r, { selected = selected })
    local sx = rnd(r.h * 0.45)
    self:star(bb, r.x + sx, r.y + r.h / 2, r.h * 0.11, fg == WHITE, {})
    self:star(bb, r.x + r.w - sx, r.y + r.h / 2, r.h * 0.11, fg == WHITE, {})
    Draw.centered(bb, { x = r.x + 2 * sx, y = r.y, w = r.w - 4 * sx, h = r.h }, name, math.floor(r.h * 0.4), "bold", fg)
end

return T
