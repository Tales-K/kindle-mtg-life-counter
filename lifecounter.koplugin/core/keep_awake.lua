-- Mantem o Kindle acordado durante a partida enquanto houver uso: cada toque renova o prazo;
-- depois de `timeout` segundos sem toque, libera o descanso (para nao gastar bateria a toa).
-- `set(on)` registra a mudanca; `poke()` (opcional) adia o descanso por inatividade do sistema, como
-- um toque: e chamado ao ligar e a cada check enquanto ligado. Nao bloqueia o descanso (o botao e a
-- tampa continuam funcionando). Aqui so fica a regra de quando chamar.
local KeepAwake = {}
KeepAwake.__index = KeepAwake

function KeepAwake.new(o)
    return setmetatable({ timeout = o.timeout, set = o.set, poke = o.poke, on = false, deadline = nil }, KeepAwake)
end

function KeepAwake:touch(now)
    self.deadline = now + self.timeout
    if not self.on then
        self.on = true
        self.set(true)
        if self.poke then self.poke() end
    end
end

function KeepAwake:check(now)
    if self.on and self.deadline and now >= self.deadline then
        self.on = false
        self.set(false)
    elseif self.on and self.poke then
        self.poke()
    end
end

function KeepAwake:stop()
    if self.on then
        self.on = false
        self.set(false)
    end
end

return KeepAwake
