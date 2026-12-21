-- Tema Medieval: implementa design/themes/03-medieval (mockups e NOTAS.md no checkout principal).
-- Manuscrito iluminado: moldura dupla com cantoneiras, capitulares nos botoes, brasao da SAMV na
-- faixa e um escudo heraldico por jogador (que se repete nos quadradinhos do dano de comandante).
-- Os ornamentos sao PNG prontos em assets/medieval/ (gerados dos SVG do design); na tela de jogo
-- vao com limiar (1 bit) e o texto passa por um limiar no fim (bw), sem nenhum cinza.
-- Escudos: cargas que diferem na silhueta, nao no detalhe (legiveis nos quadradinhos pequenos):
-- 1 asna, 2 cruz, 3 besante (disco), 4 partido, 5 aspa, 6 chefe.
local Base = require("ui/themes/base")
local Blitbuffer = require("ffi/blitbuffer")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Images = require("ui/images")
local Layout = require("core.layout")
local ffi = require("ffi")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local PARCHMENT = Blitbuffer.Color8(0xEE)
local GRAY = Blitbuffer.Color8(0x88)

local T = Base:extend{
    id = "medieval",
    fonts = {
        regular = "fonts/C059-Roman.otf",         -- texto dos botoes, "voce", zeros
        bold = "fonts/P052-Bold.otf",             -- nomes P1..., botoes fortes
        number = "fonts/P052-Bold.otf",           -- vida e numeros
        italic = "fonts/C059-Italic.otf",
        brand = "fonts/URWBookman-Demi.otf",      -- "SAMV" na faixa
        script = "fonts/Z003-MediumItalic.otf",   -- capitulares, titulo "Nova partida"
    },
    header_ratio = 0.40,
    menu_margin = 0.08,
    new_game_buttons = "row",
    menu_refresh = "ui",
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

-- Desenha numa copia do retangulo r de bb, passa o limiar e devolve (texto direto na tela).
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

local UP = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í",
             ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ç"] = "Ç" }
local function upper(s)
    return (s:upper():gsub("\195[\128-\191]", function(c) return UP[c] or c end))
end

-- Primeira letra (UTF-8) e o resto.
local function split_first(s)
    local first = s:match("^[%z\1-\127\194-\244][\128-\191]*") or ""
    return first, s:sub(#first + 1)
end

local function fill(bb, r, color) Draw.rect(bb, r.x, r.y, r.w, r.h, color) end
local function frame(bb, r, lw, color) bb:paintBorder(r.x, r.y, r.w, r.h, math.max(1, lw), color or BLACK) end
local function inset(r, d) return { x = r.x + d, y = r.y + d, w = r.w - 2 * d, h = r.h - 2 * d } end

-- Versaletes: as maiusculas do texto no tamanho px e as minusculas como maiusculas menores,
-- todas na mesma linha de base. Devolve a largura (draw = false so mede).
local function is_upper(ch)
    if ch:match("^%u$") then return true end
    for _, u in pairs(UP) do if u == ch then return true end end
    return false
end
local function smallcaps(bb, x, cy, text, px, role, color, align, draw)
    local small = rnd(px * 0.74)
    local cap = Draw.cap(role)
    local base = cy + cap * px / 2
    local parts = {}
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local big = is_upper(ch) or ch:match("^%d$") ~= nil
        local size = big and px or small
        local last = parts[#parts]
        if last and last[2] == size then last[1] = last[1] .. upper(ch)
        else parts[#parts + 1] = { upper(ch), size } end
    end
    local w = 0
    for _, p in ipairs(parts) do w = w + Draw.text_width(p[1], p[2], role) end
    if draw == false then return w end
    local left = align == "left" and x or align == "right" and x - w or x - w / 2
    for _, p in ipairs(parts) do
        left = left + Draw.text(bb, left, base - cap * p[2] / 2, p[1], p[2], { font = role, color = color, align = "left" })
    end
    return w
end

local function fit(text, px, role, max_w)
    while px > 8 and Draw.text_width(text, px, role) > max_w do px = math.floor(px * 0.92) end
    return px
end

-- Imagem do tema com limiar (preto/branco puros); color = WHITE pinta a versao invertida (copia
-- feita uma vez por tamanho). Centrada em (cx, cy) dentro de w x h.
local inverted = {}
local function icon(self, bb, name, cx, cy, w, h, color, raw)
    local path = self:asset(name)
    local img = Images.get(path, math.max(1, rnd(w)), math.max(1, rnd(h)), { fit = "contain", threshold = not raw and 128 or nil })
    if not img then return end
    local iw, ih = img:getWidth(), img:getHeight()
    if color == WHITE then
        local key = table.concat({ path, iw, ih }, "|")
        local inv = inverted[key]
        if not inv then
            inv = img:copy()
            for y = 0, ih - 1 do
                for x = 0, iw - 1 do
                    local c = inv:getPixel(x, y):getColor8A()
                    inv:setPixel(x, y, Blitbuffer.Color8A(255 - c.a, c.alpha))
                end
            end
            inverted[key] = inv
        end
        img = inv
    end
    local x, y = math.floor(cx - iw / 2), math.floor(cy - ih / 2)
    local t = img:getType()
    if t == Blitbuffer.TYPE_BB8A or t == Blitbuffer.TYPE_BBRGB32 then
        bb:alphablitFrom(img, x, y, 0, 0, iw, ih)
    else
        bb:blitFrom(img, x, y, 0, 0, iw, ih)
    end
    return { x = x, y = y, w = iw, h = ih }
end

local function shield(self, bb, index, cx, cy, h, color)
    return icon(self, bb, "shield_p" .. (((index - 1) % 6) + 1) .. ".png", cx, cy, h * 100 / 120, h, color)
end

-- Moldura dupla: filete grosso por fora, fino por dentro.
local function double_frame(bb, r, thick, thin, gap, color)
    frame(bb, r, thick, color)
    frame(bb, inset(r, thick + gap), thin, color)
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo

local function you_word() return I18n.t("you") end

-- Quadradinhos: escudo do oponente a esquerda e o numero a direita; o proprio jogador invertido
-- com "voce" em italico. O zero em C059 regular, o dano em P052 Bold.
local function cells(self, bb, ctx, fg, bg, k)
    local ix, iy = rnd(4 * k), rnd(2 * k)
    local lw = math.max(2, rnd(3 * k))
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + ix, y = c.y + iy, w = c.w - 2 * ix, h = c.h - 2 * iy }
        local cy = r.y + r.h / 2
        local sh = math.min(r.h * 0.66, r.w * 0.42)
        local scx = r.x + lw + rnd(6 * k) + sh * 0.42
        local tx = scx + sh * 0.42 + (r.x + r.w - scx - sh * 0.42) / 2
        local tw = r.x + r.w - (scx + sh * 0.42) - lw - 2
        if c.is_self then
            fill(bb, r, fg)
            shield(self, bb, c.index, scx, cy, sh, bg == WHITE and WHITE or BLACK)
            local px = fit(you_word(), math.min(30 * k, r.h * 0.46), "italic", tw)
            Draw.text(bb, tx, cy, you_word(), px, { font = "italic", color = bg })
        else
            fill(bb, r, bg)
            frame(bb, r, lw, fg)
            shield(self, bb, c.index, scx, cy, sh, fg == WHITE and WHITE or BLACK)
            local v = c.value
            if v > 0 then
                local s = tostring(v)
                Draw.text(bb, tx, cy, s, fit(s, math.min(46 * k, r.h * 0.62), "number", tw), { font = "number", color = fg })
            else
                Draw.text(bb, tx, cy, "0", math.min(44 * k, r.h * 0.6), { font = "regular", color = fg })
            end
        end
    end
end

-- Faixa de baixo: moldura dupla, frasco do veneno e o numero.
local function strip(self, bb, ctx, s, fg, k, horizontal)
    double_frame(bb, s, math.max(2, rnd(5 * k)), math.max(1, rnd(2 * k)), math.max(2, rnd(4 * k)), fg)
    local i = ctx.g.icon
    local v = ctx.poison
    local role = v > 0 and "number" or "regular"
    if horizontal then
        local fh = rnd(52 * k)
        icon(self, bb, "flask.png", i.cx - fh * 0.35, i.cy, fh, fh, fg)
        Draw.text(bb, i.cx + fh * 0.2, i.cy, tostring(v), rnd(i.text_size * 1.05), { font = role, color = fg, align = "left" })
    else
        local fh = rnd(56 * k)
        icon(self, bb, "flask.png", i.cx, i.cy - i.drop_dy, fh, fh, fg)
        Draw.text(bb, i.cx, i.cy + i.text_dy, tostring(v), rnd(i.text_size * 1.05), { font = role, color = fg })
    end
end

-- Escudo e "P1" (ou "P1 comeca" numa etiqueta invertida).
local function header(self, bb, ctx, x, cy, size, fg, bg, align)
    local sh = rnd(size * 1.6)
    local text = ctx.starter and I18n.t("starts_badge", { player = ctx.label }) or ctx.label
    local px = rnd(size * (ctx.starter and 1.0 or 1.2))
    local tw = Draw.text_width(text, px, "bold")
    local gap = rnd(size * 0.25)
    local pad = ctx.starter and rnd(px * 0.35) or 0
    local w = sh * 0.84 + gap + tw + 2 * pad
    local left = align == "left" and x or x - w / 2
    shield(self, bb, ctx.index, left + sh * 0.42, cy, sh, fg == WHITE and WHITE or BLACK)
    local tx = left + sh * 0.84 + gap
    if ctx.starter then
        local r = { x = math.floor(tx), y = math.floor(cy - px * 0.75), w = math.floor(tw + 2 * pad), h = math.floor(px * 1.5) }
        fill(bb, r, fg)
        frame(bb, inset(r, 3), 1, bg)
        Draw.text(bb, tx + pad, cy, text, px, { font = "bold", color = bg, align = "left" })
    else
        Draw.text(bb, tx, cy, text, px, { font = "bold", color = fg, align = "left" })
    end
end

-- Variacao recente: numero em P052 numa caixa de filete duplo.
local function delta_box(bb, x, cy, text, px, k, fg, bg, align)
    local tw = Draw.text_width(text, px, "number")
    local pad = rnd(px * 0.32)
    local w, h = tw + 2 * pad, rnd(px * 1.3)
    local left = align == "right" and x - w or align == "left" and x or x - w / 2
    local r = { x = math.floor(left), y = math.floor(cy - h / 2), w = math.floor(w), h = h }
    fill(bb, r, bg)
    double_frame(bb, r, math.max(2, rnd(3 * k)), 1, math.max(1, rnd(2 * k)), fg)
    Draw.text(bb, r.x + r.w / 2, cy, text, px, { font = "number", color = fg })
end

function T:panel(bb, ctx)
    local g, pw, ph, k = ctx.g, ctx.w, ctx.h, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)
    -- Moldura dupla e cantoneiras com quadrifolio nos quatro cantos.
    local m = math.max(2, rnd(5 * k))
    local thick = math.max(3, rnd(6 * k))
    local outer = { x = m, y = m, w = pw - 2 * m, h = ph - 2 * m }
    double_frame(bb, outer, thick, math.max(1, rnd(3 * k)), math.max(2, rnd(6 * k)), fg)
    local cs = math.max(14, rnd(36 * k))
    local cc = m + thick / 2
    for _, p in ipairs({ { cc, cc }, { pw - cc, cc }, { cc, ph - cc }, { pw - cc, ph - cc } }) do
        icon(self, bb, "corner.png", p[1], p[2], cs, cs, fg)
    end

    header(self, bb, ctx, g.label.x + rnd(6 * k), g.label.cy + rnd(8 * k), g.label.size, fg, bg, "left")
    strip(self, bb, ctx, g.strip, fg, k)
    cells(self, bb, ctx, fg, bg, k)

    local gs = rnd(g.glyph.size * 1.15)
    icon(self, bb, "minus.png", g.glyph.dx, g.gy, gs, gs, fg)
    icon(self, bb, "plus.png", pw - g.glyph.dx, g.gy, gs, gs, fg)
    if ctx.out then
        local s = math.min(g.skull * 1.05, g.life_w)
        icon(self, bb, "skull.png", pw / 2, g.gy, s, s, fg)
    else
        local txt = tostring(ctx.life)
        local px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, g.bot_y - g.top_y, "number")
        Draw.text(bb, pw / 2, g.gy, txt, px, { font = "number", color = fg })
    end
    if ctx.delta then
        delta_box(bb, pw - m - thick - rnd(18 * k), g.label.cy + rnd(8 * k), ctx.delta, rnd(g.label.size * 1.05), k, fg, bg, "right")
    end
    bw(bb)
end

function T:side_panel(bb, ctx)
    local g, uw, k = ctx.g, ctx.w, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)

    header(self, bb, ctx, uw / 2, g.label.cy, g.label.size, fg, bg)
    local s = g.strip
    fill(bb, s, bg)
    strip(self, bb, ctx, s, fg, k, true)
    cells(self, bb, ctx, fg, bg, k)

    local gs = rnd(g.glyph * 1.15)
    icon(self, bb, "minus.png", g.minus.cx, g.minus.cy, gs, gs, fg)
    icon(self, bb, "plus.png", g.plus.cx, g.plus.cy, gs, gs, fg)
    local n = g.number
    local number_px = g.skull / Draw.cap("number")
    if ctx.out then
        local sz = math.min(n.h * 1.1, n.w * 0.8)
        icon(self, bb, "skull.png", uw / 2, g.gy, sz, sz, fg)
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        Draw.text(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local px = g.delta_size
        local cap = Draw.cap("number")
        local min_cy = g.label.cy + math.floor((g.label.size * 1.6 + px * 1.3) / 2 + 4 * k)
        delta_box(bb, uw / 2, Delta.place(g.gy, number_px, px, min_cy, cap) - rnd(6 * k), ctx.delta, px, k, fg, bg)
    end
    bw(bb)
end

function T.board_background(_, bb, l)
    bb:paintRect(0, 0, l.w, l.h, WHITE)
end

-- Faixa entrelacada (band.png com limiar), caixas brancas do tempo e MENU preto com filete branco.
function T:center_bar(bb, c, ctx)
    local k = c.h / 86
    fill(bb, c, WHITE)
    self:image(bb, "band.png", c.x, c.y, c.w, c.h, { threshold = 128 })
    for _, sp in ipairs(self:clock_spots("rows", ctx.layout)) do
        local r = inset(sp, rnd(4 * k))
        fill(bb, r, WHITE)
        frame(bb, r, math.max(2, rnd(3 * k)))
    end
    local bw_ = rnd(256 * k)
    local r = { x = c.x + math.floor((c.w - bw_) / 2), y = c.y, w = bw_, h = c.h }
    fill(bb, r, WHITE)
    local b = inset(r, rnd(6 * k))
    on_copy(bb, b, 0, function(t, w, h)
        t:fill(BLACK)
        frame(t, inset({ x = 0, y = 0, w = w, h = h }, rnd(5 * k)), math.max(1, rnd(2 * k)), WHITE)
        smallcaps(t, w / 2, h / 2, I18n.t("menu_button"), rnd(40 * k), "bold", WHITE)
    end)
end

-- Faixa diagonal: filete grosso entre dois finos, com losangos.
local function diagonal_row(bb, x, y, t, thin, gap)
    Draw.rect(bb, x - t / 2, y, t, 1, BLACK)
    Draw.rect(bb, x - t / 2 - gap - thin, y, thin, 1, BLACK)
    Draw.rect(bb, x + t / 2 + gap, y, thin, 1, BLACK)
end

local function lozenge(bb, cx, cy, r, color)
    for dy = -r, r do
        local hw = r - math.abs(dy)
        Draw.rect(bb, cx - hw, cy + dy, 2 * hw + 1, 1, color)
    end
end

-- Mesa em X: diagonais em filete triplo com losangos e o MENU como selo de cera.
function T.sides_decorate(_, bb, l)
    local s = l.w / 1072
    local t, thin, gap = math.max(4, rnd(7 * s)), math.max(2, rnd(3 * s)), math.max(2, rnd(5 * s))
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        diagonal_row(bb, x, y, t, thin, gap)
        diagonal_row(bb, l.w - x, y, t, thin, gap)
    end
    local lr = rnd(16 * s)
    for _, f in ipairs({ 0.24, 0.76 }) do
        local y = rnd(f * l.h)
        local x = (y + 0.5) * l.w / l.h
        lozenge(bb, x, y, lr, BLACK)
        lozenge(bb, l.w - x, y, lr, BLACK)
    end
    local m = l.menu
    local R = rnd(m.r * 1.1)
    Draw.ellipse(bb, m.cx, m.cy, R + rnd(6 * s), R + rnd(6 * s), WHITE)
    Draw.ellipse(bb, m.cx, m.cy, R, R, BLACK)
    local ring = math.max(2, rnd(3 * s))
    local r1 = R - rnd(7 * s)
    Draw.ellipse(bb, m.cx, m.cy, r1, r1, WHITE)
    Draw.ellipse(bb, m.cx, m.cy, r1 - ring, r1 - ring, BLACK)
    -- anel tracejado
    local r2 = r1 - ring - rnd(6 * s)
    local d = math.max(2, rnd(3 * s))
    for i = 0, 35 do
        local a = i * math.pi * 2 / 36
        Draw.rect(bb, m.cx + r2 * math.cos(a) - d / 2, m.cy + r2 * math.sin(a) - d / 2, d, d, WHITE)
    end
    local box = { x = rnd(m.cx - r2 + d), y = rnd(m.cy - r2 * 0.45), w = rnd(2 * (r2 - d)), h = rnd(r2 * 0.9) }
    on_copy(bb, box, 0, function(tb, w, h)
        Draw.text(tb, w / 2, h / 2, I18n.t("menu_button"), fit(I18n.t("menu_button"), rnd(m.r * 0.4), "bold", w - 4), { font = "bold", color = WHITE })
    end)
end

-- Tempo em P052 Bold, na cor que contrasta com o que esta embaixo.
function T.clock(_, bb, sp, text)
    on_copy(bb, sp, sp.rotation, function(t, w, h)
        local under = t:getPixel(math.floor(w / 2), math.floor(h / 2)):getColor8().a
        Draw.text(t, w / 2, h / 2, text, sp.px * 1.2, { font = "bold", color = under < 128 and WHITE or BLACK })
    end)
end

function T.dice(_, bb, r, text, final)
    local k = r.w / 240
    on_copy(bb, r, 0, function(t, w, h)
        local fg, bg = BLACK, WHITE
        if final then fg, bg = WHITE, BLACK end
        t:fill(bg)
        local all = { x = 0, y = 0, w = w, h = h }
        frame(t, all, rnd(4 * k), BLACK)
        double_frame(t, inset(all, rnd(10 * k)), rnd(8 * k), rnd(3 * k), rnd(6 * k), fg)
        Draw.text(t, w / 2, h / 2, text, 96 * k, { font = "number", color = fg })
    end)
end

-- Campo unico: moldura dupla, escudos nos quadradinhos e o botao preto com filete.
function T:field(bb, ctx)
    local l, k = ctx.l, ctx.k
    bb:fill(WHITE)
    local t = l.title
    Draw.text(bb, l.w / 2, t.cy, ctx.title, t.size, { font = "bold" })
    Draw.text(bb, l.w / 2, t.sub_cy, ctx.hint, t.sub_size, { font = "italic" })
    local m = l.mini
    if ctx.poison then
        icon(self, bb, "flask.png", m.x + m.w / 2, m.y + m.h / 2, m.h * 0.9, m.h * 0.9, BLACK)
    else
        local ins = rnd(4 * k)
        for _, c in ipairs(ctx.cells) do
            local r = { x = c.x + ins, y = c.y, w = c.w - 2 * ins, h = c.h }
            local cy = r.y + r.h / 2
            local sh = r.h * 0.62
            local size = math.min(30 * k, r.h * 0.45, r.w * 0.26)
            local scx = r.x + rnd(10 * k) + sh * 0.42
            local tx = (scx + sh * 0.42 + r.x + r.w) / 2
            if c.role == "source" then
                fill(bb, r, BLACK)
                shield(self, bb, c.index, scx, cy, sh, WHITE)
                Draw.text(bb, tx, cy, I18n.player(c.index), size * 1.15, { font = "bold", color = WHITE })
            elseif c.role == "owner" then
                double_frame(bb, r, math.max(2, rnd(4 * k)), 1, 2)
                shield(self, bb, c.index, scx, cy, sh, BLACK)
                Draw.text(bb, tx, cy, you_word(), size, { font = "italic" })
            else
                frame(bb, r, math.max(1, rnd(2 * k)))
                shield(self, bb, c.index, scx, cy, sh, BLACK)
                Draw.text(bb, tx, cy, I18n.player(c.index), size, { font = "regular" })
            end
        end
    end

    local f = l.field
    double_frame(bb, f, math.max(3, rnd(7 * k)), math.max(1, rnd(3 * k)), math.max(2, rnd(6 * k)), BLACK)
    local cs = rnd(40 * k)
    local cc = rnd(3.5 * k)
    for _, p in ipairs({ { f.x + cc, f.y + cc }, { f.x + f.w - cc, f.y + cc }, { f.x + cc, f.y + f.h - cc }, { f.x + f.w - cc, f.y + f.h - cc } }) do
        icon(self, bb, "corner.png", p[1], p[2], cs, cs, BLACK)
    end
    local cy = f.y + f.h / 2 - 30 * k
    local gdx, gs = 90 * k, 80 * k
    icon(self, bb, "minus.png", f.x + gdx, cy, gs, gs, BLACK)
    icon(self, bb, "plus.png", f.x + f.w - gdx, cy, gs, gs, BLACK)
    local v = ctx.value
    local px = Draw.fit_px(#v > 1 and v or "00", f.w - 2 * (gdx + gs), f.h * 0.6, "number")
    Draw.text(bb, l.w / 2, cy, v, px, { font = "number" })
    if ctx.delta then
        local size = rnd(52 * k)
        delta_box(bb, l.w / 2, Delta.place(cy, px, size, f.y + rnd(60 * k), Draw.cap("number")), ctx.delta, size, k, BLACK, WHITE)
    end
    Draw.text(bb, l.w / 2, f.y + f.h - 80 * k, ctx.note, 42 * k, { font = ctx.note_bold and "bold" or "italic" })

    local b = l.button
    fill(bb, b, BLACK)
    frame(bb, inset(b, rnd(8 * k)), math.max(1, rnd(2 * k)), WHITE)
    local ok = I18n.t("field_ok")
    Draw.text(bb, b.x + b.w / 2, b.y + b.h / 2, ok, fit(ok, 54 * k, "bold", b.w - 60 * k), { font = "bold", color = WHITE })
    bw(bb)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido)

-- Pergaminho claro com a moldura entrelacada da pagina inteira.
function T:menu_background(bb, w, h)
    bb:paintRect(0, 0, w, h, PARCHMENT)
    self:image(bb, "frame.png", 0, 0, w, h)
end

-- Linha com losangos nas pontas.
local function diamond_rule(bb, x0, x1, cy, color)
    local t = 4
    Draw.rect(bb, x0, cy - t / 2, x1 - x0, t, color)
    lozenge(bb, x0, cy, 9, color)
    lozenge(bb, x1, cy, 9, color)
end

-- Brasao, faixa com "SAMV", "Sociedade Amigos Magic do Vale" e "MTG Life Counter" em versaletes.
function T:start_header(bb, r)
    local k = r.h / 579
    local cx = r.x + r.w / 2
    local eh = rnd(305 * k)
    self:image(bb, "emblem.png", cx - eh * 400 / 470 / 2, r.y + rnd(72 * k), nil, eh)
    local rh = rnd(100 * k)
    local rw = rnd(rh * 640 / 120)
    local ry = r.y + rnd(372 * k)
    self:image(bb, "ribbon.png", cx - rw / 2, ry, rw, rh)
    local px = rnd(62 * k)
    local word = "S A M V"
    Draw.text(bb, cx, ry + rh * 0.44, word, px, { font = "brand" })
    Draw.text(bb, cx, r.y + rnd(500 * k), "Sociedade Amigos Magic do Vale", rnd(40 * k), { font = "script" })
    local sy = r.y + rnd(548 * k)
    local w = smallcaps(bb, cx, sy, "MTG Life Counter", rnd(30 * k), "regular", BLACK)
    diamond_rule(bb, cx - w / 2 - rnd(190 * k), cx - w / 2 - rnd(20 * k), sy, BLACK)
    diamond_rule(bb, cx + w / 2 + rnd(20 * k), cx + w / 2 + rnd(190 * k), sy, BLACK)
end

-- Rodape num cartucho de pergaminho sobre a moldura de baixo.
function T.footer(_, bb, r, text)
    local px = math.floor(r.h * 0.42)
    local t = "· " .. text .. " ·"
    local w = smallcaps(bb, 0, 0, t, px, "regular", BLACK, "left", false)
    local h = rnd(px * 1.5)
    local cy = bb:getHeight() - rnd(bb:getHeight() * 0.0175)
    local box = { x = math.floor(r.x + (r.w - w) / 2 - px), y = math.floor(cy - h / 2), w = math.floor(w + 2 * px), h = h }
    fill(bb, box, PARCHMENT)
    frame(bb, box, 2)
    smallcaps(bb, r.x + r.w / 2, cy, t, px, "regular", Blitbuffer.Color8(0x33))
end

-- Titulo em letra de chancelaria (Z003) com a linha de losangos embaixo.
function T.screen_title(_, bb, r, text)
    local px = fit(text, rnd(r.h * 0.78), "script", r.w - 140)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h * 0.44, text, px, { font = "script" })
    local cy = r.y + rnd(r.h * 0.92)
    diamond_rule(bb, r.x + rnd(r.w * 0.22), r.x + r.w - rnd(r.w * 0.22), cy, BLACK)
