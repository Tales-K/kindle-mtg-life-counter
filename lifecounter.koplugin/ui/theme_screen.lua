-- Tela de temas (so KOReader): um botao por tema, cada um pintado pelo proprio tema (com as
-- fontes dele) como previa, e Voltar. Posicoes de core/theme_layout.
-- on_pick(id): tema tocado; on_back(): Voltar.
local Debug = require("ui/debug")
local FullScreen = require("ui/screen")
local I18n = require("core.i18n")
local Pref = require("core.theme_pref")
local TL = require("core.theme_layout")
local Theme = require("ui/theme")

local ThemeScreen = FullScreen:extend{ name = "lifecounter_themes" }

function ThemeScreen:setup(w, h)
    self.layout = TL.compute(#Pref.IDS, w, h)
end

function ThemeScreen:paint(bb)
    local t, l = Theme.current(), self.layout
    t:menu_background(bb, l.w, l.h, "themes")
    t:screen_title(bb, l.title, I18n.t("themes_title"), "themes")
    for i, id in ipairs(Pref.IDS) do
        local th = Theme.get(id)
        Theme.with(th, function() th:theme_option(bb, l.options[i], Theme.name(id), id == t.id) end)
    end
    t:menu_button(bb, l.back, I18n.t("back"), { id = "back" })
end

function ThemeScreen:on_tap(x, y)
    local hit = TL.hit(self.layout, x, y)
    if not hit then return end
    if hit.id == "back" then
        Debug.event("themes: back")
        return self.on_back()
    end
    local id = Pref.IDS[hit.index]
    Debug.event("themes: pick " .. id)
    self.on_pick(id)
end

return ThemeScreen
