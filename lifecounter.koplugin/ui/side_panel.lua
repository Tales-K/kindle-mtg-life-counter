-- Triangulo de um jogador na mesa "um de cada lado" (so KOReader): monta o contexto (geometria
-- de core/sides e o estado do jogador) e o tema atual pinta (ganchos side_panel e sides_decorate,
-- ver ui/themes/base).
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Sides = require("core.sides")
local Theme = require("ui/theme")
local Screen = Device.screen

local SidePanel = {}

-- Contexto do gancho side_panel: triangulo "em pe" uw x uh (ponta no meio de cima).
-- p: painel de Sides.compute (index, seat, rotation, uw, uh).
function SidePanel.context(game, p, delta, starter, quip)
    local index, uw, uh = p.index, p.uw, p.uh
    local player = game.players[index]
    local status = game:status(index)
    local g = Sides.panel(uw, uh)
    local m = g.minimap
    local cells = {}
    for _, c in ipairs(Sides.minimap(index, m.w, m.h)) do
        cells[#cells + 1] = { index = c.index, x = m.x + c.x, y = m.y + c.y, w = c.w, h = c.h,
                              is_self = c.index == index, value = player.cmd[c.index] or 0 }
    end
    return {
        game = game, index = index, player = player, n = game.player_count,
        life = player.life, poison = player.poison, starting_life = game.starting_life,
        status = status, out = status ~= nil, label = I18n.player(index),
        delta = delta, starter = starter and true or false, rotation = p.rotation or 0, seat = p.seat, quip = quip,
        w = uw, h = uh, g = g, cells = cells,
    }
end

function SidePanel.render(game, p, delta, starter, quip)
    local bb = Blitbuffer.new(p.uw, p.uh, Screen.bb:getType())
    Theme.current():side_panel(bb, SidePanel.context(game, p, delta, starter, quip))
    return bb
end

-- Ja girado para a borda do jogador (p de Sides.compute). O chamador libera o buffer.
function SidePanel.render_oriented(game, p, delta, starter, quip)
    return Draw.orient(SidePanel.render(game, p, delta, starter, quip), p.rotation)
end

-- Diagonais da mesa e o botao de menu redondo no centro, por cima dos triangulos.
function SidePanel.decorate(bb, l, game)
    Theme.current():sides_decorate(bb, l, { game = game })
end

return SidePanel
