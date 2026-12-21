-- Tema Moderno: implementa design/themes/02-moderno (mockups e NOTAS.md no checkout principal).
-- Placar de e-sports em preto e branco: grade rigida, blocos chapados, cantos retos, maiusculas
-- geometricas (URW Gothic) e numeros em Lato Black. Na tela de jogo tudo e desenhado nativo
-- (retangulos e texto) e o texto passa por um limiar no fim (bw), para nao sobrar cinza do
-- anti-aliasing da fonte. Unica imagem: o topo da tela inicial (assets/moderno/hero.png).
local Base = require("ui/themes/base")
local Blitbuffer = require("ffi/blitbuffer")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Images = require("ui/images")
local Layout = require("core.layout")
local ffi = require("ffi")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local GRAY = Blitbuffer.Color8(0x99)
local LIGHT = Blitbuffer.Color8(0xBB)

local T = Base:extend{
    id = "moderno",
    fonts = {
        regular = "fonts/Lato-Regular.ttf",
        bold = "fonts/Lato-Bold.ttf",       -- legendas, rotulos
        number = "fonts/Lato-Black.ttf",    -- vida e numeros
        geo = "fonts/URWGothic-Demi.otf",   -- titulos e botoes em MAIUSCULAS
    },
    caps = { number = 0.72, bold = 0.72, regular = 0.72 },
    header_ratio = 0.45,
    menu_margin = 0.05,
    new_game_buttons = "row",
    menu_refresh = "full", -- topo meio preto: sair dele com atualizacao parcial deixa fantasma
}

local function rnd(v) return math.floor(v + 0.5) end

---------------------------------------------------------------------------------------------------
-- Ajudantes

-- Limiar: tons < 128 viram preto, o resto branco (o texto sai com anti-aliasing; na tela de jogo
-- so pode haver preto e branco puros). Ponteiro direto (LuaJIT compila o laco); so em blitbuffer
-- recem-criado (sem rotacao), BB8 (Kindle) ou RGB32 (emulador); outros tipos pelo caminho lento.
local LUT = ffi.new("uint8_t[256]")
for i = 0, 255 do LUT[i] = i < 128 and 0 or 255 end
local function bw(bb, x, y, w, h)
    local bw_, bh_ = bb:getWidth(), bb:getHeight()
    x, y = math.max(0, math.floor(x or 0)), math.max(0, math.floor(y or 0))
    w = math.min(bw_ - x, math.floor(w or bw_))
    h = math.min(bh_ - y, math.floor(h or bh_))
    if w <= 0 or h <= 0 then return end
    local t = bb:getType()
    local bpp = (t == Blitbuffer.TYPE_BB8 and 1) or (t == Blitbuffer.TYPE_BBRGB32 and 4) or nil
    if bpp and bb:getRotation() == 0 then
        local p, stride = ffi.cast("uint8_t *", bb.data), tonumber(bb.stride)
        local n = w * bpp - 1
        for yy = y, y + h - 1 do
            local row = p + yy * stride + x * bpp
            for i = 0, n do row[i] = LUT[row[i]] end
        end
        return
    end
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local v = bb:getPixel(xx, yy):getColor8().a
            bb:setPixel(xx, yy, v < 128 and BLACK or WHITE)
        end
    end
end
T.bw = bw

-- Desenha em uma copia do retangulo r de bb (sem rotacao), passa o limiar e devolve. Para pintar
-- texto direto na tela (barra central, relogio, dado), que pode estar girada.
local function on_copy(bb, r, rotation, fn)
    local t = Blitbuffer.new(r.w, r.h, bb:getType())
    t:blitFrom(bb, 0, 0, r.x, r.y, r.w, r.h)
    rotation = rotation or 0
    t = Draw.orient(t, (360 - rotation) % 360)
    fn(t, t:getWidth(), t:getHeight())
    bw(t)
    t = Draw.orient(t, rotation)
    bb:blitFrom(t, r.x, r.y, 0, 0, r.w, r.h)
    t:free()
end

-- MAIUSCULAS com os acentos do portugues (string.upper so mexe no ASCII).
local UP = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í",
             ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ç"] = "Ç" }
