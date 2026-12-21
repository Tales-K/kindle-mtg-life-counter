-- Ajudantes de desenho compartilhados pelas telas (so KOReader). So preto e branco puros:
-- formas com paintRect/paintRoundedRect/paintBorder, sem anti-aliasing.
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Text = require("core.text")
local TextWidget = require("ui/widget/textwidget")
local Screen = Device.screen

local Draw = {}

local BLACK = Blitbuffer.COLOR_BLACK
local CAP = 0.714 -- altura dos algarismos/maiusculas da Noto Sans, em fracao do tamanho da fonte
Draw.CAP = CAP

-- Fontes por papel ("regular", "bold", "number" e outros que um tema nomear), vindas do tema atual
-- (ui/theme chama Draw.use_fonts). Cada fonte e um nome do KOReader ("cfont", "NotoSans-Bold.ttf")
-- ou um arquivo do plugin ("fonts/C059-Bold.otf"). Papel sem fonte: number -> bold -> regular.
local DEFAULT_FONTS = { regular = "cfont", bold = "NotoSans-Bold.ttf", number = "NotoSans-Bold.ttf" }
local FALLBACK = { number = "bold", bold = "regular" }
-- Altura das maiusculas ja conhecida (a Noto do classico fica exatamente como antes).
local KNOWN_CAPS = { cfont = CAP, ["NotoSans-Bold.ttf"] = CAP, ["NotoSans-Regular.ttf"] = CAP }
local fonts, caps = DEFAULT_FONTS, {}

-- Pasta do plugin (absoluta): App.open grava; sem isso, deduz do caminho deste arquivo.
local function absolute(p)
    if p:sub(1, 1) == "/" then return p end
    local lfs = require("libs/libkoreader-lfs")
    return (lfs.currentdir() .. "/" .. p:gsub("^%./", ""))
end

function Draw.plugin_dir()
    if not Draw._plugin_dir then
        local src = debug.getinfo(1, "S").source:gsub("^@", "")
        Draw._plugin_dir = absolute(src:match("^(.*)/ui/[^/]*$") or ".")
    end
    return Draw._plugin_dir
end

function Draw.set_plugin_dir(p)
    Draw._plugin_dir = p and absolute(p) or nil
end

-- Troca as fontes (e alturas de maiuscula fixas, opcionais) por papel; devolve as anteriores.
function Draw.use_fonts(f, c)
    local pf, pc = fonts, caps
    fonts, caps = f or DEFAULT_FONTS, c or {}
    return pf, pc
end

local function role_of(v)
    if type(v) == "string" then return v end
    return v and "bold" or "regular"
end
Draw.role_of = role_of

-- O Font:getFace do KOReader so abre caminhos relativos a pasta de fontes dele ("./fonts"):
-- um arquivo do plugin vira um caminho relativo que sobe ate a raiz e desce ate ele.
local plugin_names = {}
local function plugin_font(spec)
    if plugin_names[spec] then return plugin_names[spec] end
    local FontList = require("fontlist")
    local base = absolute(FontList.fontdir)
    local depth = 0
    for _ in base:gmatch("[^/]+") do depth = depth + 1 end
    local name = string.rep("../", depth) .. (Draw.plugin_dir() .. "/" .. spec):gsub("^/+", "")
    plugin_names[spec] = name
    return name
end

local function font_spec(role)
    local r = role
    while r and not fonts[r] do r = FALLBACK[r] or (r ~= "regular" and "regular" or nil) end
    return r and fonts[r] or DEFAULT_FONTS[role] or DEFAULT_FONTS.regular
end

local function font_name(role)
    local spec = font_spec(role)
    if spec:sub(1, 6) == "fonts/" then return plugin_font(spec) end
    return spec
end

-- Fonte com tamanho em pixels de verdade (o KOReader escala o tamanho pela tela).
local px_ratio
local warned = {}
local function face(px, role)
    px_ratio = px_ratio or (Screen:scaleBySize(1000) / 1000)
    local size = math.max(4, math.floor(px / px_ratio + 0.5))
    local name = font_name(role)
    local f = Font:getFace(name, size)
    if not f then
        if not warned[name] then
            warned[name] = true
            require("logger").warn("lifecounter: font not found", name)
        end
        f = Font:getFace(role == "regular" and DEFAULT_FONTS.regular or DEFAULT_FONTS.bold, size)
    end
    return f
end

function Draw.face(px, role)
    return face(px, role_of(role))
end

