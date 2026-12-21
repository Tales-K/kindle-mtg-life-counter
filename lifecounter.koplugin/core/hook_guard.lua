-- Protege os ganchos de desenho de um tema: se um gancho que o tema reescreveu der erro na hora de
-- pintar, avisa (uma vez por gancho) e pinta com o do tema base no lugar, em vez de derrubar a
-- tela. Os ganchos que o tema herda do base nao sao tocados.
local Guard = {}

local SKIP = { extend = true }

-- t: tema (herda de base); base: tabela do tema base; on_error(nome, erro): chamado uma vez por gancho.
-- Devolve um tema que se comporta como t, com os ganchos protegidos.
function Guard.wrap(t, base, on_error)
    local g = setmetatable({}, { __index = t })
    local warned = {}
    for name, fallback in pairs(base) do
        local own = t[name]
        if type(fallback) == "function" and not SKIP[name] and type(own) == "function" and own ~= fallback then
            g[name] = function(self, ...)
                local r = { pcall(own, self, ...) }
                if r[1] then return unpack(r, 2, table.maxn(r)) end
                if not warned[name] then
                    warned[name] = true
                    if on_error then on_error(name, r[2]) end
                end
                return fallback(self, ...)
            end
        end
    end
    return g
end

return Guard
