-- Tela inicial (so KOReader): cabecalho com o logo, linhas (core/menus Menus.start) e rodape com a
-- versao. Posicoes de core/start_layout (iguais em todos os temas); o tema atual pinta.
-- items: Menus.start(...); actions: id -> function(screen, x, y, rect); version: numero da versao.
local Debug = require("ui/debug")
local FullScreen = require("ui/screen")
local I18n = require("core.i18n")
local SL = require("core.start_layout")
local Theme = require("ui/theme")

local StartScreen = FullScreen:extend{ name = "lifecounter_start" }

function StartScreen:setup(w, h)
    local theme = Theme.current()
    local ids = {}
    self.by_id = {}
    for i, it in ipairs(self.items) do
        ids[i] = it.id
        self.by_id[it.id] = it
    end
    self.layout = SL.compute(ids, w, h, { header = theme.header_ratio, margin = theme.menu_margin })
end

function StartScreen:paint(bb)
    local t, l = Theme.current(), self.layout
    t:menu_background(bb, l.w, l.h, "start")
    t:start_header(bb, l.header, { version = self.version })
    for _, r in ipairs(l.rows) do
        local it = self.by_id[r.id]
        if it.kind == "language" then
            t:language(bb, r, I18n.lang())
        else
            t:menu_button(bb, r, it.text, { id = it.id, primary = it.primary, badge = it.badge })
        end
    end
    t:footer(bb, l.footer, I18n.t("footer", { version = self.version }))
end

function StartScreen:on_tap(x, y)
    local id = SL.hit(self.layout, x, y)
    Debug.event("start tap -> " .. tostring(id))
    local fn = id and self.actions[id]
    if not fn then return end
    for _, r in ipairs(self.layout.rows) do
        if r.id == id then return fn(self, x, y, r) end
    end
end

return StartScreen