local function upper(s)
    return (s:upper():gsub("\195[\128-\191]", function(c) return UP[c] or c end))
end
T.upper = upper

local function chars(s)
    local out = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
    return out
end

-- Largura do texto com espacamento extra entre letras (em fracao do tamanho).
local function spaced_width(text, px, role, sp)
    if not sp or sp == 0 then return Draw.text_width(text, px, role) end
    local w, cs = 0, chars(text)
    for i, ch in ipairs(cs) do
        w = w + Draw.text_width(ch, px, role)
        if i < #cs then w = w + px * sp end
    end
    return math.floor(w + 0.5)
end

-- Texto com espacamento entre letras (a TextWidget nao tem letter-spacing): letra a letra.
local function spaced(bb, x, cy, text, px, role, color, sp, align)
    if not sp or sp == 0 then
        return Draw.text(bb, x, cy, text, px, { font = role, color = color, align = align })
    end
    local w = spaced_width(text, px, role, sp)
    local left = align == "left" and x or align == "right" and x - w or x - w / 2
    for _, ch in ipairs(chars(text)) do
        left = left + Draw.text(bb, left, cy, ch, px, { font = role, color = color, align = "left" }) + px * sp
    end
    return w
end

-- Maior tamanho (ate px) em que o texto espacado cabe em max_w.
local function fit_spaced(text, px, role, sp, max_w)
    while px > 8 and spaced_width(text, px, role, sp) > max_w do px = math.floor(px * 0.92) end
    return px
end

local function fill(bb, r, color) Draw.rect(bb, r.x, r.y, r.w, r.h, color) end
local function frame(bb, r, lw, color) bb:paintBorder(r.x, r.y, r.w, r.h, lw, color or BLACK) end

-- Barras retas do - e do + (14 x 54 no mockup).
local function minus(bb, cx, cy, s, color)
    local t = math.max(4, rnd(s * 0.26))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color)
end
local function plus(bb, cx, cy, s, color)
    local t = math.max(4, rnd(s * 0.26))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color)
    Draw.rect(bb, cx - t / 2, cy - s / 2, t, s, color)
end

-- Seta reta (haste e ponta) de largura s, para a direita (dir = 1) ou esquerda (-1).
local function arrow(bb, cx, cy, s, color, dir)
    dir = dir or 1
    local t = math.max(3, rnd(s * 0.11))
    local head = rnd(s * 0.36)
    local x0 = cx - s / 2
    if dir > 0 then Draw.rect(bb, x0, cy - t / 2, s - head * 0.5, t, color)
    else Draw.rect(bb, x0 + head * 0.5, cy - t / 2, s - head * 0.5, t, color) end
    for i = 0, head - 1 do
        local hh = (head - i) * 0.85
        local x = dir > 0 and (cx + s / 2 - head + i) or (cx - s / 2 + head - 1 - i)
        Draw.rect(bb, x, cy - hh, 1, 2 * hh, color)
    end
end

-- Bloco chapado com texto (etiqueta "P1", "VOCE", selo): devolve o retangulo.
local function block(bb, x, cy, h, text, px, role, fg, bg, align, sp)
    local pad = rnd(h * 0.32)
    local w = spaced_width(text, px, role, sp) + 2 * pad
    local left = align == "left" and x or align == "right" and x - w or x - math.floor(w / 2)
    local r = { x = math.floor(left), y = math.floor(cy - h / 2), w = w, h = math.floor(h) }
    fill(bb, r, bg)
    spaced(bb, r.x + pad, cy, text, px, role, fg, sp, "left")
    return r
end

local function out_word() return I18n.lang() == "pt" and "FORA" or "OUT" end

---------------------------------------------------------------------------------------------------
-- Tela de jogo

-- Etiqueta "P1" (ou "P3 comeca"): bloco preto no canto, texto branco.
local function label(bb, ctx, x, cy, h, fg, bg, align)
    local text = ctx.starter and upper(I18n.t("starts_badge", { player = ctx.label })) or ctx.label
    local px = rnd(h * (ctx.starter and 0.5 or 0.62))
    return block(bb, x, cy, h, text, px, "number", bg, fg, align, ctx.starter and 0.04 or 0)
