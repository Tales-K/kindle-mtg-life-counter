-- Tema Fantastico ("Tomo Lendario"): implementa design/themes/01-fantastico (mockups e NOTAS.md no
-- checkout principal). Placas de cantos chanfrados, gemas, escudos, arco negro com o brasao.
-- Imagens em assets/fantastico/ (geradas dos SVG do design): header.png (arco + brasao, cinza, so na
-- tela inicial), shield(_sel).png (Nova partida), skull.png, drop(_white).png e hourglass.png
-- (tabuleiro, sempre limiarizadas). O resto e geometria desenhada aqui.
-- Tela de jogo: so preto e branco puros. O texto do KOReader sai com antisserrilhado (cinza), entao
-- cada gancho do tabuleiro termina limiarizando o que pintou (pure).
local Blitbuffer = require("ffi/blitbuffer")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Layout = require("core.layout")
local ffi = require("ffi")
local Base = require("ui/themes/base")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local GRAY = Blitbuffer.Color8(0x88)
local LIGHT = Blitbuffer.Color8(0xBB)
local floor, max, min = math.floor, math.max, math.min
local bit = require("bit")
local bit_and, bor, arshift = bit.band, bit.bor, bit.arshift
local OPAQUE_BLACK = bit.tobit(0xFF000000)

local function rnd(v) return floor(v + 0.5) end

local T = Base:extend{
    id = "fantastico",
    fonts = {
        regular = "fonts/P052-Roman.otf",
        bold = "fonts/P052-Bold.otf",     -- titulos, botoes, nomes
        number = "fonts/C059-Bold.otf",   -- vida, dano, veneno, 2..6, 20/40
        italic = "fonts/P052-Italic.otf",
    },
    header_ratio = 0.42,
    menu_margin = 0.10,
    new_game_buttons = "row",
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
                p[i] = bit_and(arshift(127 - p[i], 31), 255) -- sem desvio: < 128 -> 0, senao 255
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

-- Texto espacado (CAIXA ALTA espacada do tema): largura e desenho letra a letra.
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

-- Maior tamanho (ate px) em que o texto espacado cabe em max_w.
local function fit_spaced(text, px, role, track_ratio, max_w)
    while px > 10 and spaced_width(text, px, role, floor(px * track_ratio)) > max_w do
        px = floor(px * 0.92)
    end
    return px
end

-- Retangulo de cantos cortados (chanfro c): cheio (t nil) ou so a borda de espessura t.
local function chamfer(bb, x, y, w, h, c, t, color)
    x, y, w, h = floor(x + 0.5), floor(y + 0.5), floor(w + 0.5), floor(h + 0.5)
    if w <= 0 or h <= 0 then return end
    c = max(0, min(floor(c + 0.5), floor(h / 2), floor(w / 2)))
    if not t or 2 * t >= min(w, h) then
        for i = 0, c - 1 do
            local o = c - i
            bb:paintRect(x + o, y + i, w - 2 * o, 1, color)
            bb:paintRect(x + o, y + h - 1 - i, w - 2 * o, 1, color)
        end
        bb:paintRect(x, y + c, w, h - 2 * c, color)
        return
    end
    t = floor(t + 0.5)
    local ci = max(0, floor(c - t * 0.586 + 0.5)) -- chanfro de dentro: diagonal com a mesma espessura
    local rows = max(c, t + ci)
    for i = 0, rows - 1 do
        local o = max(0, c - i)
        local j = i - t
        local ii -- nil: linha inteira (acima do miolo)
        if j >= 0 then ii = t + max(0, ci - j) end
        for _, yy in ipairs({ y + i, y + h - 1 - i }) do
            if not ii then
                bb:paintRect(x + o, yy, w - 2 * o, 1, color)
            elseif ii > o then
                bb:paintRect(x + o, yy, ii - o, 1, color)
                bb:paintRect(x + w - ii, yy, ii - o, 1, color)
            end
        end
    end
    if h - 2 * rows > 0 then
        bb:paintRect(x, y + rows, t, h - 2 * rows, color)
        bb:paintRect(x + w - t, y + rows, t, h - 2 * rows, color)
    end
end

-- Losango (gema) de meias medidas rx, ry centrado em (cx, cy).
local function diamond(bb, cx, cy, rx, ry, color)
    for dy = -ry, ry do
        local hw = rx * (1 - math.abs(dy) / (ry + 0.5))
        if hw >= 0.5 then Draw.rect(bb, cx - hw, cy + dy, 2 * hw, 1, color) end
    end
end

-- Gema das placas dos menus: contorno preto, faceta clara a esquerda e escura a direita.
local function gem(bb, cx, cy, rx, ry, light, dark)
    diamond(bb, cx, cy, rx, ry, BLACK)
    local ix, iy = rx - 4, ry - 6
    for dy = -iy, iy do
        local hw = ix * (1 - math.abs(dy) / (iy + 0.5))
        if hw >= 1 then
            Draw.rect(bb, cx - hw, cy + dy, hw, 1, light or LIGHT)
            Draw.rect(bb, cx, cy + dy, hw, 1, dark or GRAY)
        end
    end
end

-- Placa pontuda (etiqueta "v28 disponivel", idioma ativo): hexagono deitado.
local function tag(bb, x, cy, w, h, color)
    local half = h / 2
    for dy = -floor(half), floor(half) do
        local o = math.abs(dy) * 0.45
        Draw.rect(bb, x + o, cy + dy, w - 2 * o, 1, color)
    end
end

-- Barra do - e do +, grossas como no mockup.
local function bar_minus(bb, cx, cy, s, color)
    local t = max(8, floor(s * 0.22))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color)
