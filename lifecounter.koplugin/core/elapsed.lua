-- Tempo da partida: texto discreto ("23min", "1h05") e quanto falta para ele mudar (o proximo
-- minuto cheio), para a tela atualizar so uma vez por minuto. Relogio de parede (os.time): conta
-- tambem o tempo com o Kindle em descanso no meio da partida.
local Elapsed = {}

function Elapsed.text(seconds)
    local m = math.floor(math.max(0, seconds) / 60)
    if m < 60 then return m .. "min" end
    return string.format("%dh%02d", math.floor(m / 60), m % 60)
end

function Elapsed.until_next(started_at, now)
    local s = now - started_at
    if s < 0 then return started_at - now + 60 end
    return 60 - s % 60
end

return Elapsed
