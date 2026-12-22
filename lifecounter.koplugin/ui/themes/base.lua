-- Tema base: o visual classico (o de antes dos temas) e a API de ganchos que cada tema usa.
--
-- COMO FAZER UM TEMA (ui/themes/<id>.lua, imagens em assets/<id>/):
--
--   local Base = require("ui/themes/base")
--   local T = Base:extend{ id = "meu", fonts = { regular = "fonts/C059-Roman.otf", bold = ..., number = ... } }
--   function T:panel(bb, ctx) ... end   -- so os ganchos que mudam; o resto vem do base
--   return T
--
-- Para reaproveitar o desenho do base dentro de um gancho: Base.panel(self, bb, ctx), ou partes
-- dele (Base.panel_cells, Base.side_cells, Base.preview, Base.player_label).
-- A geometria e as zonas de toque NAO sao do tema: vem de core/layout, core/sides,
-- core/field_view, core/start_layout, core/new_game_layout e core/theme_layout. O tema so pinta
-- dentro dos retangulos/triangulos que recebe.
--
-- CAMPOS DO TEMA
--   id              id do tema (core/theme_pref; nome exibido no i18n: theme_<id>)
--   fonts           papel -> fonte. Papeis usados pelo base: regular, bold, number (vida, dano,
--                   veneno, 2..6, 20/40). Outros papeis que o tema nomear (ex.: script, geo) ficam
--                   disponiveis em Draw.text(..., { font = "script" }). Fonte: arquivo do plugin
--                   ("fonts/P052-Bold.otf") ou nome do KOReader ("cfont"). Papel ausente:
--                   number -> bold -> regular.
--   caps            (opcional) papel -> altura das maiusculas em fracao do tamanho; sem isso e
--                   medida no "H" da fonte.
--   header_ratio    fracao da altura para o cabecalho da tela inicial (0,35 a 0,45; padrao 0,38)
--   menu_margin     margem lateral da tela inicial, fracao da largura (0,03 a 0,12; padrao 0,08)
--   new_game_buttons  "row" (Voltar | Comecar lado a lado) ou "stacked" (Comecar largo, Voltar
--                   embaixo)
--   menu_refresh    atualizacao do e-ink ao abrir as telas de menu: "ui" (padrao) ou "full"
--                   (para telas com grandes areas pretas)
--
-- REGRA DO E-INK: dentro da tela de jogo (panel, side_panel, board_background, center_bar,
-- sides_decorate, clock, dice, field) so preto e branco puros (BLACK/WHITE), nenhum cinza e
-- nenhuma imagem com tons: imagens la vao com Images threshold (1 bit). O toque repinta o painel
-- no modo rapido (A2/DU), em que cinza vira preto ou branco e deixa sujeira. Cinza so nas telas de
-- menu (inicial, Nova partida, temas, menu da partida).
-- DESEMPENHO: panel/side_panel rodam a cada toque no painel; nada de desenho pixel a pixel em
-- Lua ali (use Images, que guarda a imagem ja no tamanho).
--
-- GANCHOS DA TELA DE JOGO (bb ja criado no tamanho certo; pinte tudo, inclusive o fundo)
--   panel(bb, ctx)           painel de um jogador na mesa em fileiras, "em pe" (ctx.w x ctx.h;
--                            o chamador gira 180 para quem senta em cima)
--   side_panel(bb, ctx)      triangulo de um jogador na mesa "um de cada lado", "em pe" (ctx.w x
--                            ctx.h, ponta no meio de cima); so os pixels dentro do triangulo vao
--                            para a tela
--     ctx: game, index, player, n (jogadores), life, poison, starting_life, status (nil ou
--          "life"/"poison"/"commander"), out (bool), label ("P1"/"J1"), delta ("-6" ou nil),
--          starter (bool: etiqueta "P3 comeca"), rotation (panel: 0/180, so gira a miniatura;
--          side_panel: rotacao do triangulo na tela 0/90/180/270), seat (side_panel: "bottom",
--          "left", "top", "right"), w, h, g (geometria: core/layout Layout.panel ou core/sides
--          Sides.panel), cells (quadradinhos do dano de comandante, ja no quadro do painel:
--          { index, x, y, w, h, is_self, value }; is_self = o proprio jogador, "you"),
--          quip (frase de quem perdeu, core/quips, ou nil: so vem com a vida em zero ou menos,
--          5 s depois de zerar; desenhe na tela de derrota sem cobrir o - e o +; Base.quip_text)
--   board_background(bb, l)  fundo da tela inteira na mesa em fileiras, antes dos paineis
--                            (l = core/layout Layout.compute: panels, center, w, h)
--   center_bar(bb, c, ctx)   faixa central da mesa em fileiras com o botao MENU (c = retangulo
--                            da faixa; o toque vale na faixa toda); ctx = { game, layout }
--   sides_decorate(bb, l, ctx)  por cima dos 4 triangulos da mesa em X: diagonais e o botao
--                            redondo do menu (l = core/sides Sides.compute: menu {cx, cy, r});
--                            ctx = { game } (quem esta fora: game:status(i))
--   clock_spots(kind, l)     onde fica o tempo de partida: lista { x, y, w, h, rotation, px }
--                            (kind "rows" ou "sides"); chamado uma vez por tela de jogo
--   clock(bb, spot, text)    escreve o tempo ("1h05") num desses lugares, por cima do que ja esta
--                            desenhado (redesenhado sozinho a cada minuto)
--   dice(bb, r, text, final) quadrado do sorteio "Quem comeca?" no centro (final = resultado)
--   field(bb, ctx)           campo unico (dano de comandante ou veneno), "em pe" para o dono:
--     ctx: l (core/field_view View.layout: title, mini, field, button, zones, k, w, h), k, game,
--          owner, field, value (texto), title, hint, note, note_bold, delta, poison (bool),
--          cells (so dano: { index, x, y, w, h, role = "source"|"owner"|"other" })
--
-- GANCHOS DAS TELAS DE MENU (cinza permitido)
--   menu_background(bb, w, h, screen)  fundo; screen = "start" | "new_game" | "themes" | "menu"
--   start_header(bb, r, info)  cabecalho da tela inicial com o logo (info = { version })
--   footer(bb, r, text)        rodape da tela inicial ("SAMV MTG Life Counter · v28")
--   screen_title(bb, r, text, screen)  titulo da Nova partida, da tela de temas e do menu da partida
--   menu_button(bb, r, text, state)  botao; state = { id, primary (Continuar, Comecar), selected,
--                              disabled, badge ("v28 disponivel" ou nil) }
--   language(bb, r, active)    as duas bandeiras (metade esquerda ingles, direita portugues);
--                              active = "en" | "pt"
--   section_title(bb, r, text, state)  titulo de secao da Nova partida; state = { id = "players" |
--                              "life" | "seating", disabled, note ("so com 4 jogadores" ou nil) }
--   player_count(bb, r, n, selected)  opcao 2..6
--   life_option(bb, r, life, label, selected)  opcao 20 "Duelo" / 40 "Commander"
--   seating_option(bb, r, kind, label, selected, disabled)  previa da mesa de 4 ("rows"/"sides")
--   theme_option(bb, r, name, selected)  opcao na tela de temas, pintada pelo proprio tema (com
--                              as fontes dele ja ativas) como previa
--
-- AJUDANTES
--   ui/draw: Draw.text(bb, x, cy, text, px, { font, bold, color, align }), Draw.text_width,
--     Draw.fit_px(text, max_w, max_h, role), Draw.centered(bb, r, text, px, role, color),
--     Draw.cap(role), Draw.badge, Draw.rect, Draw.box, Draw.fill_round, Draw.border_round,
--     Draw.trapezoid, Draw.ellipse, Draw.minus, Draw.plus, Draw.drop, Draw.skull, Draw.flag,
--     Draw.orient, Draw.raster (lento: so em telas de menu ou uma vez para cache), Draw.ko(size),
--     Draw.upper (MAIUSCULAS com acento), Draw.chars, Draw.spaced / Draw.spaced_width /
--     Draw.spaced_center / Draw.fit_spaced (letras espacadas), Draw.shrink, Draw.rotated_text
--   ui/pure (preto e branco puros na tela de jogo): Pure.region(bb, x, y, w, h) limiariza o que
--     ja foi pintado (inclusive na tela girada), Pure.on_copy(bb, r, rotation, fn) desenha numa
--     copia que volta limiarizada (barra central, relogio, dado), Pure.text = Draw.text + limiar
--     so na caixa do texto
--   ui/images: Images.draw(bb, path, x, y, w, h, { fit = "contain", threshold = 128, invert, rotation }),
--     Images.get, Images.size; self:asset(name) = assets/<id>/<name>, self:image(bb, name, ...).
--     Logos da SAMV em assets/common/: samv_logo_full(_gray).png, samv_emblem(_gray).png.
local Blitbuffer = require("ffi/blitbuffer")
local Delta = require("core.delta")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Images = require("ui/images")
local Layout = require("core.layout")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local GRAY = Blitbuffer.Color8(0x99)
local DARK_GRAY = Blitbuffer.Color8(0x55)

