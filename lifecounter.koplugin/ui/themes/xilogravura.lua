-- Tema Xilogravura (folheto de cordel): implementa design/themes/06-xilogravura (mockups e NOTAS.md
-- no checkout principal). Moldura de fio duplo, frisos de dente de serra, bandeirola com rabo em V,
-- botoes de carimbo (o marcado preto com tracejado branco), letra de tipo de madeira.
-- Imagens em assets/xilogravura/ (geradas dos SVG/mockups do design): header.png (texto da
-- sociedade, emblema, "SAMV" entalhado, "MTG LIFE COUNTER") e header_small.png (emblema sem os
-- raios do sol, para telas em que ele ficaria abaixo de ~300 px), t_*.png (titulos entalhados),
-- flag_*.png (bandeiras chapadas), caveira.png, gota(_branca).png e sol.png (tabuleiro, sempre
-- limiarizadas).
-- Tela de jogo: so preto e branco puros. O texto do KOReader sai com antisserrilhado (cinza), entao
-- cada gancho do tabuleiro termina limiarizando o que pintou (pure).
local Blitbuffer = require("ffi/blitbuffer")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Layout = require("core.layout")
local bit = require("bit")
local ffi = require("ffi")
local Base = require("ui/themes/base")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local GRAY = Blitbuffer.Color8(0x99)
local floor, max, min = math.floor, math.max, math.min
local bit_and, bor, arshift = bit.band, bit.bor, bit.arshift
local OPAQUE_BLACK = bit.tobit(0xFF000000)

local function rnd(v) return floor(v + 0.5) end

local T = Base:extend{
    id = "xilogravura",
    fonts = {
        regular = "fonts/C059-Roman.otf",         -- os "0" e "English"
        bold = "fonts/C059-Bold.otf",             -- botoes, rotulos, caixinhas
        number = "fonts/C059-Bold.otf",           -- vida
        brand = "fonts/URWBookman-Demi.otf",      -- "SAMV", "NOVA PARTIDA"
    },
    header_ratio = 0.45,
    menu_margin = 0.08,
    new_game_buttons = "stacked",
}

---------------------------------------------------------------------------------------------------
-- Ajudantes

-- Limiariza (x, y, w, h) de bb: cinza < 128 vira preto, o resto branco. Direto na memoria (FFI) e
-- sem desvio no laco: no painel inteiro custa menos que desenhar o texto.
local function pure(bb, x, y, w, h)
    local bw, bh = bb:getWidth(), bb:getHeight()
    x, y = max(0, floor(x)), max(0, floor(y))
    w, h = min(bw - x, floor(w)), min(bh - y, floor(h))
    if w <= 0 or h <= 0 then return end
    local px, py, pw, ph = bb:getPhysicalRect(x, y, w, h)
    local t = bb:getType()
    local stride = tonumber(bb.stride)
    local data = ffi.cast("uint8_t *", bb.data)
    if t == Blitbuffer.TYPE_BB8 then
        for row = py, py + ph - 1 do
            local p = data + row * stride + px
            for i = 0, pw - 1 do
                p[i] = bit_and(arshift(127 - p[i], 31), 255) -- < 128 -> 0, senao 255
            end
        end
    elseif t == Blitbuffer.TYPE_BBRGB32 then
        -- So tons de cinza aqui (r = g = b): olha um canal e grava o pixel inteiro de uma vez.
        for row = py, py + ph - 1 do
            local p = ffi.cast("int32_t *", data + row * stride + px * 4)
            for i = 0, pw - 1 do
                p[i] = bor(arshift(127 - bit_and(p[i], 255), 31), OPAQUE_BLACK)
            end
        end
    else
        for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do
                local c = bb:getPixel(xx, yy):getColor8()
                bb:setPixel(xx, yy, c.a < 128 and BLACK or WHITE)
            end
        end
    end
end

-- Maiusculas com acentos do portugues (string.upper nao mexe nos bytes UTF-8).
local UP = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í",
             ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ü"] = "Ü", ["ç"] = "Ç" }
local function upper(s)
    return (s:gsub("\195[\128-\191]", function(c) return UP[c] or c end):upper())
end

local function chars(s)
    local t = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end