end
local function bar_plus(bb, cx, cy, s, color)
    local t = max(8, floor(s * 0.22))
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

-- Texto do tabuleiro ja em preto e branco puros: desenha e limiariza so a caixa dele. Nos paineis
-- o resto (retangulos, losangos, imagens limiarizadas) ja sai puro.
local function ptext(bb, x, cy, s, px, opts)
    opts = opts or {}
    local w = Draw.text(bb, x, cy, s, px, opts)
    local left = opts.align == "left" and x or opts.align == "right" and x - w or x - floor(w / 2)
    pure(bb, left - 2, cy - px * 0.95, w + 4, px * 1.65)
    return w
end

-- Placa do nome (preta com cantos cortados) centrada em (cx, cy); devolve a largura.
local function name_plate(bb, cx, cy, text, px, fg, bg)
    local tw = Draw.text_width(text, px, "bold")
    local h = floor(px * 1.45)
    local w = tw + floor(px * 1.3)
    chamfer(bb, cx - w / 2, cy - h / 2, w, h, floor(h * 0.3), nil, fg)
    ptext(bb, cx, cy, text, px, { bold = true, color = bg })
    return w, h
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo

-- Celulas do dano de comandante: caixinhas chanfradas; "voce" cheia.
local function cells(bb, list, k, fg, bg, you_scale)
    local inset = rnd(3 * k)
    local t = max(4, rnd(4 * k))
    for _, c in ipairs(list) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        local ch = min(rnd(12 * k), floor(r.h * 0.25))
        if c.is_self then
            chamfer(bb, r.x, r.y, r.w, r.h, ch, nil, fg)
            ptext(bb, cx, cy, I18n.t("you"), min(26 * k * (you_scale or 1), r.h * 0.42, r.w * 0.22), { bold = true, color = bg })
        else
            chamfer(bb, r.x, r.y, r.w, r.h, ch, t, fg)
            local v = c.value
            if v > 0 then
                local digits = #tostring(v)
                ptext(bb, cx, cy, tostring(v), min(50 * k, r.h * 0.66, digits > 1 and r.w * 0.5 / (digits - 1) or r.w * 0.6),
                    { font = "number", color = fg })
            else
                ptext(bb, cx, cy, "0", min(30 * k, r.h * 0.45), { color = fg })
            end
        end
    end
end

-- Caixa do veneno (o "P/T" da carta): moldura chanfrada, gota e numero.
local function poison_box(self, bb, i, box, k, poison, fg, out)
    chamfer(bb, box.x, box.y, box.w, box.h, min(rnd(14 * k), floor(box.w * 0.2)), max(4, rnd(5 * k)), fg)
    local dh = i.drop
    local dw = floor(dh * 40 / 56 + 0.5)
    self:image(bb, out and "drop_white.png" or "drop.png", floor(i.cx - dw / 2), floor(i.cy - i.drop_dy - dh / 2), dw, dh,
        { threshold = 128 })
    ptext(bb, i.cx, i.cy + i.text_dy, tostring(poison), i.text_size, { font = "number", color = fg })
end

-- Delta ("-6") acima do numero; se nao couber abaixo da placa do nome, vai ao lado dela.
local function delta(bb, ctx, cx, gy, number_px, size, label_cy, plate_w, plate_h, fg, bg)
    local cap = Draw.cap("number")
    local cy = Delta.place(gy, number_px, size, label_cy, cap)
    local min_cy = label_cy + floor(plate_h / 2 + size * cap / 2 + 4)
    if cy >= min_cy then
        ptext(bb, cx, cy, ctx.delta, size, { font = "number", color = fg })
        return
    end
    local w = Draw.text_width(ctx.delta, size, "number")
    local x = cx + floor(plate_w / 2) + floor(size * 0.4)
    Draw.rect(bb, x - 6, label_cy - size * cap / 2 - 6, w + 12, size * cap + 12, bg)
    ptext(bb, x, label_cy, ctx.delta, size, { font = "number", color = fg, align = "left" })
