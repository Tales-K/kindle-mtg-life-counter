-- Frases para quem perdeu (vida em zero ou menos), sem KOReader.
-- A frase aparece depois de DELAY_S com a vida em zero (toque errado nao gasta frase); some na
-- hora em que a vida volta acima de zero e, se voltar a zero na mesma partida, aparece a mesma.
-- Todas tem a mesma chance; na mesma partida, dois jogadores nao recebem a mesma.
local Quips = { DELAY_S = 5 }

Quips.LINES = {
    "Dica: Mulligan existe por um motivo.",
    "Dica: ler a carta antes de jogar costuma ajudar.",
    "Dica: o adversário não vai se matar sozinho.",
    "Dica: tente não perder.",
    "Dica: tente não ser o Menezes.",
    "Dica: melhore.",
    "Dava tempo de ter concedido.",
    "E o que teria acontecido se tu tivesse mulligado?",
    "Não foi azar.",
    "O problema estava em quem segura as cartas.",
    "Talvez Magic não seja pra ti.",
    "Bota mais um Sol Ring no deck.",
    "Tu podia ter ficado em casa hoje.",
    "Calma, uma hora tu aprende.",
    "E se tu gastar mais R$ 200 em cartinhas?",
    "Acho que o teu negócio é Yu-Gi-Oh!",
    "Talvez Uno?",
    "Teu deck não merece ser copiado.",
    "Pelo menos os outros estão felizes.",
    "Não dá pra ganhar todas, mas aparentemente perder dá.",
    "Dica: ficar com mão de um terreno não é coragem.",
    "Dica: finge que foi de propósito.",
    "Teu deck fez o que pôde.",
    "Pelo menos teus sleeves são bonitos.",
    "Foi uma ótima partida. Pros outros.",
    "Relaxa, ninguém esperava outra coisa.",
    "Agora embaralha e pensa no que tu fez.",
    "O importante é participar. E tu participou pouco.",
    "Sorte no amor, né?",
    "Veio só passear, então?",
    "Era esse o deck bom?",
    "Pagou caro nesse deck?",
    "Na próxima, tenta com a outra mão.",
    "Ainda dá pra tentar vender as cartinhas.",
    "No fundo, tu sabia que ia dar nisso.",
    "Olhe pelo lado bom. Pelo menos acabou.",
    "Quem sabe vamos embora?",
}

Quips.__index = Quips

-- assigned: jogador -> indice da frase (fica na partida salva: game.quips);
-- rng(m): inteiro de 1 a m (math.random).
function Quips.new(assigned, rng)
    return setmetatable({ assigned = assigned, rng = rng, since = {} }, Quips)
end

function Quips:_pick(i)
    local used = {}
    for p, idx in pairs(self.assigned) do if p ~= i then used[idx] = true end end
    local free = {}
    for idx = 1, #Quips.LINES do if not used[idx] then free[#free + 1] = idx end end
    if #free == 0 then return self.rng(#Quips.LINES) end
    return free[self.rng(#free)]
end

-- Frase a mostrar para o jogador i com essa vida agora, ou nil. Segundo retorno: true quando a
-- frase acabou de ser sorteada (para salvar a partida).
function Quips:text(i, life, now)
    if life > 0 then
        self.since[i] = nil
        return nil
    end
    local since = self.since[i]
    if not since then
        self.since[i] = now
        since = now
    end
    if now - since < Quips.DELAY_S then return nil end
    local fresh = false
    local idx = self.assigned[i]
    if not Quips.LINES[idx] then
        idx = self:_pick(i)
        self.assigned[i] = idx
        fresh = true
    end
    return Quips.LINES[idx], fresh
end

-- Proximo instante em que uma frase em espera aparece (para redesenhar), ou nil.
function Quips:next_due(now)
    local soon
    for _, since in pairs(self.since) do
        local t = since + Quips.DELAY_S
        if t > now and (not soon or t < soon) then soon = t end
    end
    return soon
end

return Quips
