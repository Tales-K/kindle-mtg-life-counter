local H = require("helper")
local I18n = require("core.i18n")
local Menus = require("core.menus")

local function labels(items)
    local out = {}
    for i, it in ipairs(items) do out[i] = it.text end
    return out
end

local function ids(items)
    local out = {}
    for i, it in ipairs(items) do out[i] = it.id end
    return out
end

H.test("start menu ids are stable: continue, new, update, theme, language, exit", function()
    for _, lang in ipairs({ "en", "pt" }) do
        I18n.set(lang)
        H.eq(ids(Menus.start(true)), { "continue", "new", "update", "theme", "language", "exit" })
        H.eq(ids(Menus.start(false)), { "new", "update", "theme", "language", "exit" })
    end
    I18n.set("en")
end)

H.test("start menu in English: Exit leaves KOReader, the theme button names the current theme", function()
    I18n.set("en")
    H.eq(labels(Menus.start(true, nil, "Fantasy")),
        { "Continue game", "New game", "Update", "Theme: Fantasy", "English / Português", "Exit" })
end)

H.test("start menu in Portuguese", function()
    I18n.set("pt")
    H.eq(labels(Menus.start(true, nil, "Clássico")),
        { "Continuar partida", "Nova partida", "Atualizar", "Tema: Clássico", "English / Português", "Sair" })
    I18n.set("en")
end)

H.test("start menu: Continue is the primary button; the language item is drawn as flags", function()
    I18n.set("en")
    local items = Menus.start(true)
    H.eq(items[1].primary, true)
    H.eq(items[2].primary, nil)
    H.eq(items[5].id, "language")
    H.eq(items[5].kind, "language")
end)

H.test("game menu ids are stable: back, who_starts, main_menu, new, exit", function()
    for _, lang in ipairs({ "en", "pt" }) do
        I18n.set(lang)
        H.eq(ids(Menus.game()), { "back", "who_starts", "main_menu", "new", "exit" })
    end
    I18n.set("en")
end)

H.test("game menu in English", function()
    I18n.set("en")
    H.eq(labels(Menus.game()), { "Back to game", "Who starts?", "Back to main menu", "New game", "Exit" })
end)

H.test("game menu in Portuguese", function()
    I18n.set("pt")
    H.eq(labels(Menus.game()), { "Voltar ao jogo", "Quem começa?", "Voltar ao menu principal", "Nova partida", "Sair" })
    I18n.set("en")
end)

H.test("language half: left half is English, right half is Portuguese", function()
    local r = { x = 100, y = 50, w = 800, h = 120 }
    H.eq(Menus.language_at(r, 100), "en")
    H.eq(Menus.language_at(r, 499), "en")
    H.eq(Menus.language_at(r, 500), "pt")
    H.eq(Menus.language_at(r, 899), "pt")
end)

H.test("start menu: a newer version seen online becomes a badge on Update, in both languages", function()
    I18n.set("en")
    local upd = Menus.start(false, 28)[2]
    H.eq({ upd.id, upd.text, upd.badge }, { "update", "Update", "v28 available" })
    H.eq(Menus.start(false, nil)[2].badge, nil)
    I18n.set("pt")
    upd = Menus.start(true, 28)[3]
    H.eq({ upd.text, upd.badge }, { "Atualizar", "v28 disponível" })
    I18n.set("en")
end)