-- Texto espacado (rotulos de tipo de madeira): largura e desenho letra a letra.
local function spaced_width(text, px, role, track)
    local w, cs = 0, chars(text)
    for i, ch in ipairs(cs) do
        w = w + Draw.text_width(ch, px, role) + (i < #cs and track or 0)
    end
    return w
end

local function spaced(bb, x, cy, text, px, role, color, track, align)
    local w = spaced_width(text, px, role, track)
    local left = align == "left" and x or align == "right" and x - w or x - floor(w / 2)
    for _, ch in ipairs(chars(text)) do
        left = left + Draw.text(bb, left, cy, ch, px, { font = role, color = color, align = "left" }) + track
    end
    return w
end

-- Moldura reta de espessura t.
local function frame(bb, x, y, w, h, t, color)
    x, y, w, h, t = floor(x + 0.5), floor(y + 0.5), floor(w + 0.5), floor(h + 0.5), floor(t + 0.5)
    if w <= 0 or h <= 0 then return end
    bb:paintRect(x, y, w, t, color)
    bb:paintRect(x, y + h - t, w, t, color)
    bb:paintRect(x, y, t, h, color)
    bb:paintRect(x + w - t, y, t, h, color)
end

-- Tracejado (segmentos de seg px, espacos de gap px) em volta de um retangulo, espessura t.
local function dashed(bb, x, y, w, h, t, seg, gap, color)
    x, y, w, h = floor(x + 0.5), floor(y + 0.5), floor(w + 0.5), floor(h + 0.5)
    local step = seg + gap
    for xx = x, x + w - 1, step do
        local l = min(seg, x + w - xx)
        bb:paintRect(xx, y, l, t, color)
        bb:paintRect(xx, y + h - t, l, t, color)
    end
    for yy = y + step, y + h - t - 1, step do
        local l = min(seg, y + h - t - yy)
        bb:paintRect(x, yy, t, l, color)
        bb:paintRect(x + w - t, yy, t, l, color)
    end
end

-- Caixa de carimbo marcada: cheia de preto com tracejado branco por dentro.
local function stamp_on(bb, r, k)
    k = k or 1
    bb:paintRect(r.x, r.y, r.w, r.h, BLACK)
    local i = max(6, rnd(8 * k))
    dashed(bb, r.x + i, r.y + i, r.w - 2 * i, r.h - 2 * i, max(3, rnd(4 * k)), max(8, rnd(14 * k)), max(5, rnd(7 * k)), WHITE)
end

-- Losango de meias medidas rx, ry centrado em (cx, cy).
local function diamond(bb, cx, cy, rx, ry, color)
    for dy = -ry, ry do
        local hw = rx * (1 - math.abs(dy) / (ry + 0.5))
        if hw >= 0.5 then Draw.rect(bb, cx - hw, cy + dy, 2 * hw, 1, color) end
    end
end

-- Friso de dente de serra: fio de cima e dentes para baixo, de x0 a x1, a partir de y.
local function serra(bb, x0, x1, y, tooth, line, color)
    x0, x1 = floor(x0), floor(x1)
    bb:paintRect(x0, y, x1 - x0, line, color)
    local tw = tooth * 2
    local n = max(1, floor((x1 - x0) / tw + 0.5))
    tw = (x1 - x0) / n
    for r = 0, tooth - 1 do
        local hw = tw / 2 * (1 - r / tooth)
        for j = 0, n - 1 do
            local cx = x0 + (j + 0.5) * tw
            Draw.rect(bb, cx - hw, y + line + r, 2 * hw, 1, color)
        end
    end
end

-- Texto do tabuleiro ja em preto e branco puros: desenha e limiariza so a caixa dele. Nos paineis
-- o resto (retangulos, losangos, imagens limiarizadas) ja sai puro.
local function ptext(bb, x, cy, s, px, opts)
    opts = opts or {}
    local w = Draw.text(bb, x, cy, s, px, opts)
    local left = opts.align == "left" and x or opts.align == "right" and x - w or x - floor(w / 2)
    pure(bb, left - 2, cy - px * 0.95, w + 4, px * 1.65)
    return w
end

-- Bandeirola: retangulo cheio com rabo em V na ponta direita (ou esquerda, flip). Devolve a largura.
local function flag_tag(bb, x, cy, text, px, fg, bg, flip)
    local tw = Draw.text_width(text, px, "bold")
    local h = floor(px * 1.55)
    local pad = floor(px * 0.45)
    local tail = floor(h * 0.42)
    local w = pad + tw + pad + tail
    local y = floor(cy - h / 2)
    bb:paintRect(floor(x), y, w, h, fg)
    -- Corte em V: triangulo da cor de fundo entrando pela ponta.
    for dy = 0, h - 1 do
        local d = floor(tail * (1 - math.abs(dy - (h - 1) / 2) / ((h - 1) / 2)) + 0.5)
        if d > 0 then
            bb:paintRect(flip and floor(x) or floor(x) + w - d, y + dy, d, 1, bg)
        end
    end
    local tx = flip and x + tail + pad or x + pad
    ptext(bb, tx, cy, text, px, { bold = true, color = bg, align = "left" })
    return w, h
end

-- Barras do - e do +.
local function bar_minus(bb, cx, cy, s, color)
    local t = max(8, floor(s * 0.2))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color)
