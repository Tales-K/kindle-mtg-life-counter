-- Correcao do travamento do KOReader no Kindle (koreader/koreader#16194, corrigido no KOReader em
-- #16567, que ainda nao saiu numa versao estavel): quando o prazo do descanso automatico passa e o
-- Kindle nao dorme (preventScreenSaver ligado, ou carregando com a bateria cheia), o plugin
-- AutoSuspend reagenda a propria checagem do t1 com atraso <= 0; o UIManager roda de novo a tarefa
-- sem nunca chegar a ler os toques, e o KOReader fica a 100% do processador ate ser reiniciado.
-- Aqui o metodo original continua rodando igual; so quando ele reagenda a propria checagem no
-- passado, o atraso vira o padrao do plugin (240 s), como na correcao oficial.
local Fix = {}

local UPVALUE = "default_kindle_t1_timeout_reset_seconds"

local function upvalue(fn, name)
    for i = 1, 60 do
        local n, v = debug.getupvalue(fn, i)
        if not n then return nil end
        if n == name then return v end
    end
end

-- cls: a classe AutoSuspend (metatable das instancias); uimanager: o UIManager; default_t1: o
-- atraso padrao (nil = ler do proprio metodo); note(texto): opcional, registra cada correcao.
-- Devolve "patched", "already", "absent" (sem o metodo: nao e Kindle) ou "unknown" (codigo diferente).
function Fix.apply(cls, uimanager, default_t1, note)
    if type(cls) ~= "table" then return "absent" end
    if rawget(cls, "_lifecounter_t1_fix") then return "already" end
    local orig = rawget(cls, "_schedule_kindle")
    if type(orig) ~= "function" then return "absent" end
    default_t1 = default_t1 or upvalue(orig, UPVALUE)
    if type(default_t1) ~= "number" or default_t1 <= 0 then return "unknown" end
    cls._schedule_kindle = function(self, ...)
        local real = uimanager.scheduleIn
        uimanager.scheduleIn = function(um, seconds, action, ...)
            if action == self.kindle_task and type(seconds) == "number" and seconds <= 0 then
                if note then pcall(note, string.format("AutoSuspend fix: t1 check was re-queued %.1fs in the past; waiting %ds instead", seconds, default_t1)) end
                seconds = default_t1
            end
            return real(um, seconds, action, ...)
        end
        local ok, err = pcall(orig, self, ...)
        uimanager.scheduleIn = real
        if not ok then error(err, 0) end
    end
    cls._lifecounter_t1_fix = true
    return "patched"
end

return Fix
