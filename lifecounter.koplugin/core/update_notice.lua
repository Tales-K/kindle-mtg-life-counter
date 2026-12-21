-- Aviso de versao nova: a ultima versao vista no servidor fica num arquivo, para o botao
-- "Atualizar" avisar mesmo depois, sem internet. Parte pura (fs injetado: read/write).
local Notice = {}

-- Guarda o resultado de Updater:check(): "available" grava a versao, "up_to_date" apaga o aviso,
-- erro (sem internet, servidor fora) mantem o que ja estava.
function Notice.record(fs, path, result)
    if type(result) ~= "table" then return end
    if result.state == "available" and type(result.version) == "number" then
        fs.write(path, tostring(result.version))
    elseif result.state == "up_to_date" then
        fs.write(path, "")
    end
end

-- A versao a anunciar, ou nil se nao ha nada mais novo que a instalada.
function Notice.pending(fs, path, current)
    local v = tonumber((fs.read(path) or ""):match("^%s*(%d+)%s*$"))
    if v and v > (current or 0) then return v end
    return nil
end

return Notice