end

-- Quadradinhos do dano de comandante: contorno reto; "VOCE" em bloco cheio; o zero em Lato Bold
-- menor e o dano em Lato Black maior (o peso diferencia, sem cinza).
local function cells(bb, ctx, fg, bg, k)
    local ix, iy = rnd(5 * k), rnd(2 * k)
    local lw = math.max(2, rnd(5 * k))
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + ix, y = c.y + iy, w = c.w - 2 * ix, h = c.h - 2 * iy }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            fill(bb, r, fg)
            local word = upper(I18n.t("you"))
            local px = fit_spaced(word, math.min(26 * k, r.h * 0.4), "geo", 0.06, r.w - 2 * lw - 4)
            spaced(bb, cx, cy, word, px, "geo", bg, 0.06)
        else
            frame(bb, r, lw, fg)
            local v = c.value
            if v > 0 then
                local digits = #tostring(v)
                Draw.text(bb, cx, cy, tostring(v), math.min(48 * k, r.h * 0.62, (r.w - 2 * lw) * (digits > 1 and 0.42 or 0.7)),
                    { font = "number", color = fg })
            else
                Draw.text(bb, cx, cy, "0", math.min(32 * k, r.h * 0.46), { font = "bold", color = fg })
            end
        end
    end
end

-- Variacao recente ("-3"): caixa com contorno.
local function delta_box(bb, x, cy, text, px, k, fg, bg, align)
    local h = rnd(px * 1.35)
    local pad = rnd(px * 0.3)
    local tw = Draw.text_width(text, px, "number")
    local w = tw + 2 * pad
    local left = align == "right" and x - w or align == "left" and x or x - math.floor(w / 2)
    local r = { x = math.floor(left), y = math.floor(cy - h / 2), w = w, h = h }
    fill(bb, r, bg)
    frame(bb, r, math.max(2, rnd(5 * k)), fg)
    Draw.text(bb, r.x + r.w / 2, cy, text, px, { font = "number", color = fg })
end

-- Gota do veneno e o numero (zero em Lato Bold, valor em Lato Black).
local function poison(bb, ctx, cx, cy, drop, px, fg, horizontal)
    local v = ctx.poison
    if horizontal then
        Draw.drop(bb, cx - drop * 0.45, cy, drop, fg)
        Draw.text(bb, cx + drop * 0.05, cy, tostring(v), px, { font = v > 0 and "number" or "bold", color = fg, align = "left" })
    else
        local i = ctx.g.icon
        Draw.drop(bb, cx, cy - i.drop_dy, drop, fg)
        Draw.text(bb, cx, cy + i.text_dy, tostring(v), px, { font = v > 0 and "number" or "bold", color = fg })
    end
end

-- Caveira geometrica e "FORA" espacado embaixo.
local function out_mark(bb, cx, top, bottom, max_w, k, fg, bg)
    local word_px = math.max(14, rnd(40 * k))
    local gap = rnd(word_px * 0.7)
    local s = math.floor(math.min(bottom - top - word_px - gap, max_w))
    local total = s + gap + word_px
    local y0 = top + math.floor((bottom - top - total) / 2)
    Draw.skull(bb, cx, y0 + s / 2, s, fg, bg)
    spaced(bb, cx, y0 + s + gap + word_px / 2, out_word(), word_px, "geo", fg, 0.3)
end