end

-- Botao de manuscrito: borda dupla, capitular branca (Z003) num quadrado preto e o resto em C059.
local function manuscript(bb, r, text, fg, bg, badge)
    local thick = math.max(3, rnd(r.h * 0.055))
    local gap = math.max(3, rnd(r.h * 0.06))
    fill(bb, r, bg)
    double_frame(bb, r, thick, math.max(1, rnd(r.h * 0.018)), gap, fg)
    local first, rest = split_first(text)
    local sq = { x = r.x + thick + gap, y = r.y + thick + gap, w = r.h - 2 * (thick + gap), h = r.h - 2 * (thick + gap) }
    fill(bb, sq, fg)
    frame(bb, inset(sq, math.max(2, rnd(sq.h * 0.05))), math.max(1, rnd(sq.h * 0.02)), bg)
    Draw.text(bb, sq.x + sq.w / 2, sq.y + sq.h * 0.5, upper(first), rnd(sq.h * 0.92), { font = "script", color = bg })
    local x = sq.x + sq.w + rnd(r.h * 0.04)
    local px = rnd(r.h * 0.5)
    local avail = r.x + r.w - thick - gap - 12 - x
    local bpx = rnd(px * 0.62)
    local bw_ = badge and (Draw.text_width(" (" .. badge .. ")", bpx, "regular")) or 0
    px = fit(rest, px, "regular", avail - bw_)
    local cy = r.y + r.h / 2
    local w = Draw.text(bb, x, cy, rest, px, { font = "regular", color = fg, align = "left" })
    if badge then
        local cap = Draw.cap("regular")
        Draw.text(bb, x + w, cy + cap * (px - bpx) / 2, " (" .. badge .. ")", bpx, { font = "regular", color = fg, align = "left" })
    end