end
local function bar_plus(bb, cx, cy, s, color)
    local t = max(8, floor(s * 0.2))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color)
    Draw.rect(bb, cx - t / 2, cy - s / 2, t, s, color)
end

-- Texto girado (0/90/180/270) centrado em (cx, cy), sobre fundo bg.
local function rot_text(bb, cx, cy, text, px, opts, rotation, bg)
    local w = Draw.text_width(text, px, opts.font or Draw.role_of(opts.bold)) + 4
    local h = floor(px * 1.3)
    local t = Blitbuffer.new(w, h, bb:getType())
    t:fill(bg or WHITE)
    Draw.text(t, w / 2, h / 2, text, px, opts)
    t = Draw.orient(t, rotation)
    local tw, th = t:getWidth(), t:getHeight()
    bb:blitFrom(t, floor(cx - tw / 2), floor(cy - th / 2), 0, 0, tw, th)
    t:free()
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo

-- Caixinhas do dano de comandante: quadradas, borda de 5 px; "voce" cheia; zero em C059 Roman.
local function cells(bb, list, k, fg, bg)
    local inset = rnd(3 * k)
    local t = max(4, rnd(5 * k))
    for _, c in ipairs(list) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            bb:paintRect(r.x, r.y, r.w, r.h, fg)
            ptext(bb, cx, cy, I18n.t("you"), min(28 * k, r.h * 0.42, r.w * 0.22), { bold = true, color = bg })
        else
            frame(bb, r.x, r.y, r.w, r.h, t, fg)
            local v = c.value
            if v > 0 then
                local digits = #tostring(v)
                ptext(bb, cx, cy, tostring(v), min(46 * k, r.h * 0.62, digits > 1 and r.w * 0.5 / (digits - 1) or r.w * 0.6),
                    { font = "number", color = fg })
            else
                ptext(bb, cx, cy, "0", min(32 * k, r.h * 0.45), { color = fg })
            end
        end
    end
end

-- Gota (imagem) e o numero do veneno embaixo.
local function poison(self, bb, i, value, fg, out)
    local dh = rnd(i.drop * 1.2)
    local dw = rnd(dh * 0.75)
    self:image(bb, out and "gota_branca.png" or "gota.png", floor(i.cx - dw / 2), floor(i.cy - i.drop_dy - dh / 2), dw, dh,
        { threshold = 128 })
    ptext(bb, i.cx, i.cy + i.text_dy, tostring(value), i.text_size, { font = "number", color = fg })
end