function T:panel(bb, ctx)
    local g, pw, ph, k = ctx.g, ctx.w, ctx.h, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    -- Calha preta de 12 px entre os paineis: 6 de cada lado.
    bb:fill(BLACK)
    local gut = math.max(3, rnd(6 * k))
    local a = { x = gut, y = gut, w = pw - 2 * gut, h = ph - 2 * gut }
    if not ctx.out then fill(bb, a, WHITE) end

    local lh = rnd(64 * k)
    label(bb, ctx, a.x, a.y + lh / 2, lh, fg, bg, "left")

    -- Faixa de baixo: traco de 6 px, gota e miniatura.
    local s = g.strip
    Draw.rect(bb, s.x, s.y, s.w, math.max(3, rnd(6 * k)), fg)
    local i = g.icon
    poison(bb, ctx, i.cx, i.cy + rnd(6 * k), i.drop, rnd(i.text_size * 1.1), fg)
    cells(bb, ctx, fg, bg, k)

    minus(bb, g.glyph.dx, g.gy, g.glyph.size, fg)
    plus(bb, pw - g.glyph.dx, g.gy, g.glyph.size, fg)
    if ctx.out then
        out_mark(bb, pw / 2, g.top_y - rnd(10 * k), g.bot_y - rnd(10 * k), g.life_w * 0.62, k, fg, bg)
    else
        local txt = tostring(ctx.life)
        local px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, g.bot_y - g.top_y, "number")
        Draw.text(bb, pw / 2, g.gy, txt, px, { font = "number", color = fg })
    end
    if ctx.delta then
        local px = rnd(g.label.size * 1.0)
        delta_box(bb, a.x + a.w - rnd(14 * k), a.y + lh / 2 + rnd(4 * k), ctx.delta, px, k, fg, bg, "right")
    end
    bw(bb)
end