end

-- Botoes que encostam na moldura de baixo (Voltar/Comecar) sao pintados um pouco mais baixos
-- (o toque continua valendo no retangulo todo).
local function above_frame(bb, r)
    local limit = bb:getHeight() - rnd(bb:getHeight() * 0.05)
    if r.y + r.h <= limit then return r end
    return { x = r.x, y = r.y, w = r.w, h = math.max(math.floor(r.h * 0.7), limit - r.y) }
end

function T:menu_button(bb, r, text, state)
    state = state or {}
    local id = state.id
    r = above_frame(bb, r)
    if id == "back" then
        fill(bb, r, WHITE)
        double_frame(bb, r, math.max(3, rnd(r.h * 0.045)), math.max(1, rnd(r.h * 0.015)), math.max(3, rnd(r.h * 0.05)), BLACK)
        smallcaps(bb, r.x + r.w / 2, r.y + r.h / 2, text, fit(text, rnd(r.h * 0.42), "regular", r.w * 0.75), "regular", BLACK)
        return
    end
    if id == "start" then
        fill(bb, r, BLACK)
        frame(bb, inset(r, rnd(r.h * 0.05)), math.max(2, rnd(r.h * 0.02)), WHITE)
        local px = rnd(r.h * 0.42)
        local sw = rnd(r.h * 0.5)
        local tw = Draw.text_width(text, px, "bold")
        local x0 = r.x + (r.w - sw - rnd(px * 0.4) - tw) / 2
        icon(self, bb, "swords.png", x0 + sw / 2, r.y + r.h / 2, sw, sw, BLACK, true)
        Draw.text(bb, x0 + sw + rnd(px * 0.4), r.y + r.h / 2, text, px, { font = "bold", color = WHITE, align = "left" })
        return
    end
    local fg, bg = BLACK, WHITE
    if state.selected then fg, bg = WHITE, BLACK end
    manuscript(bb, r, text, fg, bg, state.badge)
    if state.disabled then bb:lightenRect(r.x, r.y, r.w, r.h, 0.6) end