-- Tamanho do KOReader (o que Font:getFace recebe) em pixels.
function Draw.ko(size)
    return Screen:scaleBySize(size)
end

-- Altura das maiusculas (fracao do tamanho) da fonte do papel: fixa pelo tema, conhecida, ou
-- medida uma vez no "H" da fonte (guardada por fonte).
local cap_cache = {}
function Draw.cap(role)
    role = role_of(role)
    if caps[role] then return caps[role] end
    local name = font_name(role)
    local c = KNOWN_CAPS[name] or cap_cache[name]
    if c then return c end
    local f = face(200, role)
    local ok, g = pcall(f.ftsize.renderGlyph, f.ftsize, 72) -- "H"
    c = (ok and g and g.t > 0) and g.t / f.size or CAP
    if ok and g and g.bb then g.bb:free() end
    cap_cache[name] = c
    return c
end

-- A tela esta visivel (nenhuma tela cheia por cima)? Para nao redesenhar o que esta escondido:
-- ao voltar para cima, o fechamento de quem cobria ja redesenha tudo.
function Draw.on_top(UIManager, w)
    local stack = UIManager._window_stack or {}
    for i = #stack, 1, -1 do
        local top = stack[i].widget
        if top == w then return true end
        if top.covers_fullscreen then return false end
    end
    return false
end

-- Texto que cabe em (max_w x max_h): reduz a fonte ate caber, nunca corta.
-- Gira o desenho "em pe" para a borda do jogador, no mesmo sentido de core/sides (to_screen):
-- 90 = o "cima" do desenho aponta para a direita da tela. O Blitbuffer gira no sentido contrario.
-- Libera `bb` quando gira.
function Draw.orient(bb, rotation)
    if not rotation or rotation == 0 then return bb end
    local r = bb:rotatedCopy((360 - rotation) % 360)
    bb:free()
    return r
end

-- Texto que cabe em (max_w x max_h): reduz a fonte ate caber, nunca corta. px em pixels;
-- role: papel da fonte (ou true = "bold").
function Draw.fit_text(text, max_w, max_h, px, role, color)
    role = role_of(role)
    local tw
    while px >= 6 do
        tw = TextWidget:new{ text = text, face = face(px, role), fgcolor = color or BLACK, padding = 0 }
        local s = tw:getSize()
        if s.w <= max_w and s.h <= max_h then return tw end
        tw:free()
        px = math.floor(px * 0.9)
    end
    return TextWidget:new{ text = text, face = face(6, role), fgcolor = color or BLACK, padding = 0 }
end

-- Texto centrado no retangulo (com folga de 8 px), reduzido ate caber; a altura das maiusculas
-- fica no meio (assim fontes com ascendentes diferentes ficam igualmente centradas).
function Draw.centered(bb, r, text, px, role, color)
    local tw = Draw.fit_text(text, r.w - 16, r.h - 16, px, role, color)
    local s = tw:getSize()
    local cap = Draw.cap(role) * tw.face.size
    tw:paintTo(bb, r.x + math.floor((r.w - s.w) / 2), math.floor(r.y + r.h / 2 + cap / 2 - tw:getBaseline() + 0.5))
    tw:free()
end

function Draw.box(bb, r, width, color)
    bb:paintBorder(r.x, r.y, r.w, r.h, width or 2, color or BLACK)
end

local function widget(text, px, role, color)
    return TextWidget:new{ text = text, face = face(px, role), fgcolor = color or BLACK, padding = 0 }
end

-- Texto com a altura das maiusculas centrada em cy. align: "center" (x = centro), "left", "right".
-- opts: font (papel da fonte; sem ele, bold = true usa "bold" e o resto "regular"), color, align.
-- Devolve a largura desenhada.
function Draw.text(bb, x, cy, text, px, opts)
    opts = opts or {}
    local role = opts.font or role_of(opts.bold)
    local tw = widget(text, px, role, opts.color)
    local w = tw:getSize().w
    local cap = Draw.cap(role) * tw.face.size
    local y = math.floor(cy + cap / 2 - tw:getBaseline() + 0.5)
    local left = x
    if opts.align == "left" then left = x
    elseif opts.align == "right" then left = x - w
    else left = x - math.floor(w / 2) end
    tw:paintTo(bb, left, y)
    tw:free()
    return w
end

-- role: papel da fonte (ou true = "bold", nil = "regular").
function Draw.text_width(text, px, role)
    local tw = widget(text, px, role_of(role))
    local w = tw:getSize().w
    tw:free()
    return w