function T:side_panel(bb, ctx)
    local g, uw, k = ctx.g, ctx.w, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)

    local lh = rnd(56 * k)
    label(bb, ctx, uw / 2, g.label.cy, lh, fg, bg)

    local s = g.strip
    frame(bb, s, math.max(3, rnd(5 * k)), fg)
    local i = g.icon
    poison(bb, ctx, i.cx, i.cy, i.drop, rnd(i.text_size * 1.1), fg, true)
    cells(bb, ctx, fg, bg, k)

    minus(bb, g.minus.cx, g.minus.cy, g.glyph, fg)
    plus(bb, g.plus.cx, g.plus.cy, g.glyph, fg)
    local n = g.number
    local number_px = g.skull / 0.72
    if ctx.out then
        out_mark(bb, uw / 2, n.y, n.y + n.h, n.w * 0.7, k, fg, bg)
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        Draw.text(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local px = rnd(g.delta_size * 0.9)
        local cap = Draw.cap("number")
        local min_cy = g.label.cy + math.floor(lh / 2 + px * 0.7 + 6 * k)
        delta_box(bb, uw / 2, Delta.place(g.gy, number_px, px, min_cy, cap) - rnd(8 * k), ctx.delta, px, k, fg, bg)
    end
    bw(bb)
end

-- Fundo preto: aparece nas calhas entre os paineis.
function T.board_background(_, bb, l)
    bb:paintRect(0, 0, l.w, l.h, BLACK)
end

-- Faixa central preta; "MENU" num bloco branco com letras espacadas.
function T.center_bar(_, bb, c)
    local k = c.h / 86
    fill(bb, c, BLACK)
    local bw_, bh = rnd(260 * k), rnd(60 * k)
    local r = { x = c.x + math.floor((c.w - bw_) / 2), y = c.y + math.floor((c.h - bh) / 2), w = bw_, h = bh }
    on_copy(bb, r, 0, function(t, w, h)
        t:fill(WHITE)
        spaced(t, w / 2, h / 2, upper(I18n.t("menu_button")), rnd(34 * k), "geo", BLACK, 0.2)
    end)
end

-- Diagonais de 14 px e o disco preto central com anel branco e as tres barras do menu.
function T.sides_decorate(_, bb, l)
    local t = math.max(6, rnd(14 * l.w / 1072))
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        Draw.rect(bb, x - t / 2, y, t, 1, BLACK)
        Draw.rect(bb, l.w - x - t / 2, y, t, 1, BLACK)
    end
    local m = l.menu
    local ring = math.max(3, rnd(m.r * 0.08))
    Draw.ellipse(bb, m.cx, m.cy, m.r + ring * 2, m.r + ring * 2, BLACK)
    Draw.ellipse(bb, m.cx, m.cy, m.r + ring, m.r + ring, WHITE)
    Draw.ellipse(bb, m.cx, m.cy, m.r, m.r, BLACK)
    local bw_, bh = math.floor(m.r * 0.9), math.max(4, math.floor(m.r * 0.15))
    for j = -1, 1 do
        Draw.rect(bb, m.cx - bw_ / 2, m.cy + j * m.r * 0.34 - bh / 2, bw_, bh, WHITE)
    end
end

-- Tempo em Lato Bold, na cor que contrasta com o que esta embaixo (faixa preta, painel branco ou
-- o triangulo preto de quem esta fora).
function T.clock(_, bb, sp, text)
    on_copy(bb, sp, sp.rotation, function(t, w, h)
        local under = t:getPixel(math.floor(w / 2), math.floor(h / 2)):getColor8().a
        local px = sp.px * 1.15
        Draw.text(t, w / 2, h / 2, text, px, { font = "bold", color = under < 128 and WHITE or BLACK })
    end)
end

function T.dice(_, bb, r, text, final)
    local k = r.w / 240
    on_copy(bb, r, 0, function(t, w, h)
        t:fill(WHITE)
        local ow, lw = rnd(6 * k), rnd(12 * k)
        Draw.rect(t, ow, ow, w - 2 * ow, h - 2 * ow, BLACK)
        if not final then Draw.rect(t, ow + lw, ow + lw, w - 2 * (ow + lw), h - 2 * (ow + lw), WHITE) end
        Draw.text(t, w / 2, h / 2, text, 100 * k, { font = "number", color = final and WHITE or BLACK })
    end)
end

-- Campo unico, "em pe" para o dono: como o do base, com cantos retos e as fontes do tema.
function T.field(_, bb, ctx)
    local l, k = ctx.l, ctx.k
    bb:fill(WHITE)
    local t = l.title
    Draw.text(bb, l.w / 2, t.cy, upper(ctx.title), t.size * 0.9, { font = "geo" })
    Draw.text(bb, l.w / 2, t.sub_cy, ctx.hint, t.sub_size, { font = "bold" })
    local m = l.mini
    if ctx.poison then
        Draw.drop(bb, m.x + m.w / 2, m.y + m.h / 2, m.h * 0.8, BLACK)
    else
        local inset = rnd(4 * k)
        for _, c in ipairs(ctx.cells) do
            local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
            local cx, cy = r.x + r.w / 2, r.y + r.h / 2
            local size = math.min(30 * k, r.h * 0.45, r.w * 0.28)
            if c.role == "source" then
                fill(bb, r, BLACK)
                Draw.text(bb, cx, cy, I18n.player(c.index), size * 1.2, { font = "number", color = WHITE })
            elseif c.role == "owner" then
                frame(bb, r, math.max(3, rnd(6 * k)))
                spaced(bb, cx, cy, upper(I18n.t("you")), size * 0.9, "geo", BLACK, 0.06)
            else
                frame(bb, r, math.max(2, rnd(3 * k)))
                Draw.text(bb, cx, cy, I18n.player(c.index), size, { font = "bold" })
            end
        end
    end

    local f = l.field
    frame(bb, f, math.max(4, rnd(8 * k)))
    local cy = f.y + f.h / 2 - 30 * k
    local gdx, gs = 90 * k, 80 * k
    minus(bb, f.x + gdx, cy, gs, BLACK)
    plus(bb, f.x + f.w - gdx, cy, gs, BLACK)
    local v = ctx.value
    local px = Draw.fit_px(#v > 1 and v or "00", f.w - 2 * (gdx + gs), f.h * 0.6, "number")
    Draw.text(bb, l.w / 2, cy, v, px, { font = "number" })
    if ctx.delta then
        local size = rnd(52 * k)
        delta_box(bb, l.w / 2, Delta.place(cy, px, size, f.y + rnd(60 * k), Draw.cap("number")), ctx.delta, size, k, BLACK, WHITE)
    end
    Draw.text(bb, l.w / 2, f.y + f.h - 80 * k, ctx.note, 40 * k, { font = ctx.note_bold and "number" or "bold" })

    local b = l.button
    fill(bb, b, BLACK)
    spaced(bb, b.x + b.w / 2, b.y + b.h / 2, upper(I18n.t("field_ok")), fit_spaced(upper(I18n.t("field_ok")), 50 * k, "geo", 0.06, b.w - 40 * k), "geo", WHITE, 0.06)
    bw(bb)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido)

function T.menu_background(_, bb, w, h)
    bb:paintRect(0, 0, w, h, WHITE)
end

-- Topo preto com o emblema e "SAMV" (hero.png, sem a aba), a versao a esquerda e a aba
-- "MTG LIFE COUNTER" branca no canto direito.
function T:start_header(bb, r, info)
    fill(bb, r, BLACK)
    local tab_h = rnd(r.h * 0.1)
    self:image(bb, "hero.png", r.x, r.y + math.floor(tab_h * 0.4), r.w, r.h - math.floor(tab_h * 0.4), { fit = "contain" })
    local px = rnd(tab_h * 0.4)
    block(bb, r.x + r.w, r.y + tab_h / 2, tab_h, "MTG LIFE COUNTER", px, "geo", BLACK, WHITE, "right", 0.12)
    if info and info.version then
        spaced(bb, r.x + rnd(tab_h * 0.44), r.y + tab_h / 2, "v" .. tostring(info.version), rnd(tab_h * 0.36), "bold", LIGHT, 0.1, "left")
    end
end

function T.footer(_, bb, r, text)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, math.floor(r.h * 0.42), { font = "bold", color = GRAY })
end

