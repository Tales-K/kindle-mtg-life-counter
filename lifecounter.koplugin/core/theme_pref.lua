-- Tema escolhido (ids na ordem da tela de temas), guardado num arquivo de settings
-- (<settings>/lifecounter_theme). Sem arquivo, ou com um id desconhecido, fica o padrao.
local Pref = {}

Pref.IDS = { "classico", "fantastico", "moderno", "medieval", "magico", "enriquecido", "xilogravura" }
Pref.DEFAULT = "fantastico"

local VALID = {}
for _, id in ipairs(Pref.IDS) do VALID[id] = true end

function Pref.valid(id)
    return VALID[id] == true
end

function Pref.load(fs, path)
    local s = fs.read(path)
    local v = s and s:match("^%s*([%a_]+)")
    return VALID[v] and v or Pref.DEFAULT
end

function Pref.save(fs, path, id)
    if not VALID[id] then return false end
    return fs.write(path, id) == true
end

return Pref