end

-- Cabe numa linha (largura max_w) no tamanho px?
function Draw.fits(text, max_w, px, role)
    return Draw.text_width(text, px, role) <= max_w
end

-- MAIUSCULAS com acentos e letras UTF-8 uma a uma (core/text).
Draw.upper = Text.upper
Draw.chars = Text.chars

-- Reduz px (x 0,92 por vez) ate fits(px) ou ate min_px.
function Draw.shrink(px, min_px, fits)
    while px > min_px and not fits(px) do px = math.floor(px * 0.92) end
    return px
end

-- Texto com espaco extra entre as letras (a TextWidget nao tem letter-spacing): track pixels a
-- mais entre uma letra e a seguinte. Largura e desenho letra a letra.
function Draw.spaced_width(text, px, role, track)
    local w, cs = 0, Text.chars(text)
    for i, ch in ipairs(cs) do
        w = w + Draw.text_width(ch, px, role) + (i < #cs and track or 0)
    end
    return w
end

-- align como Draw.text (no centro, a esquerda fica em x - floor(w / 2)); devolve a largura.
function Draw.spaced(bb, x, cy, text, px, role, color, track, align)
    local w = Draw.spaced_width(text, px, role, track)
    local left = align == "left" and x or align == "right" and x - w or x - math.floor(w / 2)
    for _, ch in ipairs(Text.chars(text)) do
        left = left + Draw.text(bb, left, cy, ch, px, { font = role, color = color, align = "left" }) + track
    end
    return w
end

-- Centrado em cx sem arredondar, com espaco de px * ratio entre as letras; devolve a largura.
function Draw.spaced_center(bb, cx, cy, text, px, role, color, ratio)
    local w = Draw.spaced_width(text, px, role, px * ratio)
    Draw.spaced(bb, cx - w / 2, cy, text, px, role, color, px * ratio, "left")
    return w
end

-- Maior tamanho (ate px, nao abaixo de min_px, padrao 10) em que o texto espacado com
-- floor(px * track_ratio) cabe em max_w.
function Draw.fit_spaced(text, px, role, track_ratio, max_w, min_px)
    return Draw.shrink(px, min_px or 10, function(p)
        return Draw.spaced_width(text, p, role, math.floor(p * track_ratio)) <= max_w
    end)
end

-- Texto girado (0/90/180/270, como Draw.orient) centrado em (cx, cy), sobre fundo bg (padrao
-- branco) de altura px * h_ratio (padrao 1,3). opts como Draw.text.
function Draw.rotated_text(bb, cx, cy, text, px, opts, rotation, bg, h_ratio)
    local w = Draw.text_width(text, px, opts.font or role_of(opts.bold)) + 4
    local h = math.floor(px * (h_ratio or 1.3))
    local t = Blitbuffer.new(w, h, bb:getType())
    t:fill(bg or Blitbuffer.COLOR_WHITE)
    Draw.text(t, w / 2, h / 2, text, px, opts)
    t = Draw.orient(t, rotation)
    local tw, th = t:getWidth(), t:getHeight()
    bb:blitFrom(t, math.floor(cx - tw / 2), math.floor(cy - th / 2), 0, 0, tw, th)
    t:free()
end

-- Etiqueta "P3 comeca": pilula cheia na cor fg com o texto na cor bg. align como Draw.text.
function Draw.badge(bb, x, cy, text, px, fg, bg, align, role)
    role = role or "bold"
    local w = Draw.text_width(text, px, role)
    local pad = math.floor(px * 0.45)
    local left = align == "left" and x - pad or x - w / 2 - pad
    Draw.fill_round(bb, { x = math.floor(left), y = math.floor(cy - px * 0.8), w = math.floor(w + 2 * pad), h = math.floor(px * 1.6) },
        fg, math.floor(px * 0.5))
    Draw.text(bb, left + pad, cy, text, px, { font = role, color = bg, align = "left" })
end

-- Algarismo mais largo da fonte (as fontes dos temas nem sempre tem algarismos de largura igual).
local widest = {}
local function widest_digit(role)
    local name = font_name(role)
    if widest[name] then return widest[name] end
    local best, best_w = "0", -1
    for d = 0, 9 do
        local w = Draw.text_width(tostring(d), 100, role)
        if w > best_w then best, best_w = tostring(d), w end
    end
    widest[name] = best
    return best
end

-- Maior tamanho (px) em que `text` cabe em max_w de largura e max_h de altura de algarismo.
-- Mede com o algarismo mais largo repetido, entao o resultado vale para qualquer numero com a
-- mesma quantidade de caracteres (guardado em cache). role: papel da fonte (true = "bold").
local fit_cache = {}
function Draw.fit_px(text, max_w, max_h, role)
    role = role_of(role)
    local probe = string.rep(widest_digit(role), #text)
    local key = table.concat({ font_name(role), probe, max_w, max_h }, ":")
    if fit_cache[key] then return fit_cache[key] end
    local lo, hi = 8, math.max(8, math.floor(max_h / Draw.cap(role)))
    while lo < hi do
        local mid = math.floor((lo + hi + 1) / 2)
        local tw = widget(probe, mid, role)
        local w = tw:getSize().w
        tw:free()
        if w <= max_w then lo = mid else hi = mid - 1 end
    end
    fit_cache[key] = lo
    return lo
end

function Draw.rect(bb, x, y, w, h, color)
    x, y, w, h = math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), math.floor(h + 0.5)
    if w > 0 and h > 0 then bb:paintRect(x, y, w, h, color) end
end

function Draw.fill_round(bb, r, color, radius)
    bb:paintRoundedRect(r.x, r.y, r.w, r.h, color, radius)
end

function Draw.border_round(bb, r, width, color, radius)
    bb:paintBorder(r.x, r.y, r.w, r.h, width, color, radius, 0)
end

-- Faixas horizontais com meia-largura variando de hw0 (em y0) a hw1 (em y1), centradas em cx.
function Draw.trapezoid(bb, cx, y0, y1, hw0, hw1, color)
    y0, y1 = math.floor(y0 + 0.5), math.floor(y1 + 0.5)
    for y = y0, y1 do
        local t = y1 == y0 and 1 or (y - y0) / (y1 - y0)
        local hw = hw0 + (hw1 - hw0) * t
        Draw.rect(bb, cx - hw, y, 2 * hw, 1, color)
    end
end

function Draw.ellipse(bb, cx, cy, rx, ry, color)
    local y0, y1 = math.floor(cy - ry + 0.5), math.floor(cy + ry + 0.5)
    for y = y0, y1 do
        local d = (y + 0.5 - cy) / ry
        if d > -1 and d < 1 then
            local hw = rx * math.sqrt(1 - d * d)
            Draw.rect(bb, cx - hw, y, 2 * hw, 1, color)
        end
    end
end

function Draw.minus(bb, cx, cy, s, color)
    local t = math.max(8, math.floor(s / 6))
    Draw.rect(bb, cx - s / 2, cy - t / 2, s, t, color or BLACK)
end

function Draw.plus(bb, cx, cy, s, color)
    Draw.minus(bb, cx, cy, s, color)
    local t = math.max(8, math.floor(s / 6))
    Draw.rect(bb, cx - t / 2, cy - s / 2, t, s, color or BLACK)
end

-- Gota de veneno de altura s centrada em (cx, cy).
function Draw.drop(bb, cx, cy, s, color)
    local r = s * 0.32
    Draw.ellipse(bb, cx, cy + s * 0.5 - r, r, r, color)
    Draw.trapezoid(bb, cx, cy - s * 0.5, cy + s * 0.5 - r * 1.15, 0, r * 0.95, color)
end

-- Caveira de altura s, na cor fg, com olhos/nariz/dentes na cor bg.
function Draw.skull(bb, cx, cy, s, fg, bg)
    local top, bot = cy - s / 2, cy + s / 2
    Draw.ellipse(bb, cx, top + s * 0.37, s * 0.45, s * 0.37, fg)
    local jaw = { x = math.floor(cx - s * 0.27), y = math.floor(top + s * 0.55) }
    jaw.w, jaw.h = math.floor(s * 0.54), math.floor(bot - jaw.y)
    Draw.fill_round(bb, jaw, fg, math.floor(s * 0.07))
    local er = s * 0.12
    for _, dx in ipairs({ -1, 1 }) do
        Draw.ellipse(bb, cx + dx * s * 0.19, top + s * 0.38 + er * 0.05, er, er * 1.05, bg)
    end
    local ny = top + s * 0.60
    Draw.trapezoid(bb, cx, ny - s * 0.07, ny + s * 0.04, 0, s * 0.055, bg)
    local lw = math.max(4, math.floor(s * 0.035))
    for k = -1, 1 do
        Draw.rect(bb, cx + k * s * 0.12 - lw / 2, bot - s * 0.17, lw, s * 0.155, bg)
    end
end

-- Pinta (w x h) em (x0, y0) pixel a pixel: fn(u, v) devolve o tom de cinza (0 preto .. 255 branco)
-- no ponto (u, v) em [0,1)x[0,1) (centro do pixel) ou nil para deixar como esta. Junta pixels
-- vizinhos do mesmo tom numa faixa. (Tons como numeros: cores do Blitbuffer nao comparam com nil.)
function Draw.raster(bb, x0, y0, w, h, fn)
    x0, y0, w, h = math.floor(x0 + 0.5), math.floor(y0 + 0.5), math.floor(w + 0.5), math.floor(h + 0.5)
    for py = 0, h - 1 do
        local v = (py + 0.5) / h
        local run_x, run_c = 0, nil
        for px = 0, w do
            local c = px < w and fn((px + 0.5) / w, v) or nil
            if c ~= run_c then
                if run_c then bb:paintRect(x0 + run_x, y0 + py, px - run_x, 1, Blitbuffer.Color8(run_c)) end
                run_x, run_c = px, c
            end
        end
    end
end

-- Bandeiras em tons de cinza (o e-ink nao tem cor), so com retangulos.
local UK_BLUE, UK_RED, FLAG_WHITE = 0x70, 0x00, 0xFF
local BR_GREEN, BR_YELLOW, BR_BLUE = 0x80, 0xD8, 0x30

-- Union Jack (2:1): campo azul, aspas brancas com as vermelhas deslocadas (contratrocadas),
-- cruz branca larga e cruz vermelha de Sao Jorge. Medidas oficiais em 60 x 30.
local DIAG = math.sqrt(60 * 60 + 30 * 30)
local function uk(u, v)
    local x, y = u * 60, v * 30
    local dx, dy = math.abs(x - 30), math.abs(y - 15)
    if dx < 3 or dy < 3 then return UK_RED end
    if dx < 5 or dy < 5 then return FLAG_WHITE end
    local s1 = (x * 30 - y * 60) / DIAG          -- > 0: acima da diagonal principal
    local s2 = (x * 30 + y * 60 - 1800) / DIAG   -- > 0: abaixo da outra diagonal
    local left = x < 30
    if (left and s1 > -2 and s1 < 0) or (not left and s1 > 0 and s1 < 2)
        or (not left and s2 > -2 and s2 < 0) or (left and s2 > 0 and s2 < 2) then
        return UK_RED
    end
    if math.abs(s1) < 3 or math.abs(s2) < 3 then return FLAG_WHITE end
    return UK_BLUE
end

-- Bandeira do Brasil (10:7), em modulos 20 x 14: campo verde, losango amarelo, circulo azul
-- e a faixa branca: arcos de raio 8 e 8,5 com centro 2 modulos a esquerda do pe do diametro
-- vertical do circulo na base da bandeira (Lei 5.700).
local function br(u, v)
    local x, y = u * 20, v * 14
    local cx, cy = 10, 7
    local ddx, ddy = x - cx, y - cy
    if ddx * ddx + ddy * ddy <= 3.5 * 3.5 then
        local bx, by = x - (cx - 2), y - 14
        local d = math.sqrt(bx * bx + by * by)
        if d >= 8 and d <= 8.5 then return FLAG_WHITE end
        return BR_BLUE
    end
    if math.abs(ddx) / 8.3 + math.abs(ddy) / 5.3 <= 1 then return BR_YELLOW end
    return BR_GREEN
end

local FLAGS = { en = { fn = uk, ratio = 2 }, pt = { fn = br, ratio = 10 / 7 } }

function Draw.flag_ratio(lang) return FLAGS[lang].ratio end

-- Bandeira de altura h centrada em (cx, cy), com um filete preto em volta.
function Draw.flag(bb, lang, cx, cy, h)
    local f = FLAGS[lang]
    local w = math.floor(h * f.ratio + 0.5)
    local x, y = math.floor(cx - w / 2 + 0.5), math.floor(cy - h / 2 + 0.5)
    Draw.raster(bb, x, y, w, h, f.fn)
    bb:paintBorder(x - 2, y - 2, w + 4, h + 4, 2, BLACK)
end

-- Imagem do plugin (PNG/SVG) no retangulo, ja no tamanho, com cache: ver ui/images.
function Draw.image(bb, path, x, y, w, h, opts)
    return require("ui/images").draw(bb, path, x, y, w, h, opts)
end

return Draw