-- Faixa preta do topo ate o fim do retangulo do titulo, titulo branco a esquerda e "SAMV" numa aba.
function T.screen_title(_, bb, r, text)
    local W = bb:getWidth()
    local band = { x = 0, y = 0, w = W, h = r.y + r.h }
    fill(bb, band, BLACK)
    local tab_h = rnd(band.h * 0.42)
    block(bb, W, tab_h / 2, tab_h, "SAMV", rnd(tab_h * 0.42), "geo", BLACK, WHITE, "right", 0.14)
    local x0 = rnd(W * 0.052)
    local t = upper(text)
    local px = fit_spaced(t, rnd(band.h * 0.42), "geo", 0.04, W - x0 - tab_h * 3)
    spaced(bb, x0, r.y + r.h * 0.5, t, px, "geo", WHITE, 0.04, "left")
end

local function lw_of(r) return math.max(4, rnd(r.h / 22)) end

-- Botao: contorno de 6 px, texto em MAIUSCULAS a esquerda; principal = bloco preto com seta;
-- selecionado = preto; desativado = cinza; selo = bloco preto a direita.
function T.menu_button(_, bb, r, text, state)
    state = state or {}
    local lw = lw_of(r)
    local fg, bg = BLACK, WHITE
    if state.primary or state.selected then
        fill(bb, r, BLACK)
        fg, bg = WHITE, BLACK
    elseif state.disabled then
        fill(bb, r, WHITE)
        frame(bb, r, lw, GRAY)
        fg = GRAY
    else
        fill(bb, r, WHITE)
        frame(bb, r, lw)
    end
    local t = upper(text)
    local pad = rnd(math.min(r.h * 0.33, 42))
    local icon = rnd(r.h * 0.34)
    local px = rnd(math.min(r.h * 0.36, 46))
    local cy = r.y + r.h / 2
    local id = state.id
    if id == "back" then
        -- "<- VOLTAR" centrado
        px = fit_spaced(t, px, "geo", 0.04, r.w - 3 * pad - icon)
        local w = icon + rnd(px * 0.4) + spaced_width(t, px, "geo", 0.04)
        local x0 = r.x + math.floor((r.w - w) / 2)
        arrow(bb, x0 + icon / 2, cy, icon, fg, -1)
        spaced(bb, x0 + icon + rnd(px * 0.4), cy, t, px, "geo", fg, 0.04, "left")
        return
    end
    local right = r.x + r.w - pad
    if state.badge then
        local bpx = rnd(px * 0.62)
        local bh = rnd(bpx * 1.9)
        local bpad, dot = rnd(bpx * 0.6), rnd(bpx * 0.42)
        local tw = Draw.text_width(state.badge, bpx, "number")
        local box = { x = right - (tw + dot + 3 * bpad), y = math.floor(cy - bh / 2), w = tw + dot + 3 * bpad, h = bh }
        fill(bb, box, fg)
        Draw.ellipse(bb, box.x + bpad + dot / 2, cy, dot / 2, dot / 2, bg)
        Draw.text(bb, box.x + 2 * bpad + dot, cy, state.badge, bpx, { font = "number", color = bg, align = "left" })
        right = box.x - pad
    elseif state.primary or id == "start" or id == "continue" then
        arrow(bb, right - icon / 2, cy, icon, fg, 1)
        right = right - icon - pad
    elseif id == "new" then
        local s = rnd(icon * 0.8)
        local th = math.max(4, rnd(s * 0.2))
        Draw.rect(bb, right - s / 2 - s / 2, cy - th / 2, s, th, fg)
        Draw.rect(bb, right - s / 2 - th / 2, cy - s / 2, th, s, fg)
        right = right - s - pad
    end
    px = fit_spaced(t, px, "geo", 0.04, right - r.x - pad)
    spaced(bb, r.x + pad, cy, t, px, "geo", fg, 0.04, "left")
