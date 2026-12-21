-- Ultimo numero de jogadores usado (2 a 6), guardado num arquivo de settings
-- (<settings>/lifecounter_players); vira a selecao inicial da tela Nova partida. Sem arquivo, 4.
local Pref = {}

Pref.DEFAULT = 4
Pref.MIN, Pref.MAX = 2, 6

local function valid(n)
    return type(n) == "number" and n == math.floor(n) and n >= Pref.MIN and n <= Pref.MAX
end

function Pref.load(fs, path)
    local s = fs.read(path)
    local n = tonumber(s and s:match("^%s*(%d+)"))
    return valid(n) and n or Pref.DEFAULT
end

function Pref.save(fs, path, n)
    if not valid(n) then return false end
    return fs.write(path, tostring(n)) == true
end

return Pref
