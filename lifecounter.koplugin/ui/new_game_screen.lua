-- Tela Nova partida (so KOReader): jogadores, vida inicial e mesa de 4 numa tela so.
-- Estado em core/new_game, posicoes em core/new_game_layout; o tema atual pinta.
-- players/seating: ultimos usados; on_start(count, life, seating) e on_back().
local Debug = require("ui/debug")
local FullScreen = require("ui/screen")
local I18n = require("core.i18n")
local NG = require("core.new_game")
local NGL = require("core.new_game_layout")
local Theme = require("ui/theme")

local NewGameScreen = FullScreen:extend{ name = "lifecounter_new_game" }

function NewGameScreen:setup(w, h)
    self.state = NG.new(self.players, self.seating)
    self.layout = NGL.compute(w, h, { buttons = Theme.current().new_game_buttons })
end

function NewGameScreen:paint(bb)
    local t, l, st = Theme.current(), self.layout, self.state
    t:menu_background(bb, l.w, l.h, "new_game")
    t:screen_title(bb, l.title, I18n.t("new_game_title"), "new_game")

    local s = l.sections.players
    t:section_title(bb, s.title, I18n.t("section_players"), { id = "players" })
    for _, o in ipairs(s.options) do t:player_count(bb, o, o.value, o.value == st.players) end

    s = l.sections.life
    t:section_title(bb, s.title, I18n.t("section_life"), { id = "life" })
    for _, o in ipairs(s.options) do
        t:life_option(bb, o, o.value, I18n.t(o.value == 20 and "life_duel" or "life_commander"), o.value == st.life)
    end

    s = l.sections.seating
    local on = NG.seating_enabled(st)
    t:section_title(bb, s.title, I18n.t("section_seating"),
        { id = "seating", disabled = not on, note = not on and I18n.t("seating_only4") or nil })
    for _, o in ipairs(s.options) do
        t:seating_option(bb, o, o.value, I18n.t("format_" .. o.value), o.value == st.seating, not on)
    end

    t:menu_button(bb, l.back, I18n.t("back"), { id = "back" })
    t:menu_button(bb, l.start, I18n.t("start"), { id = "start", primary = true })
end

function NewGameScreen:on_tap(x, y)
    local hit = NGL.hit(self.layout, x, y)
    local r = NG.tap(self.state, hit)
    local st = self.state
    Debug.event(string.format("new game tap -> %s (%d players, %d life, %s)", tostring(r), st.players, st.life, st.seating))
    if r == "changed" then
        self:refresh()
    elseif r == "back" then
        self.on_back()
    elseif r == "start" then
        self.on_start(NG.game_args(st))
    end
end

return NewGameScreen
