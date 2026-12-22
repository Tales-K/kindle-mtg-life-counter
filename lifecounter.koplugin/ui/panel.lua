-- Painel de um jogador na mesa em duas fileiras (so KOReader): monta o contexto (geometria de
-- core/layout e o estado do jogador) e o tema atual pinta (gancho panel, ver ui/themes/base).
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local I18n = require("core.i18n")
local Layout = require("core.layout")
local Theme = require("ui/theme")
local Screen = Device.screen

local Panel = {}

-- Contexto do gancho panel: painel "em pe" pw x ph; rotation (0/180) so gira a miniatura;
-- delta: texto da variacao recente ("-6") ou nil; starter: etiqueta "P3 comeca"; quip: frase de
-- quem perdeu (core/quips) ou nil.
function Panel.context(game, index, pw, ph, rotation, delta, starter, quip)
    local player = game.players[index]
    local status = game:status(index)
    local g = Layout.panel(pw, ph, game.player_count)
    local m = g.minimap
    local cells = {}
    for _, c in ipairs(Layout.minimap(game.player_count, rotation, m.w, m.h)) do
        cells[#cells + 1] = { index = c.index, x = m.x + c.x, y = m.y + c.y, w = c.w, h = c.h,
                              is_self = c.index == index, value = player.cmd[c.index] or 0 }
    end
    return {
        game = game, index = index, player = player, n = game.player_count,
        life = player.life, poison = player.poison, starting_life = game.starting_life,
        status = status, out = status ~= nil, label = I18n.player(index),
        delta = delta, starter = starter and true or false, rotation = rotation or 0, quip = quip,
        w = pw, h = ph, g = g, cells = cells,
    }
end

function Panel.render(game, index, pw, ph, rotation, delta, starter, quip)
    local bb = Blitbuffer.new(pw, ph, Screen.bb:getType())
    Theme.current():panel(bb, Panel.context(game, index, pw, ph, rotation, delta, starter, quip))
    return bb
end

-- Painel ja virado para quem esta sentado (rotation 0 ou 180). O chamador libera o buffer.
function Panel.render_oriented(game, index, pw, ph, rotation, delta, starter, quip)
    local bb = Panel.render(game, index, pw, ph, rotation, delta, starter, quip)
    if rotation == 180 then
        local rotated = bb:rotatedCopy(180)
        bb:free()
        return rotated
    end
    return bb
end

return Panel
