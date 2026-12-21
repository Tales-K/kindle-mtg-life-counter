-- Estado da tela Nova partida (uma tela so: jogadores, vida inicial e mesa de 4). Parte pura.
-- A vida comeca sempre em 40; jogadores e mesa comecam no ultimo usado. A mesa so vale (e so
-- responde ao toque) com 4 jogadores.
local NG = {}

NG.PLAYERS = { 2, 3, 4, 5, 6 }
NG.LIVES = { 20, 40 }
NG.SEATINGS = { "rows", "sides" }
NG.DEFAULT_LIFE = 40

local function member(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

-- players: ultimo numero usado (2..6, senao 4); seating: ultimo formato ("rows"/"sides").
function NG.new(players, seating)
    return {
        players = member(NG.PLAYERS, players) and players or 4,
        life = NG.DEFAULT_LIFE,
        seating = member(NG.SEATINGS, seating) and seating or "rows",
    }
end

function NG.seating_enabled(state)
    return state.players == 4
end

-- Aplica um toque (resultado de core/new_game_layout.hit). Devolve "changed" (redesenhar),
-- "back", "start" ou nil (nada a fazer: fora das opcoes, opcao ja marcada, mesa desativada).
function NG.tap(state, hit)
    if not hit then return nil end
    if hit.id == "back" or hit.id == "start" then return hit.id end
    local s, v = hit.section, hit.value
    if s == "players" and member(NG.PLAYERS, v) then
        if state.players == v then return nil end
        state.players = v
        return "changed"
    elseif s == "life" and member(NG.LIVES, v) then
        if state.life == v then return nil end
        state.life = v
        return "changed"
    elseif s == "seating" and member(NG.SEATINGS, v) then
        if not NG.seating_enabled(state) or state.seating == v then return nil end
        state.seating = v
        return "changed"
    end
    return nil
end

-- Argumentos de Game.new: quantidade, vida e seating (nil = duas fileiras; "sides" so com 4).
function NG.game_args(state)
    local seating = (state.players == 4 and state.seating == "sides") and "sides" or nil
    return state.players, state.life, seating
end

return NG