local Base = {
    id = "base",
    fonts = { regular = "cfont", bold = "NotoSans-Bold.ttf", number = "NotoSans-Bold.ttf" },
    header_ratio = 0.38,
    menu_margin = 0.08,
    new_game_buttons = "row",
    menu_refresh = "ui",
}

Base.BLACK, Base.WHITE, Base.GRAY, Base.DARK_GRAY = BLACK, WHITE, GRAY, DARK_GRAY

-- Tema filho: herda tudo do pai e troca so o que definir.
function Base:extend(t)
    t = t or {}
    return setmetatable(t, { __index = self })
end

-- Caminho de uma imagem do tema (assets/<id>/<name>).
function Base:asset(name)
    return Images.path(self.id, name)
end

-- Desenha uma imagem do tema; opts como Images.draw.
function Base:image(bb, name, x, y, w, h, opts)
    return Images.draw(bb, self:asset(name), x, y, w, h, opts)
end

---------------------------------------------------------------------------------------------------
-- Tela de jogo

-- "P1" (ou a etiqueta "P1 comeca") com a altura das maiusculas em cy.
-- Frase de quem perdeu (ctx.quip) quebrada em linhas, centrada na caixa box {x, y, w, h}, no
-- maior tamanho que cabe (ate opts.max_px, nunca abaixo de opts.min_px), em preto e branco puros.
-- opts: font (papel, padrao "bold"), color, max_px, min_px, line (altura da linha / px, 1,25).
local fit_memo = {}
function Base.quip_text(bb, box, text, opts)
    opts = opts or {}
    local Pure = require("ui/pure")
    local Text = require("core.text")
    local role = opts.font or "bold"
    local ratio = opts.line or 1.25
    local max_px, min_px = opts.max_px or 40, opts.min_px or 16
    local key = table.concat({ text, box.w, box.h, role, max_px, min_px, ratio }, "|")
    local fit = fit_memo[key]
    if not fit then
        local px, lines = Text.fit_lines(text, box.w, box.h, function(t, size) return Draw.text_width(t, size, role) end,
            ratio, max_px, min_px)
        fit = { px = px, lines = lines }
        fit_memo[key] = fit
    end
    local lh = fit.px * ratio
    local cy = box.y + box.h / 2 - (#fit.lines - 1) * lh / 2
    for n, line in ipairs(fit.lines) do
        Pure.text(bb, box.x + math.floor(box.w / 2), math.floor(cy + (n - 1) * lh + 0.5), line, fit.px,
            { font = role, color = opts.color })
    end
    return fit.px, #fit.lines
end

-- Tela de derrota com a frase: caveira menor no alto da area e a frase embaixo. area = { x, y,
-- w, h }: o espaco da vida entre o - e o + (sem eles). skull(cx, cy, size) desenha a caveira do
-- tema. opts: max_px, min_px, font, ratio (fracao da altura para a caveira, 0,46).
function Base.quip_panel(bb, area, ctx, fg, skull, opts)
    opts = opts or {}
    local k = ctx.g.k
    local sk = math.floor(area.h * (opts.ratio or 0.46))
    if opts.skull_max then sk = math.min(sk, opts.skull_max) end
    skull(area.x + area.w / 2, area.y + sk / 2, sk)
    local gap = math.floor(10 * k + 0.5)
    local max_px = opts.max_px or math.floor(ctx.g.label.size * (ctx.seat and 1.1 or 0.95) + 0.5)
    return Base.quip_text(bb, { x = area.x, y = area.y + sk + gap, w = area.w, h = area.h - sk - gap }, ctx.quip,
        { color = fg, font = opts.font, max_px = max_px, min_px = opts.min_px or math.max(14, math.floor(18 * k + 0.5)) })
end

-- Area da frase na mesa em fileiras: da altura top a bot, entre o - (centro em glyph_dx) e o +.
function Base.quip_rows_area(ctx, glyph_dx, glyph_size, top, bot)
    local g = ctx.g
    local side = math.floor(glyph_dx + glyph_size / 2 + 18 * g.k + 0.5)
    top, bot = top or g.top_y, bot or g.bot_y
    return { x = side, y = top, w = ctx.w - 2 * side, h = bot - top }
end

-- Area da frase no triangulo: a caixa do numero, entre o - e o + (centros em minus_cx/plus_cx).
function Base.quip_sides_area(ctx, glyph_size, minus_cx, plus_cx)
    local g = ctx.g
    local n = g.number
    local pad = math.floor(glyph_size / 2 + 14 * g.k + 0.5)
    local left, right = (minus_cx or g.minus.cx) + pad, (plus_cx or g.plus.cx) - pad
    return { x = left, y = n.y, w = right - left, h = n.h }
end

function Base.player_label(_, bb, ctx, x, cy, size, fg, bg, align)
    if ctx.starter then
        Draw.badge(bb, x, cy, I18n.t("starts_badge", { player = ctx.label }), math.floor(size * 1.25), fg, bg, align)
    else
        Draw.text(bb, x, cy, ctx.label, size, { bold = true, color = fg, align = align })
    end
end

-- Mesa em miniatura do painel (fileiras): dano de comandante recebido de cada oponente.
function Base.panel_cells(_, bb, ctx, fg, bg)
    local k = ctx.g.k
    local inset, radius = math.floor(3 * k + 0.5), math.floor(10 * k + 0.5)
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            Draw.fill_round(bb, r, fg, radius)
            Draw.text(bb, cx, cy, I18n.t("you"), math.min(26 * k, r.h * 0.42, r.w * 0.24), { bold = true, color = bg })
        else
            Draw.border_round(bb, r, math.max(2, math.floor(4 * k + 0.5)), fg, radius)
            local v = c.value
            if v > 0 then
                local digits = #tostring(v)
                Draw.text(bb, cx, cy, tostring(v), math.min(52 * k, r.h * 0.74, digits > 1 and r.w * 0.5 / (digits - 1) or r.w * 0.62),
                    { font = "number", color = fg })
            else
                Draw.text(bb, cx, cy, "0", math.min(30 * k, r.h * 0.45), { color = fg })
            end
        end
    end
end

function Base:panel(bb, ctx)
    local g, pw, ph = ctx.g, ctx.w, ctx.h
    local fg, bg = BLACK, WHITE
    if ctx.out then fg, bg = WHITE, BLACK end
    bb:fill(bg)
    if not ctx.out then
        local b = g.border
        Draw.border_round(bb, { x = b.inset, y = b.inset, w = pw - 2 * b.inset, h = ph - 2 * b.inset }, b.width, fg, b.radius)
    end
    self:player_label(bb, ctx, g.label.x, g.label.cy, g.label.size, fg, bg, "left")

    Draw.border_round(bb, g.strip, g.strip.width, fg, g.strip.radius)
    local i = g.icon
    Draw.drop(bb, i.cx, i.cy - i.drop_dy, i.drop, fg)
    Draw.text(bb, i.cx, i.cy + i.text_dy, tostring(ctx.poison), i.text_size, { font = "number", color = fg })
    self:panel_cells(bb, ctx, fg, bg)

    Draw.minus(bb, g.glyph.dx, g.gy, g.glyph.size, fg)
    Draw.plus(bb, pw - g.glyph.dx, g.gy, g.glyph.size, fg)
    local number_px = g.skull / Draw.CAP
    if ctx.out and ctx.quip then
        Base.quip_panel(bb, Base.quip_rows_area(ctx, g.glyph.dx, g.glyph.size), ctx, fg,
            function(cx, cy, s) Draw.skull(bb, cx, cy, s, fg, bg) end)
    elseif ctx.out then
        Draw.skull(bb, pw / 2, g.gy, g.skull, fg, bg)
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", g.life_w, g.bot_y - g.top_y, "number")
        Draw.text(bb, pw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = math.floor(g.label.size * 1.1 + 0.5)
        Draw.text(bb, pw / 2, Delta.place(g.gy, number_px, size, g.label.cy, Draw.cap("number")), ctx.delta, size,
            { bold = true, color = fg })
    end
end

-- Mesa em miniatura do triangulo (mesa em X).
function Base.side_cells(_, bb, ctx, fg, bg)
    local k = ctx.g.k
    local inset, radius = math.floor(3 * k + 0.5), math.floor(10 * k + 0.5)
    for _, c in ipairs(ctx.cells) do
        local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        if c.is_self then
            Draw.fill_round(bb, r, fg, radius)
            Draw.text(bb, cx, cy, I18n.t("you"), math.min(30 * k, r.h * 0.5, r.w * 0.3), { bold = true, color = bg })
        else
            Draw.border_round(bb, r, math.max(2, math.floor(4 * k + 0.5)), fg, radius)
            local v = c.value
            Draw.text(bb, cx, cy, tostring(v), math.min((v > 0 and 52 or 32) * k, r.h * (v > 0 and 0.72 or 0.48), r.w * 0.3),
                { font = v > 0 and "number" or "regular", color = fg })
        end
    end
end

function Base:side_panel(bb, ctx)
    local g, uw, uh = ctx.g, ctx.w, ctx.h
    local fg, bg = BLACK, WHITE
    bb:fill(WHITE)
    if ctx.out then
        fg, bg = WHITE, BLACK
        Draw.trapezoid(bb, uw / 2, 0, uh, 0, uw / 2 + 1, BLACK)
    end
    self:player_label(bb, ctx, uw / 2, g.label.cy, g.label.size, fg, bg)

    Draw.border_round(bb, g.strip, g.strip.width, fg, g.strip.radius)
    local i = g.icon
    Draw.drop(bb, i.cx, i.cy - i.drop_dy, i.drop, fg)
    Draw.text(bb, i.cx, i.cy + i.text_dy, tostring(ctx.poison), i.text_size, { font = "number", color = fg })
    self:side_cells(bb, ctx, fg, bg)

    Draw.minus(bb, g.minus.cx, g.minus.cy, g.glyph, fg)
    Draw.plus(bb, g.plus.cx, g.plus.cy, g.glyph, fg)
    local n = g.number
    local number_px = g.skull / Draw.CAP
    if ctx.out and ctx.quip then
        Base.quip_panel(bb, Base.quip_sides_area(ctx, g.glyph), ctx, fg, function(cx, cy, s) Draw.skull(bb, cx, cy, s, fg, bg) end,
            { ratio = 0.4 })
    elseif ctx.out then
        Draw.skull(bb, uw / 2, g.gy, g.skull, fg, bg)
    else
        local txt = tostring(ctx.life)
        number_px = Draw.fit_px(#txt > 1 and txt or "00", n.w, n.h, "number")
        Draw.text(bb, uw / 2, g.gy, txt, number_px, { font = "number", color = fg })
    end
    if ctx.delta then
        local size = g.delta_size
        local cap = Draw.cap("number")
        local min_cy = g.label.cy + math.floor((g.label.size + size) * cap / 2 + 6 * g.k)
        Draw.text(bb, uw / 2, Delta.place(g.gy, number_px, size, min_cy, cap), ctx.delta, size, { bold = true, color = fg })
    end
end

function Base.board_background(_, bb, l)
    bb:paintRect(0, 0, l.w, l.h, WHITE)
end

-- Barra central: duas linhas e o botao MENU (o toque vale na barra toda).
function Base.center_bar(_, bb, c)
    local k = c.h / 86
    local lw = math.max(2, math.floor(4 * k + 0.5))
    bb:paintRect(c.x, c.y, c.w, lw, BLACK)
    bb:paintRect(c.x, c.y + c.h - lw - 1, c.w, lw, BLACK)
    local bw, pad = math.floor(220 * k), math.floor(10 * k)
    local button = { x = c.x + math.floor((c.w - bw) / 2), y = c.y + pad, w = bw, h = c.h - 2 * pad }
    Draw.border_round(bb, button, lw, BLACK, math.floor(14 * k))
    Draw.text(bb, c.x + c.w / 2, c.y + c.h / 2, I18n.t("menu_button"), 36 * k, { bold = true })
end

-- Diagonais da mesa e o botao de menu redondo no centro, por cima dos triangulos.
function Base.sides_decorate(_, bb, l)
    local t = math.max(4, math.floor(6 * l.w / 1072 + 0.5))
    for y = 0, l.h - 1 do
        local x = (y + 0.5) * l.w / l.h
        Draw.rect(bb, x - t / 2, y, t, 1, BLACK)
        Draw.rect(bb, l.w - x - t / 2, y, t, 1, BLACK)
    end
    local m = l.menu
    Draw.ellipse(bb, m.cx, m.cy, m.r, m.r, BLACK)
    Draw.ellipse(bb, m.cx, m.cy, m.r - t, m.r - t, WHITE)
    -- Tres tracos (menu), legiveis de qualquer lado.
    local bw, bh = math.floor(m.r * 0.9), math.max(4, math.floor(m.r * 0.13))
    for k = -1, 1 do
        Draw.rect(bb, m.cx - bw / 2, m.cy + k * m.r * 0.32 - bh / 2, bw, bh, BLACK)
    end
end

-- Onde fica o tempo de partida, discreto e pequeno, uma vez virado para cada lado da mesa:
-- duas fileiras: na barra do MENU, a esquerda do botao (para quem senta embaixo) e a direita (girado,
-- para quem senta em cima); um de cada lado: logo abaixo (P1) e logo acima (P3, girado) do botao redondo.
function Base.clock_spots(_, kind, l)
    if kind == "sides" then
        local m = l.menu
        local k = m.r / 64
        local w, h, gap = math.floor(120 * k), math.floor(40 * k), math.floor(28 * k)
        local x = math.floor(m.cx - w / 2)
        return {
            { x = x, y = math.floor(m.cy + m.r + gap - h / 2), w = w, h = h, rotation = 0, px = 24 * k },
            { x = x, y = math.floor(m.cy - m.r - gap - h / 2), w = w, h = h, rotation = 180, px = 24 * k },
        }
    end
    local c = l.center
    local k = c.h / 86
    local lw = math.max(2, math.floor(4 * k + 0.5))
    local bw = math.floor(220 * k)
    local side = (c.w - bw) / 2 -- largura de cada lado do botao
    local w, h = math.floor(160 * k), c.h - 2 * lw - 4
    local y = c.y + lw + 2
    return {
        { x = math.floor(c.x + side / 2 - w / 2), y = y, w = w, h = h, rotation = 0, px = 26 * k },
        { x = math.floor(c.x + c.w - side / 2 - w / 2), y = y, w = w, h = h, rotation = 180, px = 26 * k },
    }
end

-- So o texto, sobre o que ja esta desenhado (as diagonais e os paineis continuam).
function Base.clock(_, bb, sp, text)
    local t = Blitbuffer.new(sp.w, sp.h, bb:getType())
    t:blitFrom(bb, 0, 0, sp.x, sp.y, sp.w, sp.h)
    t = Draw.orient(t, (360 - sp.rotation) % 360)
    Draw.text(t, t:getWidth() / 2, t:getHeight() / 2, text, sp.px)
    t = Draw.orient(t, sp.rotation)
    bb:blitFrom(t, sp.x, sp.y, 0, 0, sp.w, sp.h)
    t:free()
end

function Base.dice(_, bb, r, text, final)
    local k = r.w / 240
    local fg, bg = BLACK, WHITE
    if final then fg, bg = bg, fg end
    Draw.fill_round(bb, r, BLACK, math.floor(30 * k))
    local inner = { x = r.x + math.floor(8 * k), y = r.y + math.floor(8 * k), w = r.w - math.floor(16 * k), h = r.h - math.floor(16 * k) }
    Draw.fill_round(bb, inner, bg, math.floor(24 * k))
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, 110 * k, { bold = true, color = fg })
end

-- Campo unico, "em pe" para o dono.
function Base.field(_, bb, ctx)
    local l, k = ctx.l, ctx.k
    bb:fill(WHITE)
    local t = l.title
    Draw.text(bb, l.w / 2, t.cy, ctx.title, t.size, { bold = true })
    Draw.text(bb, l.w / 2, t.sub_cy, ctx.hint, t.sub_size)
    local m = l.mini
    if ctx.poison then
        Draw.drop(bb, m.x + m.w / 2, m.y + m.h / 2, m.h * 0.8, BLACK)
    else
        local inset, radius = math.floor(4 * k + 0.5), math.floor(10 * k + 0.5)
        for _, c in ipairs(ctx.cells) do
            local r = { x = c.x + inset, y = c.y, w = c.w - 2 * inset, h = c.h }
            local cx, cy = r.x + r.w / 2, r.y + r.h / 2
            local size = math.min(30 * k, r.h * 0.45, r.w * 0.28)
            if c.role == "source" then
                Draw.fill_round(bb, r, BLACK, radius)
                Draw.text(bb, cx, cy, I18n.player(c.index), size * 1.2, { bold = true, color = WHITE })
            elseif c.role == "owner" then
                Draw.border_round(bb, r, math.max(3, math.floor(6 * k + 0.5)), BLACK, radius)
                Draw.text(bb, cx, cy, I18n.t("you"), size, { bold = true })
            else
                Draw.border_round(bb, r, math.max(1, math.floor(2 * k + 0.5)), BLACK, radius)
                Draw.text(bb, cx, cy, I18n.player(c.index), size)
            end
        end
    end

    local f = l.field
    local lw = math.max(3, math.floor(7 * k + 0.5))
    Draw.border_round(bb, f, lw, BLACK, math.floor(26 * k))
    local cy = f.y + f.h / 2 - 30 * k
    local gdx, gs = 90 * k, 80 * k
    Draw.minus(bb, f.x + gdx, cy, gs)
    Draw.plus(bb, f.x + f.w - gdx, cy, gs)
    local v = ctx.value
    local px = Draw.fit_px(#v > 1 and v or "00", f.w - 2 * (gdx + gs), f.h * 0.6, "number")
    Draw.text(bb, l.w / 2, cy, v, px, { font = "number" })
    if ctx.delta then
        local size = math.floor(56 * k + 0.5)
        Draw.text(bb, l.w / 2, Delta.place(cy, px, size, f.y + math.floor(50 * k), Draw.cap("number")), ctx.delta, size, { bold = true })
    end
    Draw.text(bb, l.w / 2, f.y + f.h - 80 * k, ctx.note, 44 * k, { bold = ctx.note_bold })

    local b = l.button
    Draw.fill_round(bb, b, BLACK, math.floor(26 * k))
    Draw.text(bb, b.x + b.w / 2, b.y + b.h / 2, I18n.t("field_ok"), 56 * k, { bold = true, color = WHITE })
end

---------------------------------------------------------------------------------------------------
-- Telas de menu

function Base.menu_background(_, bb, w, h)
    bb:paintRect(0, 0, w, h, WHITE)
end

-- Logo cinza da SAMV, inteiro e centrado.
function Base.start_header(_, bb, r)
    local pad = math.floor(r.h * 0.06)
    Images.draw(bb, Images.path("common", "samv_logo_full_gray.png"), r.x, r.y + pad, r.w, r.h - pad, { fit = "contain" })
end

function Base.footer(_, bb, r, text)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, text, math.floor(r.h * 0.5), { color = DARK_GRAY })
end

-- Titulo numa linha; se nao couber, quebra antes da versao "(vN)" (ou do ultimo espaco).
function Base.screen_title(_, bb, r, text)
    local big, small = Draw.ko(52), Draw.ko(36)
    if Draw.fits(text, r.w - 16, big, true) then return Draw.centered(bb, r, text, big, true) end
    local a, b = text:match("^(.-)%s+(%(.*%))$")
    if not a then a, b = text:match("^(.*)%s+(%S+)$") end
    if not a then return Draw.centered(bb, r, text, big, true) end
    local h1 = math.floor(r.h * 0.6)
    Draw.centered(bb, { x = r.x, y = r.y, w = r.w, h = h1 }, a, big, true)
    Draw.centered(bb, { x = r.x, y = r.y + h1 - 12, w = r.w, h = r.h - h1 + 12 }, b, small, false)
end

-- Botao retangular: normal (borda fina), principal (borda grossa, negrito), selecionado (preto),
-- desativado (cinza); com selo (pilula preta a direita do texto).
function Base.menu_button(_, bb, r, text, state)
    state = state or {}
    local fg, role = BLACK, "regular"
    if state.selected then
        bb:paintRect(r.x, r.y, r.w, r.h, BLACK)
        fg, role = WHITE, "bold"
    elseif state.disabled then
        Draw.box(bb, r, 3, GRAY)
        fg = GRAY
    elseif state.primary then
        Draw.box(bb, r, 8)
        role = "bold"
    else
        Draw.box(bb, r, 3)
    end
    local px = Draw.ko(40)
    if not state.badge then return Draw.centered(bb, r, text, px, role, fg) end
    local bpx = math.floor(px * 0.62)
    local pad, gap = math.floor(bpx * 0.45), math.floor(px * 0.5)
    local tw = Draw.text_width(text, px, role)
    local bw = Draw.text_width(state.badge, bpx, "bold") + 2 * pad
    local x0 = r.x + math.floor((r.w - tw - gap - bw) / 2)
    local cy = r.y + r.h / 2
    Draw.text(bb, x0, cy, text, px, { font = role, color = fg, align = "left" })
    Draw.badge(bb, x0 + tw + gap + pad, cy, state.badge, bpx, fg, state.selected and BLACK or WHITE, "left")
end

-- Botao de idioma: duas metades, cada uma com a bandeira e o nome; a ativa com borda grossa e nome em negrito.
function Base.language(_, bb, r, active)
    local gap = math.floor(r.h * 0.12)
    local half = math.floor((r.w - gap) / 2)
    for i, lang in ipairs({ "en", "pt" }) do
        local box = { x = r.x + (i - 1) * (half + gap), y = r.y, w = half, h = r.h }
        local on = lang == active
        Draw.border_round(bb, box, on and 9 or 2, BLACK, math.floor(r.h * 0.12))
        local fh = math.floor(r.h * 0.52)
        local cy = box.y + math.floor(r.h * 0.39)
        Draw.flag(bb, lang, box.x + box.w / 2, cy, fh)
        Draw.text(bb, box.x + box.w / 2, box.y + math.floor(r.h * 0.83), I18n.t("lang_" .. lang),
            math.floor(r.h * 0.17), { bold = on })
    end
end

function Base.section_title(_, bb, r, text, state)
    state = state or {}
    local fg = state.disabled and GRAY or BLACK
    local px = math.floor(r.h * 0.55)
    local cy = r.y + math.floor(r.h * 0.42)
    Draw.text(bb, r.x, cy, text, px, { bold = true, color = fg, align = "left" })
    if state.note then
        Draw.text(bb, r.x + r.w, cy, state.note, math.floor(px * 0.8), { color = fg, align = "right" })
    end
    Draw.rect(bb, r.x, r.y + r.h - 3, r.w, 3, fg)
end

-- Opcao com o numero grande: preta quando marcada, contorno quando nao.
local function choice(bb, r, selected)
    if selected then
        Draw.fill_round(bb, r, BLACK, math.floor(r.h * 0.12))
        return WHITE
    end
    Draw.border_round(bb, r, 3, BLACK, math.floor(r.h * 0.12))
    return BLACK
end

function Base.player_count(_, bb, r, n, selected)
    local fg = choice(bb, r, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, tostring(n), math.floor(r.h * 0.55), { font = "number", color = fg })
end

function Base.life_option(_, bb, r, life, label, selected)
    local fg = choice(bb, r, selected)
    Draw.text(bb, r.x + r.w / 2, r.y + math.floor(r.h * 0.42), tostring(life), math.floor(r.h * 0.5), { font = "number", color = fg })
    Draw.text(bb, r.x + r.w / 2, r.y + math.floor(r.h * 0.8), label, math.floor(r.h * 0.17), { color = fg })
end

-- Previa de uma mesa de 4 no estilo da mesa em miniatura: tela em pe, um quadradinho por jogador.
local function mini_cell(bb, cx, cy, cw, ch, index, size, color)
    local r = { x = math.floor(cx - cw / 2), y = math.floor(cy - ch / 2), w = math.floor(cw), h = math.floor(ch) }
    Draw.border_round(bb, r, 3, color, math.floor(ch * 0.18))
    Draw.text(bb, cx, cy, I18n.player(index), size, { bold = true, color = color })
end

function Base.preview(_, bb, s, kind, color)
    color = color or BLACK
    Draw.border_round(bb, s, 4, color, math.floor(s.w * 0.06))
    if kind == "rows" then
        local pad = math.floor(s.w * 0.07)
        for _, c in ipairs(Layout.seats(4, s.w - 2 * pad, s.h - 2 * pad, math.floor(s.h * 0.08))) do
            local r = { x = s.x + pad + c.x + 4, y = s.y + pad + c.y, w = c.w - 8, h = c.h }
            Draw.border_round(bb, r, 3, color, math.floor(r.w * 0.12))
            Draw.text(bb, r.x + r.w / 2, r.y + r.h / 2, I18n.player(c.index), r.w * 0.3, { bold = true, color = color })
        end
        return
    end
    -- Um de cada lado: as diagonais, o botao redondo no meio e um quadradinho perto de cada borda.
    local t = 3
    for y = 0, s.h - 1 do
        local x = (y + 0.5) * s.w / s.h
        Draw.rect(bb, s.x + x - t / 2, s.y + y, t, 1, color)
        Draw.rect(bb, s.x + s.w - x - t / 2, s.y + y, t, 1, color)
    end
    local cx, cy = s.x + s.w / 2, s.y + s.h / 2
    local rr = s.w * 0.07
    Draw.ellipse(bb, cx, cy, rr, rr, color)
    Draw.ellipse(bb, cx, cy, rr - t, rr - t, WHITE)
    local cw, ch, size = s.w * 0.3, s.w * 0.17, s.w * 0.075
    mini_cell(bb, cx, s.y + s.h * 0.82, cw, ch, 1, size, color)
    mini_cell(bb, s.x + s.w * 0.16, cy, ch, cw, 2, size, color)
    mini_cell(bb, cx, s.y + s.h * 0.18, cw, ch, 3, size, color)
    mini_cell(bb, s.x + s.w * 0.84, cy, ch, cw, 4, size, color)
end

-- Previa e nome; a marcada com borda grossa e nome em negrito; desativada em cinza.
function Base:seating_option(bb, r, kind, label, selected, disabled)
    local color = disabled and GRAY or BLACK
    local on = selected and not disabled
    Draw.border_round(bb, r, on and 9 or 2, color, math.floor(r.w * 0.06))
    local ph = math.floor(r.h * 0.74)
    local pw = math.min(math.floor(ph * 1072 / 1448), r.w - 40)
    ph = math.floor(pw * 1448 / 1072)
    local s = { x = r.x + math.floor((r.w - pw) / 2), y = r.y + math.floor(r.h * 0.05), w = pw, h = ph }
    self:preview(bb, s, kind, color)
    Draw.text(bb, r.x + r.w / 2, s.y + s.h + math.floor((r.y + r.h - s.y - s.h) / 2), label,
        math.floor(r.h * 0.07), { bold = on, color = color })
end

function Base.theme_option(_, bb, r, name, selected)
    Draw.border_round(bb, r, selected and 9 or 3, BLACK, math.floor(r.h * 0.12))
    Draw.centered(bb, r, name, math.floor(r.h * 0.42), selected and "bold" or "regular")
end

return Base
