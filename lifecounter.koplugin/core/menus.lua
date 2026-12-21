-- Itens dos menus (texto + id) no idioma atual. O app liga cada id a uma acao.
-- "Sair" sai do KOReader inteiro e volta para a tela inicial do Kindle (o app abre pelo atalho
-- da biblioteca).
-- "Voltar ao menu principal" fecha a partida (sem apagar) e mostra a tela inicial.
local I18n = require("core.i18n")

local M = {}

local function item(id, key, kind)
    return { id = id, text = I18n.t(key), kind = kind }
end

-- Linhas da tela inicial (core/start_layout da a posicao de cada uma pelo id).
-- new_version: versao mais nova vista no servidor (core/update_notice), ou nil: vira o selo do
-- Atualizar. theme_name: nome do tema atual, no botao do Tema. Continuar e o botao principal.
function M.start(has_saved, new_version, theme_name)
    local items = {}
    if has_saved then
        local c = item("continue", "menu_continue")
        c.primary = true
        items[#items + 1] = c
    end
    items[#items + 1] = item("new", "menu_new")
    local upd = item("update", "menu_update")
    if new_version then upd.badge = I18n.t("update_badge", { version = new_version }) end
    items[#items + 1] = upd
    items[#items + 1] = { id = "theme", text = I18n.t("menu_theme", { name = theme_name or "" }) }
    -- Desenhado como duas bandeiras (pelo tema); o texto fica para leitores de tela e testes.
    items[#items + 1] = item("language", "menu_language", "language")
    items[#items + 1] = item("exit", "menu_exit")
    return items
end

function M.game()
    return {
        item("back", "menu_back"),
        item("who_starts", "menu_who_starts"),
        item("main_menu", "menu_main_menu"),
        item("new", "menu_new"),
        item("exit", "menu_exit"),
    }
end

-- Botao de idioma: metade esquerda e o ingles, metade direita o portugues.
function M.language_at(r, x)
    return x < r.x + math.floor(r.w / 2) and "en" or "pt"
end

return M