function T:panel(bb, ctx)
    local g, pw, ph, k = ctx.g, ctx.w, ctx.h, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)

    -- Moldura de fio duplo, sem cantos arredondados.
    local ins, t = max(2, rnd(4 * k)), max(5, rnd(8 * k))
    frame(bb, ins, ins, pw - 2 * ins, ph - 2 * ins, t, fg)
    local i2 = ins + t + max(4, rnd(5 * k))
    frame(bb, i2, i2, pw - 2 * i2, ph - 2 * i2, 4, fg)
    local inner = i2 + 4

    -- Bandeirola com o nome no canto de cima.
    local lab = g.label
    local text = ctx.starter and I18n.t("starts_badge", { player = ctx.label }) or ctx.label
    local _, tag_h = flag_tag(bb, max(inner + rnd(6 * k), lab.x - rnd(14 * k)), lab.cy, text, lab.size, fg, bg)

    -- Friso de serra em cima da faixa do comandante (longe do numero, que pode ir ate s.y - 20k).
    local s = g.strip
    local tooth = max(8, rnd(13 * k))
    serra(bb, inner, pw - inner, s.y - tooth + rnd(2 * k), tooth, 4, fg) -- dentes ate pouco abaixo de s.y
    poison(self, bb, g.icon, ctx.poison, fg, ctx.out)
    cells(bb, ctx.cells, k, fg, bg)

    local gdx = g.glyph.dx + rnd(6 * k)
    bar_minus(bb, gdx, g.gy, g.glyph.size, fg)
    bar_plus(bb, pw - gdx, g.gy, g.glyph.size, fg)
    local number_px = g.skull / Draw.CAP
    if ctx.out then
        local sh = g.skull
        local sw = rnd(sh * 400 / 440)
        self:image(bb, "caveira.png", floor(pw / 2 - sw / 2), floor(g.gy - sh / 2), sw, sh, { threshold = 128 })
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, g.bot_y - g.top_y, "number")
        ptext(bb, pw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = floor(lab.size * 1.1 + 0.5)
        local cap = Draw.cap("number")
        local min_cy = lab.cy + (ctx.starter and floor(tag_h / 2 + size * cap / 2 + 4) or 0)
        ptext(bb, pw / 2, Delta.place(g.gy, number_px, size, min_cy, cap), ctx.delta, size, { font = "number", color = fg })
    end
end

function T:side_panel(bb, ctx)
    local g, uw, uh, k = ctx.g, ctx.w, ctx.h, ctx.g.k
    local fg, bg = BLACK, WHITE
    bb:fill(WHITE)
    if ctx.out then
        fg, bg = WHITE, BLACK
        Draw.trapezoid(bb, uw / 2, 0, uh, 0, uw / 2 + 1, BLACK)
    end
    -- Cartao do comandante: moldura grossa, gota e caixinhas. A bandeirola do nome fica entre o
    -- numero e o centro da mesa (no cartao ela nao cabe nos triangulos de cima e de baixo).
    local s, lab = g.strip, g.label
    frame(bb, s.x, s.y, s.w, s.h, max(5, rnd(8 * k)), fg)
    poison(self, bb, g.icon, ctx.poison, fg, ctx.out)
    cells(bb, ctx.cells, k, fg, bg)
    local text = ctx.starter and I18n.t("starts_badge", { player = ctx.label }) or ctx.label
    local tw = Draw.text_width(text, lab.size, "bold") + floor(lab.size * 0.9) + floor(lab.size * 1.55 * 0.42)
    local _, tag_h = flag_tag(bb, uw / 2 - tw / 2, lab.cy, text, lab.size, fg, bg)

    bar_minus(bb, g.minus.cx, g.minus.cy, g.glyph, fg)
    bar_plus(bb, g.plus.cx, g.plus.cy, g.glyph, fg)
    local n = g.number
    local number_px = g.skull / Draw.CAP
    if ctx.out then
        local sh = g.skull
        local sw = rnd(sh * 400 / 440)
        self:image(bb, "caveira.png", floor(uw / 2 - sw / 2), floor(g.gy - sh / 2), sw, sh, { threshold = 128 })
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        ptext(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = g.delta_size
        local cap = Draw.cap("number")
        local min_cy = lab.cy + floor((tag_h + size * cap) / 2 + 6 * k)
        ptext(bb, uw / 2, Delta.place(g.gy, number_px, size, min_cy, cap), ctx.delta, size, { font = "number", color = fg })
    end
end

function T.board_background(_, bb, l)
    bb:paintRect(0, 0, l.w, l.h, WHITE)
end

-- Faixa do meio preta: MENU numa pilula branca e losangos brancos; o tempo vai nas pontas.
function T.center_bar(_, bb, c)
    local k = c.h / 86
    bb:paintRect(c.x, c.y, c.w, c.h, BLACK)
    local bw, bh = rnd(320 * k), c.h - rnd(26 * k)
    local r = { x = c.x + floor((c.w - bw) / 2), y = c.y + floor((c.h - bh) / 2), w = bw, h = bh }
    Draw.fill_round(bb, r, WHITE, floor(bh / 2))
    local px = rnd(38 * k)
    spaced(bb, c.x + c.w / 2, c.y + c.h / 2, I18n.t("menu_button"), px, "bold", BLACK, floor(px * 0.12))
    local cy = c.y + floor(c.h / 2)
    local dr, step = rnd(9 * k), rnd(36 * k)
    for j = 0, 3 do
        diamond(bb, r.x - rnd(52 * k) - j * step, cy, dr, dr, WHITE)
        diamond(bb, r.x + r.w + rnd(52 * k) + j * step, cy, dr, dr, WHITE)
    end
    pure(bb, c.x, c.y, c.w, c.h)
end

-- Diagonais pretas grossas com "pesponto" branco tracejado e o sol de cordel no centro (MENU).
function T:sides_decorate(bb, l)
    local s = l.w / 1072
    local band, core = max(10, rnd(14 * s)), max(3, rnd(4 * s))
    local dash, period = rnd(22 * s), rnd(36 * s)
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        Draw.rect(bb, x - band / 2, y, band, 1, BLACK)
        Draw.rect(bb, l.w - x - band / 2, y, band, 1, BLACK)
        if y % period < dash then
            Draw.rect(bb, x - core / 2, y, core, 1, WHITE)
            Draw.rect(bb, l.w - x - core / 2, y, core, 1, WHITE)
        end
    end
    local m = l.menu
    local d = rnd(m.r * 2.7)
    Draw.ellipse(bb, m.cx, m.cy, m.r * 1.02, m.r * 1.02, WHITE)
    self:image(bb, "sol.png", floor(m.cx - d / 2), floor(m.cy - d / 2), d, d, { threshold = 128 })
end

-- Tempo: nas pontas da faixa preta (texto branco) ou em caixinhas brancas acima e abaixo do sol.
function T.clock_spots(_, kind, l)
    if kind == "sides" then
        local m = l.menu
        local k = m.r / 64
        local w, h, gap = rnd(120 * k), rnd(50 * k), rnd(46 * k)
        local x = floor(m.cx - w / 2)
        return {
            { x = x, y = floor(m.cy + m.r * 1.35 + gap - h / 2), w = w, h = h, rotation = 0, px = 30 * k, box = true },
            { x = x, y = floor(m.cy - m.r * 1.35 - gap - h / 2), w = w, h = h, rotation = 180, px = 30 * k, box = true },
        }
    end
    local c = l.center
    local k = c.h / 86
    local w, h = rnd(150 * k), c.h - 4
    local y = c.y + 2
    local pad = rnd(24 * k)
    return {
        { x = c.x + pad, y = y, w = w, h = h, rotation = 0, px = 34 * k, dark = true },
        { x = c.x + c.w - pad - w, y = y, w = w, h = h, rotation = 180, px = 34 * k, dark = true },
    }
end

function T.clock(_, bb, sp, text)
    local t = Blitbuffer.new(sp.w, sp.h, bb:getType())
    if sp.box then
        t:fill(WHITE)
        frame(t, 0, 0, sp.w, sp.h, 4, BLACK)
        Draw.text(t, sp.w / 2, sp.h / 2, text, sp.px, { bold = true })
    else
        t:fill(sp.dark and BLACK or WHITE)
        Draw.text(t, sp.w / 2, sp.h / 2, text, sp.px, { bold = true, color = sp.dark and WHITE or BLACK })
    end
    t = Draw.orient(t, sp.rotation)
    bb:blitFrom(t, sp.x, sp.y, 0, 0, sp.w, sp.h)
    t:free()
    pure(bb, sp.x, sp.y, sp.w, sp.h)
end

-- Sorteio: caixa de carimbo; o resultado final fica preto com o tracejado branco.
function T.dice(_, bb, r, text, final)
    local k = r.w / 240
    local fg = BLACK
    if final then
        stamp_on(bb, r, k)
        fg = WHITE
    else
        bb:paintRect(r.x, r.y, r.w, r.h, WHITE)
        frame(bb, r.x, r.y, r.w, r.h, rnd(12 * k), BLACK)
        frame(bb, r.x + rnd(20 * k), r.y + rnd(20 * k), r.w - 2 * rnd(20 * k), r.h - 2 * rnd(20 * k), 4, BLACK)
    end
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, 100 * k, { bold = true, color = fg })
    pure(bb, r.x, r.y, r.w, r.h)
end

-- Campo unico: titulo de tipo de madeira, caixa de fio duplo, botao OK de carimbo.
function T.field(_, bb, ctx)
    local l, k = ctx.l, ctx.k
    bb:fill(WHITE)
    local t = l.title
    local title = upper(ctx.title)
    local tpx = t.size
    while tpx > 10 and spaced_width(title, tpx, "bold", floor(tpx * 0.12)) > l.w - 40 * k do tpx = floor(tpx * 0.92) end
    spaced(bb, l.w / 2, t.cy, title, tpx, "bold", BLACK, floor(tpx * 0.12))
    Draw.text(bb, l.w / 2, t.sub_cy, ctx.hint, t.sub_size)
    local m = l.mini
    if ctx.poison then
        local dh = floor(m.h * 0.85)
        local dw = rnd(dh * 0.75)
        T:image(bb, "gota.png", floor(m.x + m.w / 2 - dw / 2), floor(m.y + m.h / 2 - dh / 2), dw, dh, { threshold = 128 })
    else
        local inset = rnd(4 * k)
        for _, c in ipairs(ctx.cells) do
            local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
            local cx, cy = r.x + r.w / 2, r.y + r.h / 2
            local size = min(30 * k, r.h * 0.45, r.w * 0.28)
            if c.role == "source" then
                stamp_on(bb, r, k * 0.7)
                Draw.text(bb, cx, cy, I18n.player(c.index), size * 1.2, { bold = true, color = WHITE })
            elseif c.role == "owner" then
                frame(bb, r.x, r.y, r.w, r.h, max(5, rnd(8 * k)), BLACK)
                Draw.text(bb, cx, cy, I18n.t("you"), size, { bold = true })
            else
                frame(bb, r.x, r.y, r.w, r.h, 4, BLACK)
                Draw.text(bb, cx, cy, I18n.player(c.index), size)
            end
        end
    end

    local f = l.field
    local ft = max(6, rnd(10 * k))
    frame(bb, f.x, f.y, f.w, f.h, ft, BLACK)
    local fi = ft + max(5, rnd(7 * k))
    frame(bb, f.x + fi, f.y + fi, f.w - 2 * fi, f.h - 2 * fi, 4, BLACK)
    local cy = f.y + f.h / 2 - 30 * k
    local gdx, gs = 90 * k, 80 * k
    bar_minus(bb, f.x + gdx, cy, gs, BLACK)
    bar_plus(bb, f.x + f.w - gdx, cy, gs, BLACK)
    local v = ctx.value
    local px = Draw.fit_px(#v > 1 and v or "00", f.w - 2 * (gdx + gs), f.h * 0.6, "number")
    Draw.text(bb, l.w / 2, cy, v, px, { font = "number" })
    if ctx.delta then
        local size = rnd(56 * k)
        Draw.text(bb, l.w / 2, Delta.place(cy, px, size, f.y + rnd(50 * k), Draw.cap("number")), ctx.delta, size, { font = "number" })
    end
    Draw.text(bb, l.w / 2, f.y + f.h - 80 * k, ctx.note, 44 * k, { bold = ctx.note_bold })

    local b = l.button
    stamp_on(bb, b, k)
    Draw.centered(bb, b, I18n.t("field_ok"), rnd(52 * k), "bold", WHITE)
    pure(bb, 0, 0, l.w, l.h)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido, mas o tema e preto e branco chapado)

-- Moldura da pagina: borda de 10 px e fio de 4 px por dentro.
function T.menu_background(_, bb, w, h)
    bb:paintRect(0, 0, w, h, WHITE)
    local s = w / 1072
    frame(bb, rnd(16 * s), rnd(16 * s), w - 2 * rnd(16 * s), h - 2 * rnd(16 * s), rnd(10 * s), BLACK)
    frame(bb, rnd(36 * s), rnd(36 * s), w - 2 * rnd(36 * s), h - 2 * rnd(36 * s), 4, BLACK)
end

-- Sociedade, emblema entalhado, "SAMV" e "MTG LIFE COUNTER" (imagem pronta). Abaixo de ~300 px de
-- emblema usa a versao sem os raios do sol.
local HEAD_W, HEAD_H, EMBLEM_W = 816, 654, 450
function T:start_header(bb, r)
    local s = r.w / 1072
    local top = r.y + rnd(46 * s)
    local aw, ah = r.w - 2 * rnd(48 * s), r.h - rnd(46 * s) - rnd(6 * s)
    local scale = min(1, aw / HEAD_W, ah / HEAD_H)
    local w, h = rnd(HEAD_W * scale), rnd(HEAD_H * scale)
    local name = EMBLEM_W * scale < 300 and "header_small.png" or "header.png"
    self:image(bb, name, r.x + floor((r.w - w) / 2), top, w, h)
end

-- Rodape: so a versao, num rotulo branco que corta o fio de baixo da moldura.
function T.footer(_, bb, r, text)
    local H, W = bb:getHeight(), bb:getWidth()
    local s = W / 1072
    local label = text:match("(v%d+)%s*$") or text
    local px = rnd(26 * s)
    local w = Draw.text_width(label, px, "bold") + 2 * rnd(22 * s)
    local y0, y1 = H - rnd(44 * s), H - rnd(12 * s)
    bb:paintRect(floor(W / 2 - w / 2), y0, w, y1 - y0, WHITE)
    Draw.text(bb, W / 2, floor((y0 + y1) / 2), label, px, { bold = true })
end

-- Titulo entalhado (imagem pronta para os textos conhecidos) e o friso de serra embaixo.
local TITLES = { ["NOVA PARTIDA"] = "t_nova_partida.png", ["NEW GAME"] = "t_new_game.png", ["TEMA"] = "t_tema.png",
                 ["THEME"] = "t_theme.png", ["MENU"] = "t_menu.png" }
function T:screen_title(bb, r, text)
    local s = r.w / 1072
    local label = upper(text)
    local file = TITLES[label]
    local cy = r.y + floor(r.h * 0.44)
    if file then
        local iw, ih = require("ui/images").size(self:asset(file))
        local th = min(rnd(ih * s), floor(r.h * 0.62))
        local w = min(r.w - 2 * rnd(60 * s), rnd(iw * th / ih))
        local h = rnd(ih * w / iw)
        self:image(bb, file, r.x + floor((r.w - w) / 2), floor(cy - h / 2), w, h)
    else
        local px = rnd(80 * s)
        while px > 20 and spaced_width(label, px, "brand", 4) > r.w - 120 * s do px = floor(px * 0.92) end
        spaced(bb, r.x + r.w / 2, cy, label, px, "brand", BLACK, 4)
    end
    serra(bb, rnd(40 * s), r.w - rnd(40 * s), r.y + r.h - rnd(12 * s), rnd(13 * s), 5, BLACK)
end

-- Botao de carimbo: o principal (e o marcado) preto com tracejado branco; os outros com borda.
function T.menu_button(_, bb, r, text, state)
    state = state or {}
    local fg = BLACK
    if state.primary or state.selected then
        stamp_on(bb, r)
        fg = WHITE
    else
        bb:paintRect(r.x, r.y, r.w, r.h, WHITE)
        local color = state.disabled and GRAY or BLACK
        frame(bb, r.x, r.y, r.w, r.h, state.id == "new" and 8 or 5, color)
        fg = color
    end
    local px = floor(r.h * 0.42)
    local cy = r.y + floor(r.h / 2)
    if not state.badge then
        Draw.centered(bb, r, text, px, "bold", fg)
        return
    end
    local bpx = floor(px * 0.72)
    local bw = Draw.text_width(state.badge, bpx, "bold") + floor(bpx * 1.1)
    local bh = floor(bpx * 1.6)
    local gap = floor(px * 0.5)
    local tw = Draw.text_width(text, px, "bold")
    local x0 = r.x + floor((r.w - tw - gap - bw) / 2)
    Draw.text(bb, x0, cy, text, px, { bold = true, color = fg, align = "left" })
    local inv = state.primary or state.selected
    Draw.fill_round(bb, { x = x0 + tw + gap, y = floor(cy - bh / 2), w = bw, h = bh }, inv and WHITE or BLACK, floor(bh / 2))
    Draw.text(bb, x0 + tw + gap + bw / 2, cy, state.badge, bpx, { bold = true, color = inv and BLACK or WHITE })
end

-- Idioma: duas caixas com a bandeira chapada; a ativa com borda grossa e o nome em negrito.
function T:language(bb, r, active)
    local gap = floor(r.w * 0.022)
    local half = floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        frame(bb, box.x, box.y, box.w, box.h, on and 12 or 5, BLACK)
        local fh = floor(r.h * (lang == "en" and 0.5 or 0.55))
        local fw = floor(fh * 96 / (lang == "en" and 60 or 66) + 0.5)
        local name = I18n.t("lang_" .. lang)
        local px = floor(r.h * 0.36)
        local role = on and "bold" or "regular"
        local nw = Draw.text_width(name, px, role)
        local sp = floor(px * 0.6)
        local x = box.x + floor((box.w - fw - sp - nw) / 2)
        local cy = box.y + floor(r.h / 2)
        self:image(bb, "flag_" .. lang .. ".png", x, floor(cy - fh / 2), fw, fh)
        Draw.text(bb, x + fw + sp, cy, name, px, { font = role, align = "left" })
    end
end

-- Rotulo de secao: CAIXA ALTA espacada e um traco grosso depois; desativado em cinza com a nota.
function T.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local px = floor(r.h * 0.5)
    local cy = r.y + floor(r.h * 0.5)
    local tw = spaced(bb, r.x + rnd(22 * r.h / 60), cy, upper(text), px, "bold", fg, floor(px * 0.2), "left")
    local x = r.x + rnd(22 * r.h / 60) + tw + floor(px * 0.5)
    local dw, dh = floor(px * 1.25), max(6, floor(px * 0.25))
    Draw.rect(bb, x, cy - dh / 2, dw, dh, fg)
    if state.note then
        Draw.text(bb, x + dw + floor(px * 0.5), cy, state.note, floor(px * 0.9), { color = fg, align = "left" })
    end
end

local function option_box(bb, r, selected)
    if selected then
        stamp_on(bb, r)
        return WHITE
    end
    bb:paintRect(r.x, r.y, r.w, r.h, WHITE)
    frame(bb, r.x, r.y, r.w, r.h, 7, BLACK)
    return BLACK
end

function T.player_count(_, bb, r, n, selected)
    local w = min(r.w, floor(r.h * 160 / 150))
    local box = { x = r.x + floor((r.w - w) / 2), y = r.y, w = w, h = r.h }
    local fg = option_box(bb, box, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, tostring(n), floor(r.h * 0.6), { font = "number", color = fg })
end

function T.life_option(_, bb, r, life, label, selected)
    local fg = option_box(bb, r, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + floor(r.h * 0.42), tostring(life), floor(r.h * 0.54), { font = "number", color = fg })
    Draw.text(bb, r.x + r.w / 2, r.y + floor(r.h * 0.8), label, floor(r.h * 0.15), { color = fg })
end

-- Previa da mesa de 4 como no mockup: quadrados de borda grossa com os numeros (os de cima girados).
function T.preview(_, bb, s, kind, color)
    color = color or BLACK
    local px = floor(s.w * 0.15)
    local t = max(4, floor(s.w * 0.035))
    if kind == "rows" then
        local gap = floor(s.h * 0.04)
        for _, c in ipairs(Layout.seats(4, s.w, s.h, gap)) do
            local r = { x = s.x + c.x + 2, y = s.y + c.y, w = c.w - 4, h = c.h }
            frame(bb, r.x, r.y, r.w, r.h, t, color)
            rot_text(bb, r.x + r.w / 2, r.y + r.h / 2, tostring(c.index), px, { bold = true, color = color }, c.rotation)
        end
        return
    end
    frame(bb, s.x, s.y, s.w, s.h, t, color)
    for y = 0, s.h - 1 do
        local x = (y + 0.5) * s.w / s.h
        Draw.rect(bb, s.x + x - t / 2, s.y + y, t, 1, color)
        Draw.rect(bb, s.x + s.w - x - t / 2, s.y + y, t, 1, color)
    end
    local cx, cy = s.x + s.w / 2, s.y + s.h / 2
    local o = { bold = true, color = color }
    rot_text(bb, cx, s.y + s.h * 0.82, "1", px, o, 0)
    rot_text(bb, s.x + s.w * 0.19, cy, "2", px, o, 90)
    rot_text(bb, cx, s.y + s.h * 0.18, "3", px, o, 180)
    rot_text(bb, s.x + s.w * 0.81, cy, "4", px, o, 270)
end

-- Cartao da mesa de 4: o marcado com borda de 12 px e barra preta embaixo; desativado em cinza.
function T:seating_option(bb, r, kind, label, selected, disabled)
    local on = selected and not disabled
    local color = disabled and GRAY or BLACK
    bb:paintRect(r.x, r.y, r.w, r.h, WHITE)
    frame(bb, r.x, r.y, r.w, r.h, on and 12 or 6, color)
    if on then bb:paintRect(r.x, r.y + r.h - 16, r.w, 16, BLACK) end
    local pw = floor(min(r.w * 0.46, r.h * 0.48 * 210 / 168))
    local ph = floor(pw * 168 / 210)
    local s = { x = r.x + floor((r.w - pw) / 2), y = r.y + floor(r.h * 0.17), w = pw, h = ph }
    self:preview(bb, s, kind, color)
    local px = floor(r.h * 0.085)
    Draw.text(bb, r.x + r.w / 2, s.y + s.h + floor(r.h * 0.15), label, px, { font = on and "bold" or "regular", color = color })
end

function T.theme_option(_, bb, r, name, selected)
    local fg = BLACK
    if selected then
        stamp_on(bb, r)
        fg = WHITE
    else
        bb:paintRect(r.x, r.y, r.w, r.h, WHITE)
        frame(bb, r.x, r.y, r.w, r.h, 5, BLACK)
    end
    Draw.centered(bb, r, name, floor(r.h * 0.45), "bold", fg)
end

return T