end

-- Idiomas como estandartes: o atual com borda tripla e o nome em negrito.
function T:language(bb, r, active)
    local gap = math.floor(r.w * 0.04)
    local half = math.floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        fill(bb, box, WHITE)
        if on then
            frame(bb, box, math.max(3, rnd(r.h * 0.05)))
            frame(bb, inset(box, rnd(r.h * 0.09)), 2)
        else
            frame(bb, box, 2)
        end
        local fh = rnd(r.h * 0.8)
        local fw = rnd(fh * 120 / 150)
        local name = I18n.t("lang_" .. lang)
        local px = rnd(r.h * 0.3)
        local role = on and "bold" or "regular"
        px = fit(name, px, role, box.w - fw - 50)
        local tw = Draw.text_width(name, px, role)
        local x0 = box.x + (box.w - fw - rnd(r.h * 0.15) - tw) / 2
        self:image(bb, "flag_" .. lang .. ".png", x0, box.y + (box.h - fh) / 2, fw, fh)
        Draw.text(bb, x0 + fw + rnd(r.h * 0.15), box.y + box.h / 2, name, px,
            { font = role, color = on and BLACK or Blitbuffer.Color8(0x55), align = "left" })
    end
end

local ROMAN = { players = "I.", life = "II.", seating = "III." }