end

-- Controle segmentado: o idioma atual em preto.
function T.language(_, bb, r, active)
    local lw = lw_of(r)
    fill(bb, r, WHITE)
    frame(bb, r, lw)
    local half = math.floor(r.w / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * half, y = r.y, w = i == 1 and half or r.w - half, h = r.h }
        local on = lang == active
        if on then fill(bb, box, BLACK) end
        local fh = math.floor(r.h * 0.36)
        Draw.flag(bb, lang, box.x + box.w / 2, box.y + math.floor(r.h * 0.34), fh)
        Draw.text(bb, box.x + box.w / 2, box.y + math.floor(r.h * 0.76), I18n.t("lang_" .. lang),
            math.floor(r.h * 0.2), { font = "number", color = on and WHITE or BLACK })
    end
end

local SECTION_NO = { players = "01", life = "02", seating = "03" }

function T.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local lw = lw_of({ h = 130 })
    local cy = r.y + math.floor(r.h * 0.42)
    local px = math.floor(r.h * 0.5)
    local x = r.x
    local no = SECTION_NO[state.id]
    if no then
        x = x + Draw.text(bb, x, cy, no, math.floor(px * 0.82), { font = "number", color = fg, align = "left" }) + rnd(px * 0.55)
    end
    spaced(bb, x, cy, upper(text), px, "geo", fg, 0.1, "left")
    if state.note then
        Draw.text(bb, r.x + r.w, cy, state.note, math.floor(px * 0.72), { font = "number", color = GRAY, align = "right" })
    end
    Draw.rect(bb, r.x, r.y + r.h - lw, r.w, lw, fg)
end

local function choice(bb, r, selected)
    if selected then
        fill(bb, r, BLACK)
        return WHITE
    end
    fill(bb, r, WHITE)
    frame(bb, r, lw_of({ h = 130 }))
    return BLACK
end

function T.player_count(_, bb, r, n, selected)
    local fg = choice(bb, r, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, tostring(n), math.floor(r.h * 0.6), { font = "number", color = fg })
end

function T.life_option(_, bb, r, life, label_text, selected)
    local fg = choice(bb, r, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + math.floor(r.h * 0.4), tostring(life), math.floor(r.h * 0.6), { font = "number", color = fg })
    spaced(bb, r.x + r.w / 2, r.y + math.floor(r.h * 0.82), upper(label_text), math.floor(r.h * 0.17), "number", fg, 0.08)
end

-- Texto girado (rotation como Draw.orient) sobre um fundo conhecido.
local function text_rot(bb, cx, cy, text, px, role, fg, bg, rotation)
    local w = Draw.text_width(text, px, role) + 4
    local h = math.floor(px * 1.1)
    local t = Blitbuffer.new(w, h, bb:getType())
    t:fill(bg)
    Draw.text(t, w / 2, h / 2, text, px, { font = role, color = fg })
    t = Draw.orient(t, rotation)
    local tw, th = t:getWidth(), t:getHeight()
    bb:blitFrom(t, math.floor(cx - tw / 2), math.floor(cy - th / 2), 0, 0, tw, th)
    t:free()