end

function T:panel(bb, ctx)
    local g, pw, ph, k = ctx.g, ctx.w, ctx.h, ctx.g.k
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)

    -- Moldura de carta: borda chanfrada grossa e fio interno (>= 4 px, nada de 3 px no A2).
    local ins, t = max(2, rnd(3 * k)), max(5, rnd(8 * k))
    local c = rnd(30 * k)
    chamfer(bb, ins, ins, pw - 2 * ins, ph - 2 * ins, c, t, fg)
    local i2 = ins + t + max(3, rnd(5 * k))
    chamfer(bb, i2, i2, pw - 2 * i2, ph - 2 * i2, c - (i2 - ins) * 0.41, 4, fg)

    -- Faixa do titulo: fio com gemas nas pontas e a placa do nome no meio.
    local lab = g.label
    local x0, x1 = i2 + rnd(14 * k), pw - i2 - rnd(14 * k)
    local lt = 4
    Draw.rect(bb, x0, lab.cy - lt / 2, x1 - x0, lt, fg)
    local gr = rnd(9 * k)
    diamond(bb, x0, lab.cy, gr, rnd(13 * k), fg)
    diamond(bb, x1, lab.cy, gr, rnd(13 * k), fg)
    local text = ctx.starter and I18n.t("starts_badge", { player = ctx.label }) or ctx.label
    local px = lab.size
    if ctx.starter then
        px = min(floor(px * 1.05), fit_spaced(text, px, "bold", 0, x1 - x0 - 2 * gr - 40 * k - px))
    end
    local plate_w, plate_h = name_plate(bb, pw / 2, lab.cy, text, px, fg, bg)

    -- Faixa de baixo: fio divisor, caixa do veneno e as caixinhas do comandante.
    local s = g.strip
    Draw.rect(bb, x0, s.y - lt, x1 - x0, lt, fg)
    diamond(bb, x0, s.y - lt / 2, gr, rnd(13 * k), fg)
    diamond(bb, x1, s.y - lt / 2, gr, rnd(13 * k), fg)
    local i = g.icon
    local m = g.minimap
    local bw = min(m.x - i2 - rnd(10 * k), rnd((g.tiny and 74 or 96) * k))
    local box = { x = floor(i.cx - bw / 2), y = m.y, w = bw, h = m.h }
    poison_box(self, bb, i, box, k, ctx.poison, fg, ctx.out)
    cells(bb, ctx.cells, k, fg, bg)

    local gdx = g.glyph.dx + rnd(8 * k) -- um pouco para dentro: longe do fio da moldura
    bar_minus(bb, gdx, g.gy, g.glyph.size, fg)
    bar_plus(bb, pw - gdx, g.gy, g.glyph.size, fg)
    local number_px = g.skull / Draw.CAP
    if ctx.out then
        local sk = g.skull
        self:image(bb, "skull.png", floor(pw / 2 - sk / 2), floor(g.gy - sk / 2), sk, sk, { threshold = 128 })
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, g.bot_y - g.top_y, "number")
        ptext(bb, pw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        delta(bb, ctx, pw / 2, g.gy, number_px, floor(lab.size * 1.1 + 0.5), lab.cy, plate_w, plate_h, fg, bg)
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
    local lab = g.label
    local text = ctx.starter and I18n.t("starts_badge", { player = ctx.label }) or ctx.label
    local plate_w, plate_h = name_plate(bb, uw / 2, lab.cy, text, lab.size, fg, bg)

    -- Caixa de texto da carta: a faixa toda chanfrada, a caixa do veneno e as caixinhas.
    local s = g.strip
    chamfer(bb, s.x, s.y, s.w, s.h, rnd(26 * k), max(4, rnd(6 * k)), fg)
    local i, m = g.icon, g.minimap
    local bw = min(rnd(96 * k), m.x - s.x - rnd(24 * k))
    poison_box(self, bb, i, { x = floor(i.cx - bw / 2), y = m.y, w = bw, h = m.h }, k, ctx.poison, fg, ctx.out)
    cells(bb, ctx.cells, k, fg, bg, 1.1)

    bar_minus(bb, g.minus.cx, g.minus.cy, g.glyph, fg)
    bar_plus(bb, g.plus.cx, g.plus.cy, g.glyph, fg)
    local n = g.number
    local number_px = g.skull / Draw.CAP
    if ctx.out then
        local sk = g.skull
        self:image(bb, "skull.png", floor(uw / 2 - sk / 2), floor(g.gy - sk / 2), sk, sk, { threshold = 128 })
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        ptext(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        delta(bb, ctx, uw / 2, g.gy, number_px, g.delta_size, lab.cy, plate_w, plate_h, fg, bg)
    end
end

function T.board_background(_, bb, l)
    bb:paintRect(0, 0, l.w, l.h, WHITE)
end

-- Barra central: fios duplos de ponta a ponta, placa preta MENU com fio branco e gemas dos lados.
function T.center_bar(_, bb, c)
    local k = c.h / 86
    bb:paintRect(c.x, c.y, c.w, c.h, WHITE)
    local cy = c.y + floor(c.h / 2)
    local lt, gap = 4, rnd(6 * k)
    Draw.rect(bb, c.x, cy - gap / 2 - lt, c.w, lt, BLACK)
    Draw.rect(bb, c.x, cy + gap / 2, c.w, lt, BLACK)
    local bw, bh = rnd(270 * k), c.h - rnd(14 * k)
    local bx, by = c.x + floor((c.w - bw) / 2), c.y + floor((c.h - bh) / 2)
    diamond(bb, bx - rnd(4 * k), cy, rnd(22 * k), rnd(14 * k), BLACK)
    diamond(bb, bx + bw + rnd(4 * k), cy, rnd(22 * k), rnd(14 * k), BLACK)
    local ch = rnd(22 * k)
    chamfer(bb, bx, by, bw, bh, ch, nil, BLACK)
    chamfer(bb, bx + rnd(8 * k), by + rnd(8 * k), bw - 2 * rnd(8 * k), bh - 2 * rnd(8 * k), ch - rnd(5 * k), 4, WHITE)
    local px = rnd(36 * k)
    spaced(bb, c.x + c.w / 2, cy, I18n.t("menu_button"), px, "bold", WHITE, floor(px * 0.18))
    pure(bb, c.x, c.y, c.w, c.h)
end

-- Diagonais com fio duplo (faixa preta com miolo branco) e o medalhao redondo do menu.
function T.sides_decorate(_, bb, l)
    local s = l.w / 1072
    local band, core = max(10, rnd(15 * s)), max(4, rnd(5 * s))
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        Draw.rect(bb, x - band / 2, y, band, 1, BLACK)
        Draw.rect(bb, l.w - x - band / 2, y, band, 1, BLACK)
        Draw.rect(bb, x - core / 2, y, core, 1, WHITE)
        Draw.rect(bb, l.w - x - core / 2, y, core, 1, WHITE)
    end
    local m = l.menu
    local r = m.r
    Draw.ellipse(bb, m.cx, m.cy, r + 6, r + 6, WHITE)
    Draw.ellipse(bb, m.cx, m.cy, r, r, BLACK)
    Draw.ellipse(bb, m.cx, m.cy, r - max(6, rnd(r * 0.12)), r - max(6, rnd(r * 0.12)), WHITE)
    local ri = r - max(11, rnd(r * 0.2))
    Draw.ellipse(bb, m.cx, m.cy, ri, ri, BLACK)
    local bw, bh = floor(ri * 1.05), max(6, floor(ri * 0.2))
    for j = -1, 1 do
        Draw.rect(bb, m.cx - bw / 2, m.cy + j * ri * 0.4 - bh / 2, bw, bh, WHITE)
    end
    pure(bb, m.cx - r - 8, m.cy - r - 8, 2 * r + 16, 2 * r + 16)
end

-- Tempo de partida: ampulheta + "1h05", na barra central (dos dois lados) ou perto do medalhao.
function T.clock_spots(_, kind, l)
    if kind == "sides" then
        local m = l.menu
        local k = m.r / 64
        local w, h, gap = rnd(150 * k), rnd(44 * k), rnd(34 * k)
        local x = floor(m.cx - w / 2)
        return {
            { x = x, y = floor(m.cy + m.r + gap - h / 2), w = w, h = h, rotation = 0, px = 28 * k },
            { x = x, y = floor(m.cy - m.r - gap - h / 2), w = w, h = h, rotation = 180, px = 28 * k },
        }
    end
    local c = l.center
    local k = c.h / 86
    local side = (c.w - rnd(270 * k)) / 2
    local w, h = rnd(190 * k), c.h - 4
    local y = c.y + 2
    return {
        { x = floor(c.x + side / 2 - w / 2), y = y, w = w, h = h, rotation = 0, px = 30 * k },
        { x = floor(c.x + c.w - side / 2 - w / 2), y = y, w = w, h = h, rotation = 180, px = 30 * k },
    }
end

function T:clock(bb, sp, text)
    local t = Blitbuffer.new(sp.w, sp.h, bb:getType())
    t:blitFrom(bb, 0, 0, sp.x, sp.y, sp.w, sp.h)
    t = Draw.orient(t, (360 - sp.rotation) % 360)
    local tw, th = t:getWidth(), t:getHeight()
    local px = sp.px
    local ih = floor(px * 1.1)
    local iw = floor(ih * 28 / 40 + 0.5)
    local gap = floor(px * 0.3)
    local txt_w = Draw.text_width(text, px, "bold")
    local total = iw + gap + txt_w
    local x0 = floor((tw - total) / 2)
    local pad = floor(px * 0.4)
    t:paintRect(max(0, x0 - pad), floor(th / 2 - ih / 2 - 4), min(tw, total + 2 * pad), ih + 8, WHITE)
    self:image(t, "hourglass.png", x0, floor(th / 2 - ih / 2), iw, ih, { threshold = 128 })
    Draw.text(t, x0 + iw + gap, th / 2, text, px, { bold = true, align = "left" })
    t = Draw.orient(t, sp.rotation)
    bb:blitFrom(t, sp.x, sp.y, 0, 0, sp.w, sp.h)
    t:free()
    pure(bb, sp.x, sp.y, sp.w, sp.h)
end

-- Sorteio: placa chanfrada com fio duplo; o resultado final fica em negativo.
function T.dice(_, bb, r, text, final)
    local k = r.w / 240
    local fg, bg = BLACK, WHITE
    if final then fg, bg = WHITE, BLACK end
    local c = rnd(40 * k)
    chamfer(bb, r.x, r.y, r.w, r.h, c, nil, BLACK)
    local i1 = rnd(10 * k)
    chamfer(bb, r.x + i1, r.y + i1, r.w - 2 * i1, r.h - 2 * i1, c - i1 * 0.41, nil, bg)
    local i2 = rnd(20 * k)
    chamfer(bb, r.x + i2, r.y + i2, r.w - 2 * i2, r.h - 2 * i2, c - i2 * 0.41, 4, fg)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, 100 * k, { bold = true, color = fg })
    pure(bb, r.x, r.y, r.w, r.h)
end

-- Campo unico: titulo em caixa alta espacada, placa chanfrada do numero, botao OK preto.
function T.field(_, bb, ctx)
    local l, k = ctx.l, ctx.k
    bb:fill(WHITE)
    local t = l.title
    local tpx = fit_spaced(upper(ctx.title), t.size, "bold", 0.1, l.w - 40 * k)
    spaced(bb, l.w / 2, t.cy, upper(ctx.title), tpx, "bold", BLACK, floor(tpx * 0.1))
    Draw.text(bb, l.w / 2, t.sub_cy, ctx.hint, t.sub_size, { font = "italic" })
    local m = l.mini
    if ctx.poison then
        local dh = floor(m.h * 0.8)
        local dw = floor(dh * 40 / 56 + 0.5)
        T:image(bb, "drop.png", floor(m.x + m.w / 2 - dw / 2), floor(m.y + m.h / 2 - dh / 2), dw, dh, { threshold = 128 })
    else
        local inset = rnd(4 * k)
        for _, c in ipairs(ctx.cells) do
            local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
            local cx, cy = r.x + r.w / 2, r.y + r.h / 2
            local size = min(30 * k, r.h * 0.45, r.w * 0.28)
            local ch = min(rnd(12 * k), floor(r.h * 0.25))
            if c.role == "source" then
                chamfer(bb, r.x, r.y, r.w, r.h, ch, nil, BLACK)
                Draw.text(bb, cx, cy, I18n.player(c.index), size * 1.2, { bold = true, color = WHITE })
            elseif c.role == "owner" then
                chamfer(bb, r.x, r.y, r.w, r.h, ch, max(4, rnd(7 * k)), BLACK)
                Draw.text(bb, cx, cy, I18n.t("you"), size, { bold = true })
            else
                chamfer(bb, r.x, r.y, r.w, r.h, ch, 4, BLACK)
                Draw.text(bb, cx, cy, I18n.player(c.index), size)
            end
        end
    end

    local f = l.field
    local c = rnd(40 * k)
    chamfer(bb, f.x, f.y, f.w, f.h, c, max(5, rnd(9 * k)), BLACK)
    local i2 = max(5, rnd(9 * k)) + max(4, rnd(7 * k))
    chamfer(bb, f.x + i2, f.y + i2, f.w - 2 * i2, f.h - 2 * i2, c - i2 * 0.41, 4, BLACK)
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
    chamfer(bb, b.x, b.y, b.w, b.h, rnd(30 * k), nil, BLACK)
    local bi = rnd(10 * k)
    chamfer(bb, b.x + bi, b.y + bi, b.w - 2 * bi, b.h - 2 * bi, rnd(30 * k) - bi * 0.41, 4, WHITE)
    local label = upper(I18n.t("field_ok"))
    local bpx = fit_spaced(label, rnd(48 * k), "bold", 0.08, b.w - 2 * bi - 60 * k)
    spaced(bb, b.x + b.w / 2, b.y + b.h / 2, label, bpx, "bold", WHITE, floor(bpx * 0.08))
    pure(bb, 0, 0, l.w, l.h)
end

---------------------------------------------------------------------------------------------------
-- Telas de menu (cinza permitido)

-- Moldura da pagina: borda chanfrada grossa e fio fino por dentro.
function T.menu_background(_, bb, w, h)
    bb:paintRect(0, 0, w, h, WHITE)
    local s = w / 1072
    chamfer(bb, rnd(12 * s), rnd(12 * s), w - 2 * rnd(12 * s), h - 2 * rnd(12 * s), rnd(44 * s), rnd(10 * s), BLACK)
    chamfer(bb, rnd(30 * s), rnd(30 * s), w - 2 * rnd(30 * s), h - 2 * rnd(30 * s), rnd(36 * s), 3, BLACK)
end

-- Arco negro com o brasao, "SAMV" e "MTG LIFE COUNTER" (imagem pronta do mockup).
function T:start_header(bb, r)
    local iw, ih = 944, 578
    local s = r.w / 1072
    local top = r.y + rnd(36 * s)
    local aw, ah = r.w - 2 * rnd(64 * s), r.h - rnd(36 * s) + rnd(8 * s)
    if aw >= iw and ah >= ih then
        self:image(bb, "header.png", r.x + floor((r.w - iw) / 2), top, iw, ih)
    else
        self:image(bb, "header.png", r.x + rnd(64 * s), top, aw, ah, { fit = "contain" })
    end
end

function T.footer(_, bb, r, text)
    local px = floor(r.h * 0.46)
    spaced(bb, r.x + r.w / 2, r.y + floor(r.h * 0.3), text, px, "regular", BLACK, floor(px * 0.12))
end

-- Faixa negra do titulo (arco baixo com fio cinza e gema embaixo), desenhada uma vez por tamanho.
local band_cache = {}
local function band(w, h)
    local key = w .. "x" .. h
    if band_cache[key] then return band_cache[key] end
    local bb = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
    bb:fill(WHITE)
    local body = h - floor(h * 0.12)          -- base da faixa (a gema passa por baixo)
    local apex, shoulder = 0, floor(body * 0.5)
    local R = floor(body * 0.28)
    local half = w / 2
    local function top(x, inset)
        local hw = half - inset
        local u = math.abs(x - half) / hw
        if u > 1 then return nil end
        local y = apex + inset + (shoulder - apex) * u ^ 1.15
        local dx = math.abs(x - half) - (hw - R)
        if dx > 0 then y = y + R - math.sqrt(math.max(0, R * R - dx * dx)) end
        return y
    end
    local rule_in, rule_t = floor(h * 0.08), 3
    Draw.raster(bb, 0, 0, w, h, function(u, v)
        local x, y = u * w, v * h
        local t0 = top(x, 0)
        if not t0 or y < t0 or y > body then return nil end
        local t1 = top(x, rule_in)
        local t2 = top(x, rule_in + rule_t)
        local in1 = t1 and y >= t1 and y <= body - rule_in
        local in2 = t2 and y >= t2 and y <= body - rule_in - rule_t
        if in1 and not in2 then return 0x88 end
        return 0
    end)
    local gr = floor(h * 0.12)
    gem(bb, floor(half), body, floor(gr * 0.85), gr + 2, LIGHT, GRAY)
    band_cache[key] = bb
    return bb
end

function T.screen_title(_, bb, r, text)
    local s = r.w / 1072
    local w = r.w - 2 * rnd(64 * s)
    local h = r.h + rnd(14 * s)
    local y = r.y - rnd(2 * s)
    local b = band(w, h)
    bb:blitFrom(b, r.x + floor((r.w - w) / 2), y, 0, 0, w, h)
    local label = upper(text)
    local body = h - floor(h * 0.12)
    local px = fit_spaced(label, floor(body * 0.4), "bold", 0.16, w * 0.7)
    spaced(bb, r.x + r.w / 2, y + floor(body * 0.62), label, px, "bold", WHITE, floor(px * 0.16))
end

-- Placa: borda chanfrada grossa, fio cinza por dentro e gemas nas laterais; principal/selecionada
-- em preto; desativada em cinza.
local function plate(bb, r, state)
    state = state or {}
    local c = floor(r.h * 0.17)
    local dark = state.primary or state.selected
    local edge = state.disabled and GRAY or BLACK
    local t = state.thick or 8
    if dark then
        chamfer(bb, r.x, r.y, r.w, r.h, c, nil, BLACK)
    else
        chamfer(bb, r.x, r.y, r.w, r.h, c, t, edge)
    end
    local i = t + 5
    chamfer(bb, r.x + i, r.y + i, r.w - 2 * i, r.h - 2 * i, c - i * 0.41, 3, dark and GRAY or (state.disabled and LIGHT or GRAY))
    if state.gems ~= false then
        local gy = r.y + floor(r.h / 2)
        gem(bb, r.x, gy, 12, 20)
        gem(bb, r.x + r.w, gy, 12, 20)
    end
    return dark and WHITE or edge
end

function T.menu_button(_, bb, r, text, state)
    state = state or {}
    local fg = plate(bb, r, state)
    local label = upper(text)
    local px = fit_spaced(label, floor(r.h * 0.36), "bold", 0.12, r.w - 80)
    local track = floor(px * 0.12)
    local cy = r.y + floor(r.h / 2)
    if not state.badge then
        spaced(bb, r.x + r.w / 2, cy, label, px, "bold", fg, track)
        return
    end
    local bpx = floor(px * 0.66)
    local bw = Draw.text_width(state.badge, bpx, "bold") + floor(bpx * 1.6)
    local gap = floor(px * 0.6)
    local tw = spaced_width(label, px, "bold", track)
    if tw + gap + bw > r.w - 80 then
        px = floor(px * 0.85); track = floor(px * 0.12); tw = spaced_width(label, px, "bold", track)
    end
    local x0 = r.x + floor((r.w - tw - gap - bw) / 2)
    spaced(bb, x0, cy, label, px, "bold", fg, track, "left")
    local bh = floor(bpx * 1.9)
    local inv = state.primary or state.selected
    tag(bb, x0 + tw + gap, cy, bw, bh, inv and WHITE or BLACK)
    Draw.text(bb, x0 + tw + gap + bw / 2, cy, state.badge, bpx, { bold = true, color = inv and BLACK or WHITE })
end

-- Idioma: duas placas com a bandeira; a ativa com borda mais grossa e o nome numa etiqueta preta.
function T.language(_, bb, r, active)
    local gap = floor(r.w * 0.04)
    local half = floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        plate(bb, box, { thick = on and 12 or 7, gems = false })
        local fh = floor(r.h * 0.42)
        local fw = floor(fh * Draw.flag_ratio(lang) + 0.5)
        local name = I18n.t("lang_" .. lang)
        local px = floor(r.h * 0.27)
        local nw = Draw.text_width(name, px, "bold")
        local pad = floor(px * 0.7)
        local group = fw + floor(px * 0.8) + nw + (on and 2 * pad or 0)
        local x = box.x + floor((box.w - group) / 2)
        local cy = box.y + floor(r.h / 2)
        Draw.flag(bb, lang, x + fw / 2, cy, fh)
        local tx = x + fw + floor(px * 0.8)
        if on then
            tag(bb, tx, cy, nw + 2 * pad, floor(px * 1.7), BLACK)
            Draw.text(bb, tx + pad, cy, name, px, { bold = true, color = WHITE, align = "left" })
        else
            Draw.text(bb, tx, cy, name, px, { bold = true, align = "left" })
        end
    end
end

-- Rubrica: fio - gema - TITULO - gema - fio; desativada em cinza com a nota em italico.
function T.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local px = floor(r.h * 0.5)
    local track = floor(px * 0.22)
    local label = upper(text)
    local cy = r.y + floor(r.h * 0.45)
    local tw = spaced_width(label, px, "bold", track)
    local note_w, npx = 0, floor(px * 0.85)
    if state.note then note_w = Draw.text_width(state.note, npx, "italic") + floor(px * 0.8) end
    local gr = floor(px * 0.3)
    local gpad = floor(px * 0.55)
    local group = tw + 2 * (gpad + gr) + note_w
    local x0 = r.x + floor((r.w - group) / 2)
    diamond(bb, x0 + gr, cy, gr, gr + 2, fg)
    spaced(bb, x0 + 2 * gr + gpad, cy, label, px, "bold", fg, track, "left")
    local xe = x0 + 2 * gr + gpad + tw + gpad
    diamond(bb, xe + gr, cy, gr, gr + 2, fg)
    if state.note then
        Draw.text(bb, xe + 2 * gr + floor(px * 0.8), cy, state.note, npx, { font = "italic", color = fg, align = "left" })
    end
    local lg = floor(px * 0.4)
    Draw.rect(bb, r.x, cy - 1, x0 - lg - r.x, 3, fg)
    Draw.rect(bb, x0 + group + lg, cy - 1, r.x + r.w - x0 - group - lg, 3, fg)
end

-- Escudos 2..6 (o marcado em negro).
function T:player_count(bb, r, n, selected)
    local h = r.h
    local w = floor(h * 150 / 170 + 0.5)
    local x = r.x + floor((r.w - w) / 2)
    self:image(bb, selected and "shield_sel.png" or "shield.png", x, r.y, w, h)
    Draw.text(bb, r.x + r.w / 2, r.y + floor(h * 0.42), tostring(n), floor(h * 0.48),
        { font = "number", color = selected and WHITE or BLACK })
end

function T.life_option(_, bb, r, life, label, selected)
    local fg = plate(bb, r, { selected = selected, gems = false })
    Draw.text(bb, r.x + r.w / 2, r.y + floor(r.h * 0.37), tostring(life), floor(r.h * 0.5), { font = "number", color = fg })
    local lab = upper(label)
    local px = floor(r.h * 0.16)
    spaced(bb, r.x + r.w / 2, r.y + floor(r.h * 0.75), lab, px, "bold", fg, floor(px * 0.18))
end

-- Previa da mesa de 4 no estilo do tema (moldura chanfrada; nomes girados para quem senta).
function T.preview(_, bb, s, kind, color)
    color = color or BLACK
    local px = floor(s.w * 0.12)
    if kind == "rows" then
        chamfer(bb, s.x, s.y, s.w, s.h, floor(s.w * 0.07), 4, color)
        local pad = floor(s.w * 0.08)
        local gap = floor(s.h * 0.06)
        for _, c in ipairs(Layout.seats(4, s.w - 2 * pad, s.h - 2 * pad, gap)) do
            local r = { x = s.x + pad + c.x + 4, y = s.y + pad + c.y, w = c.w - 8, h = c.h }
            chamfer(bb, r.x, r.y, r.w, r.h, floor(r.w * 0.14), 3, color)
            rot_text(bb, r.x + r.w / 2, r.y + r.h / 2, I18n.player(c.index), px, { bold = true, color = color }, c.rotation)
        end
        diamond(bb, s.x + s.w / 2, s.y + s.h / 2, floor(s.w * 0.035), floor(s.w * 0.035), color)
        return
    end
    chamfer(bb, s.x, s.y, s.w, s.h, floor(s.w * 0.04), 4, color)
    local t = 3
    for y = 4, s.h - 5 do
        local x = (y + 0.5) * s.w / s.h
        Draw.rect(bb, s.x + x - t / 2, s.y + y, t, 1, color)
        Draw.rect(bb, s.x + s.w - x - t / 2, s.y + y, t, 1, color)
    end
    local cx, cy = s.x + s.w / 2, s.y + s.h / 2
    local rr = floor(s.w * 0.08)
    Draw.ellipse(bb, cx, cy, rr, rr, color)
    Draw.ellipse(bb, cx, cy, rr - 4, rr - 4, WHITE)
    diamond(bb, cx, cy, floor(rr * 0.5), floor(rr * 0.7), color)
    local o = { bold = true, color = color }
    rot_text(bb, cx, s.y + s.h * 0.84, I18n.player(1), px, o, 0)
    rot_text(bb, s.x + s.w * 0.2, cy, I18n.player(2), px, o, 90)
    rot_text(bb, cx, s.y + s.h * 0.16, I18n.player(3), px, o, 180)
    rot_text(bb, s.x + s.w * 0.8, cy, I18n.player(4), px, o, 270)
end

function T:seating_option(bb, r, kind, label, selected, disabled)
    local on = selected and not disabled
    local color = disabled and GRAY or BLACK
    plate(bb, r, { thick = on and 13 or 8, disabled = disabled, gems = false })
    local ph = floor(r.h * 0.56)
    local pw = floor(ph * 178 / 236)
    local s = { x = r.x + floor((r.w - pw) / 2), y = r.y + floor(r.h * 0.07), w = pw, h = ph }
    self:preview(bb, s, kind, color)
    local px = floor(r.h * 0.068)
    local cy = s.y + s.h + floor((r.y + r.h - s.y - s.h) / 2) - 4
    if on then
        local tw = Draw.text_width(label, px, "bold")
        local pad = floor(px * 0.8)
        tag(bb, r.x + r.w / 2 - tw / 2 - pad, cy, tw + 2 * pad, floor(px * 1.75), BLACK)
        Draw.text(bb, r.x + r.w / 2, cy, label, px, { bold = true, color = WHITE })
    else
        Draw.text(bb, r.x + r.w / 2, cy, label, px, { bold = true, color = color })
    end
end

function T.theme_option(_, bb, r, name, selected)
    local fg = plate(bb, r, { selected = selected })
    local label = upper(name)
    local px = fit_spaced(label, floor(r.h * 0.38), "bold", 0.12, r.w - 80)
    spaced(bb, r.x + r.w / 2, r.y + floor(r.h / 2), label, px, "bold", fg, floor(px * 0.12))
end

return T