function T.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local cy = r.y + math.floor(r.h * 0.55)
    local px = math.floor(r.h * 0.7)
    local x = r.x
    local no = ROMAN[state.id]
    if no then x = x + Draw.text(bb, x, cy, no, rnd(px * 1.05), { font = "italic", color = fg, align = "left" }) + rnd(px * 0.3) end
    x = x + smallcaps(bb, x, cy, text, rnd(px * 0.82), "regular", fg, "left")
    if state.note then
        Draw.text(bb, x + rnd(px * 0.3), cy, "(" .. state.note .. ")", rnd(px * 0.6), { font = "italic", color = GRAY, align = "left" })
    end
end

function T:player_count(bb, r, n, selected)
    local h = math.min(r.h, r.w * 120 / 100)
    icon(self, bb, selected and "shield_blank_on.png" or "shield_blank.png", r.x + r.w / 2, r.y + r.h / 2, h * 100 / 120, h, BLACK, true)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h * 0.44, tostring(n), rnd(h * 0.46), { font = "number", color = selected and WHITE or BLACK })
end

function T.life_option(_, bb, r, life, label, selected)
    local fg, bg = BLACK, WHITE
    if selected then fg, bg = WHITE, BLACK end
    fill(bb, r, bg)
    frame(bb, r, math.max(3, rnd(r.h * 0.035)), BLACK)
    if selected then frame(bb, inset(r, rnd(r.h * 0.09)), 2, WHITE) end
    local npx = rnd(r.h * 0.62)
    local nw = Draw.text_width(tostring(life), npx, "number")
    local lpx = rnd(r.h * 0.2)
    local lw = smallcaps(bb, 0, 0, label, lpx, "regular", fg, "left", false)
    local gap = rnd(r.h * 0.18)
    local x0 = r.x + math.floor((r.w - nw - gap - lw) / 2)
    Draw.text(bb, x0, r.y + r.h / 2, tostring(life), npx, { font = "number", color = fg, align = "left" })
    smallcaps(bb, x0 + nw + gap, r.y + r.h / 2, label, lpx, "regular", fg, "left")
