-- Tema atual (so KOReader). Cada tema e um modulo ui/themes/<id>.lua que herda de
-- ui/themes/base.lua e so troca o que muda (ganchos de desenho, fontes, imagens). A lista de ids,
-- o padrao e o arquivo de settings ficam em core/theme_pref.
-- Gancho de desenvolvimento: LIFECOUNTER_THEME=<id> forca um tema (sem gravar).
local Draw = require("ui/draw")
local I18n = require("core.i18n")
local Pref = require("core.theme_pref")

local Theme = {}

local loaded = {}
local current

-- Modulo do tema (carregado so quando pedido). Um tema que falha ao carregar vira o classico.
function Theme.get(id)
    if not Pref.valid(id) then id = Pref.DEFAULT end
    if loaded[id] then return loaded[id] end
    local ok, t = pcall(require, "ui/themes/" .. id)
    if not ok or type(t) ~= "table" then
        require("logger").warn("lifecounter: theme failed to load", id, t)
        t = require("ui/themes/classico")
    elseif id ~= "classico" then
        -- Erro num gancho na hora de pintar: avisa e pinta aquele pedaco como o classico.
        t = require("core.hook_guard").wrap(t, require("ui/themes/base"), function(name, err)
            require("logger").warn("lifecounter: theme hook failed", id, name, err)
            require("ui/debug").event(string.format("theme %s: %s failed: %s", id, name, tostring(err)))
        end)
    end
    loaded[id] = t
    return t
end

function Theme.set(id)
    current = Theme.get(id)
    Draw.use_fonts(current.fonts, current.caps)
    return current
end

function Theme.current()
    return current or Theme.set(Pref.DEFAULT)
end

function Theme.id()
    return Theme.current().id
end

-- Nome exibido (i18n: theme_<id>).
function Theme.name(id)
    return I18n.t("theme_" .. (id or Theme.id()))
end

-- Le a escolha gravada (ou a forcada por LIFECOUNTER_THEME) e a torna atual.
function Theme.load(fs, path)
    local forced = os.getenv("LIFECOUNTER_THEME")
    return Theme.set(Pref.valid(forced) and forced or Pref.load(fs, path))
end

function Theme.save(fs, path, id)
    if not Pref.valid(id) then return false end
    Pref.save(fs, path, id)
    Theme.set(id)
    return true
end

-- Pinta com as fontes de outro tema (previa na tela de temas): fn(theme) e depois volta.
function Theme.with(theme, fn)
    local pf, pc = Draw.use_fonts(theme.fonts, theme.caps)
    local ok, err = pcall(fn, theme)
    Draw.use_fonts(pf, pc)
    if not ok then error(err, 0) end
end

return Theme