end

-- Previa da mesa de 4 (fileiras ou X), em fg sobre bg.
function T.preview(_, bb, s, kind, fg, bg)
    local lw = math.max(4, rnd(s.w * 0.035))
    frame(bb, s, lw, fg)
    if kind == "rows" then
        local pad = lw * 2
        local seats = Layout.seats(4, s.w - 2 * pad, s.h - 2 * pad, math.floor(s.h * 0.06))
        for _, c in ipairs(seats) do
            local r = { x = s.x + pad + c.x + lw / 2, y = s.y + pad + c.y, w = c.w - lw, h = c.h }
            r.x = math.floor(r.x)
            fill(bb, r, fg)
            local inner = { x = r.x + lw, y = r.y + lw, w = r.w - 2 * lw, h = r.h - 2 * lw }
            fill(bb, inner, bg)
            text_rot(bb, r.x + r.w / 2, r.y + r.h / 2, I18n.player(c.index), r.w * 0.36, "number", fg, bg, c.rotation)
        end
        return
    end
    local t = math.max(3, rnd(lw * 0.8))
    for y = 0, s.h - 1 do
        local x = (y + 0.5) * s.w / s.h
        Draw.rect(bb, s.x + x - t / 2, s.y + y, t, 1, fg)
        Draw.rect(bb, s.x + s.w - x - t / 2, s.y + y, t, 1, fg)
    end
    local cx, cy = s.x + s.w / 2, s.y + s.h / 2
    Draw.ellipse(bb, cx, cy, s.w * 0.11, s.w * 0.11, fg)
    local px = s.w * 0.14
    text_rot(bb, cx, s.y + s.h * 0.8, I18n.player(1), px, "number", fg, bg, 0)
    text_rot(bb, s.x + s.w * 0.2, cy, I18n.player(2), px, "number", fg, bg, 90)
    text_rot(bb, cx, s.y + s.h * 0.2, I18n.player(3), px, "number", fg, bg, 180)
    text_rot(bb, s.x + s.w * 0.8, cy, I18n.player(4), px, "number", fg, bg, 270)
end

function T:seating_option(bb, r, kind, label_text, selected, disabled)
    local fg, bg = BLACK, WHITE
    local on = selected and not disabled
    if on then
        fill(bb, r, BLACK)
        fg, bg = WHITE, BLACK
    else
        fill(bb, r, WHITE)
        frame(bb, r, lw_of({ h = 130 }), disabled and GRAY or BLACK)
        if disabled then fg = GRAY end
    end
    local ph = math.floor(r.h * 0.62)
    local pw = math.min(math.floor(ph * 1072 / 1448), r.w - 40)
    ph = math.floor(pw * 1448 / 1072)
    local s = { x = r.x + math.floor((r.w - pw) / 2), y = r.y + math.floor(r.h * 0.06), w = pw, h = ph }
    self:preview(bb, s, kind, fg, bg)
    local px = math.floor(r.h * 0.07)
    local t = upper(label_text)
    px = fit_spaced(t, px, "number", 0.08, r.w - 30)
    spaced(bb, r.x + r.w / 2, s.y + s.h + math.floor((r.y + r.h - s.y - s.h) / 2), t, px, "number", fg, 0.08)
end

function T.theme_option(_, bb, r, name, selected)
    local fg = WHITE
    if selected then
        fill(bb, r, BLACK)
    else
        fill(bb, r, WHITE)
        frame(bb, r, lw_of(r))
        fg = BLACK
    end
    local t = upper(name)
    local pad = rnd(r.h * 0.3)
    local px = fit_spaced(t, rnd(r.h * 0.34), "geo", 0.06, r.w - 2 * pad)
    spaced(bb, r.x + pad, r.y + r.h / 2, t, px, "geo", fg, 0.06, "left")
    if selected then arrow(bb, r.x + r.w - pad - r.h * 0.17, r.y + r.h / 2, rnd(r.h * 0.34), WHITE, 1) end
end

return T