end

-- Previa da mesa de 4: escudos no lugar de cada jogador.
function T:preview(bb, s, kind, color)
    color = color or BLACK
    local lw = math.max(3, rnd(s.w * 0.025))
    fill(bb, s, WHITE)
    frame(bb, s, lw, color)
    if kind == "rows" then
        local band = rnd(s.h * 0.1)
        local seats = Layout.seats(4, s.w - 2 * lw, s.h - 2 * lw, band)
        Draw.rect(bb, s.x, s.y + lw + seats[1].y - band, s.w, band, color)
        Draw.rect(bb, s.x + s.w / 2 - lw / 2, s.y, lw, s.h, color)
        for _, c in ipairs(seats) do
            shield(self, bb, c.index, s.x + lw + c.x + c.w / 2, s.y + lw + c.y + c.h / 2, c.h * 0.46, BLACK)
        end
        return
    end
    for y = 0, s.h - 1 do
        local x = (y + 0.5) * s.w / s.h
        Draw.rect(bb, s.x + x - 1, s.y + y, 3, 1, color)
        Draw.rect(bb, s.x + s.w - x - 2, s.y + y, 3, 1, color)
    end
    local cx, cy = s.x + s.w / 2, s.y + s.h / 2
    Draw.ellipse(bb, cx, cy, s.w * 0.08, s.w * 0.08, color)
    local h = s.w * 0.2
    shield(self, bb, 1, cx, s.y + s.h * 0.82, h, BLACK)
    shield(self, bb, 2, s.x + s.w * 0.18, cy, h, BLACK)
    shield(self, bb, 3, cx, s.y + s.h * 0.18, h, BLACK)
    shield(self, bb, 4, s.x + s.w * 0.82, cy, h, BLACK)
end

-- Previa em cima e a legenda numa faixa embaixo; a marcada com borda grossa e faixa preta;
-- desativada clareada (cinza).
function T:seating_option(bb, r, kind, label, selected, disabled)
    local on = selected and not disabled
    fill(bb, r, WHITE)
    frame(bb, r, on and math.max(5, rnd(r.w * 0.018)) or 3)
    local cap_h = rnd(r.h * 0.2)
    local band = { x = r.x, y = r.y + r.h - cap_h, w = r.w, h = cap_h }
    if on then fill(bb, band, BLACK) else Draw.rect(bb, r.x, band.y, r.w, 3, BLACK) end
    local avail_h = r.h - cap_h - rnd(r.h * 0.1)
    local pw = math.min(rnd(avail_h * 0.8), r.w - 60)
    local ph = kind == "rows" and rnd(pw * 1.05) or pw
    ph = math.min(ph, avail_h)
    local s = { x = r.x + math.floor((r.w - pw) / 2), y = r.y + math.floor((r.h - cap_h - ph) / 2), w = pw, h = ph }
    self:preview(bb, s, kind)
    local px = fit(label, rnd(cap_h * 0.4), "regular", r.w - 40)
    smallcaps(bb, r.x + r.w / 2, band.y + band.h / 2, label, px, "regular", on and WHITE or BLACK)
    if disabled then bb:lightenRect(r.x, r.y, r.w, r.h, 0.6) end
end

function T.theme_option(_, bb, r, name, selected)
    manuscript(bb, r, name, selected and WHITE or BLACK, selected and BLACK or WHITE)
end

return T
