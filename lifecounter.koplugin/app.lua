-- Entrada atualizavel do app: tela inicial, partida, menu e atualizacao.
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local NetworkMgr = require("ui/network/manager")
local UIManager = require("ui/uimanager")
local Debug = require("ui/debug")
local Fs = require("core.fs")
local I18n = require("core.i18n")
local Delta = require("core.delta")
local Game = require("core.game")
local KeepAwake = require("core.keep_awake")
local Tuning = require("core.tuning")
local socket = require("socket")
local Menus = require("core.menus")
local Messages = require("core.update_messages")
local RollbackNotice = require("core.rollback_notice")
local PlayersPref = require("core.players_pref")
local SeatingPref = require("core.seating_pref")
local Store = require("core.store")
local Theme = require("ui/theme")

local App = {}

local function info(text) UIManager:show(InfoMessage:new{ text = text }) end
local t = I18n.t

-- Idioma escolhido na tela inicial ("en"/"pt"); sem o arquivo, ingles.
local function lang_path() return DataStorage:getSettingsDir() .. "/lifecounter_lang" end
local function notice_path() return DataStorage:getSettingsDir() .. "/lifecounter_update" end
local UpdateNotice = require("core.update_notice")
-- Ultimo formato da mesa de 4 ("rows"/"sides") e ultimo numero de jogadores: a selecao inicial
-- da tela Nova partida.
local function seating_path() return DataStorage:getSettingsDir() .. "/lifecounter_seating" end
local function players_path() return DataStorage:getSettingsDir() .. "/lifecounter_players" end
-- Tema escolhido (core/theme_pref); sem o arquivo, o padrao.
local function theme_path() return DataStorage:getSettingsDir() .. "/lifecounter_theme" end

local function confirm(text, ok_text, ok_callback)
    UIManager:show(ConfirmBox:new{ text = text, ok_text = ok_text, cancel_text = t("cancel"), ok_callback = ok_callback })
end

-- Menu em tela cheia e modal (um ButtonDialog comum ficaria ESCONDIDO atras da tela de jogo, que e modal).
local function show_menu(title, items)
    local MenuScreen = require("ui/menu_screen")
    local w = MenuScreen:new{ title = title, items = items }
    UIManager:show(w, "ui")
    return w
end

-- Telas de menu do tema (inicial, Nova partida, temas): "full" se o tema pedir (areas pretas grandes).
local function show_screen(w)
    if Theme.current().menu_refresh == "full" then UIManager:show(w, "full") else UIManager:show(w, "ui") end
end

-- Junta os itens de core/menus (texto + id) com as acoes do app (callback, stay) pelo id.
local function with_actions(items, actions)
    local out = {}
    for i, it in ipairs(items) do
        local a = actions[it.id] or {}
        out[i] = { id = it.id, text = it.text, kind = it.kind, callback = a.callback, stay = a.stay, on_long_hold = a.on_long_hold }
    end
    return out
end

-- Com o debug ligado, o menu da partida ganha "Log de debug" (antes de Sair): as ultimas linhas
-- do arquivo em tela cheia, inclusive as de antes de um travamento.
local function with_debug(items)
    if not Debug.enabled then return items end
    table.insert(items, #items, { text = t("menu_debug_log"), callback = function()
        local LogScreen = require("ui/log_screen")
        UIManager:show(LogScreen:new{ lines = Debug.last_lines(40) }, "ui")
    end })
    return items
end

local function exit_koreader()
    UIManager:broadcastEvent(Event:new("Exit"))
end

local function version_of(plugin)
    local s = Fs.read(plugin.path .. "/version.txt")
    return tonumber(s and s:match("^%s*(%d+)")) or 0
end

local function load_saved(store)
    local t = store:load()
    if not t then return nil end
    return (Game.from_table(t))
end

local function demo_game(n, seating)
    -- LIFECOUNTER_DEMO_MINUTES=N: a partida de demonstracao comecou ha N minutos (tempo de partida).
    local ago = (tonumber(os.getenv("LIFECOUNTER_DEMO_MINUTES") or "") or 0) * 60
    local g = Game.new(n, 40, seating, os.time() - ago)
    local function set(i, f) if g.players[i] then f(g.players[i]) end end
    -- J1: dano de 2 oponentes (com 3+ jogadores) e veneno; J2 fora por 21 de J1; J6 fora por vida.
    set(1, function(p) p.life = 27; p.poison = 3; p.cmd[2] = 8; if g.players[3] then p.cmd[3] = 5 end end)
    set(2, function(p) p.cmd[1] = 21; p.life = 19 end)
    set(3, function(p) p.life = 13; p.cmd[1] = 14; p.cmd[2] = 6 end)
    set(4, function(p) p.life = 6; p.poison = 4 end)
    set(5, function(p) p.life = 100 end)
    set(6, function(p) p.life = -3 end)
    -- LIFECOUNTER_DEMO_QUIP=N: J4 tambem perde por vida, e quem perdeu por vida ja tem a frase N
    -- (as seguintes para os outros); aparece 5 s depois de abrir a mesa.
    local quip = tonumber(os.getenv("LIFECOUNTER_DEMO_QUIP") or "")
    if quip then
        -- LIFECOUNTER_DEMO_DEAD="1,4": quem mais perde por vida (padrao: J4).
        for d in (os.getenv("LIFECOUNTER_DEMO_DEAD") or "4"):gmatch("%d+") do
            set(tonumber(d), function(p) p.life = 0 end)
        end
        if n == 2 then set(2, function(p) p.life = 0; p.cmd = {} end) end
        local k = 0
        for i = 1, n do
            if g.players[i].life <= 0 then g.quips[i] = (quip + k - 1) % 37 + 1; k = k + 1 end
        end
    end
    return g
end

local show_start, show_board, show_new_game

-- Kindle acordado durante a partida: cada toque renova; KEEP_AWAKE_S sem toque deixa o descanso
-- por inatividade voltar. Nao trava o descanso (preventScreenSaver travava tambem o botao e a
-- tampa): a cada minuto so "cutuca" o relogio de inatividade do Kindle, como um toque na tela.
local function set_awake(on)
    Debug.event("keep-awake " .. (on and "ON" or "OFF"))
end
local app_plugin -- o plugin que abriu o app (para achar o AutoSuspend do KOReader)
local function autosuspend()
    local ui = app_plugin and app_plugin.ui
    if ui and ui.autosuspend then return ui.autosuspend end
    for _, mod in ipairs{ "apps/filemanager/filemanager", "apps/reader/readerui" } do
        local ok, M = pcall(require, mod)
        if ok and M and M.instance and M.instance.autosuspend then return M.instance.autosuspend end
    end
end
local function poke_awake()
    local Device = require("device")
    -- O descanso automatico do KOReader (15 min sem toque, por padrao) tambem espera a partida:
    -- conta como se alguem tivesse tocado.
    local as = autosuspend()
    if as and type(as.onInputEvent) == "function" then pcall(as.onInputEvent, as) end
    if Device:isKindle() then
        -- Em segundo plano, para o KOReader nunca ficar parado esperando o powerd.
        os.execute(Debug.lipc_command("-i com.lab126.powerd touchScreenSaverTimeout 1"))
    else
        Debug.event("idle reset skipped (not a Kindle)")
    end
end
-- Gancho so de desenvolvimento: LIFECOUNTER_KEEP_AWAKE_S encurta o modo acordado (emulador).
local keep = KeepAwake.new{ timeout = tonumber(os.getenv("LIFECOUNTER_KEEP_AWAKE_S") or "") or Tuning.KEEP_AWAKE_S,
                            set = set_awake, poke = poke_awake }
local KEEP_TICK_S = math.min(60, keep.timeout)
local current_board -- so a partida que esta na tela controla o "acordado"
local function keep_tick()
    keep:check(socket.gettime())
    if current_board then UIManager:scheduleIn(KEEP_TICK_S, keep_tick) end
end

-- Linha de estado da barra de debug: modo acordado e timers da partida.
Debug.status = function()
    local now = socket.gettime()
    local s = keep.on and keep.deadline and string.format("awake ON %ds left", math.max(0, math.floor(keep.deadline - now))) or "awake off"
    local b = current_board
    if b then
        if b.repeat_hold and b.repeat_hold.action ~= nil then s = s .. " | hold-repeat ON" end
        local e = b.deltas and b.deltas:next_expiry(now)
        if e then s = s .. string.format(" | delta %.1fs", e - now) end
        if b.rolling then s = s .. " | rolling" end
    end
    return s
end
local function activity() keep:touch(socket.gettime()) end

show_board = function(plugin, store, game)
    local Board = require("ui/board")
    local Field = require("ui/field")
    -- Imagens em cache so das telas em uso (o Kindle tem pouca memoria): as do menu saem aqui,
    -- as da partida ao fechar.
    require("ui/images").clear()
    UIManager:preventStandby()
    -- Numero de variacao ("-6" em cima da vida): o mesmo para a tela de jogo e o campo unico, assim o
    -- dano de comandante tambem mostra quanto a vida mudou ao voltar.
    local deltas = Delta.new(Tuning.DELTA_S)
    local board
    local function close_board()
        Debug.event("board closed")
        UIManager:close(board, "ui")
        if current_board == board then
            current_board = nil
            UIManager:unschedule(keep_tick)
            keep:stop()
        end
        UIManager:allowStandby()
        require("ui/images").clear()
        UIManager:setDirty("all", "full")
    end
    board = Board:new{
        game = game, store = store, deltas = deltas, on_activity = activity,
        on_menu = function()
            show_menu(t("game_menu_title"), with_debug(with_actions(Menus.game(), {
                back = {},
                -- Sorteio de quem comeca: o menu fecha e o sorteio roda na tela de jogo.
                who_starts = { callback = function()
                    UIManager:scheduleIn(0.4, function() board:roll_starter() end)
                end },
                -- Fecha a partida (fica salva) e volta para a tela inicial; o close_board para o modo acordado.
                main_menu = { stay = true, callback = function(menu)
                    show_start(plugin, store)
                    close_board()
                    menu:close()
                end,
                -- Escondido: segurar 5 s liga/desliga o modo debug (barra no pe da tela + arquivo).
                on_long_hold = function(menu)
                    Debug.set_enabled(not Debug.enabled)
                    UIManager:show(InfoMessage:new{ text = t(Debug.enabled and "debug_on" or "debug_off"), timeout = 2 })
                    local r = Debug.bar_rect(menu.dimen.w, menu.dimen.h)
                    UIManager:setDirty(menu, function() return "ui", require("ui/geometry"):new(r) end)
                end },
                -- Nova partida por cima do menu: Voltar volta ao menu; Comecar fecha esta partida e o menu.
                new = { stay = true, callback = function(menu)
                    show_new_game(plugin, store, function()
                        close_board()
                        menu:close()
                    end)
                end },
                exit = { callback = function()
                    close_board()
                    exit_koreader()
                end },
            })))
        end,
        -- Toque num quadradinho de oponente ou na gota: campo unico virado para o dono do painel.
        on_open = function(owner, rotation, field)
            Debug.event(string.format("field open P%d %s%s", owner, field.kind, field.source and (" from P" .. field.source) or ""))
            local view
            view = Field:new{
                game = game, store = store, owner = owner, field = field, rotation = rotation,
                deltas = deltas, on_activity = activity,
                on_close = function() Debug.event("field closed"); UIManager:close(view, "ui"); board:rearm() end,
            }
            UIManager:show(view, "ui")
        end,
    }
    UIManager:show(board, "full")
    current_board = board
    activity()
    UIManager:unschedule(keep_tick)
    UIManager:scheduleIn(KEEP_TICK_S, keep_tick)
    Debug.event(string.format("board shown (%d players%s)", game.player_count, game.seating and ", " .. game.seating or ""))
    return board
end

-- Tela Nova partida. leave(): fecha quem abriu (tela inicial ou partida + menu) depois que a
-- partida nova ja esta na tela. A partida salva so e trocada no Comecar (Voltar nao perde nada).
show_new_game = function(plugin, store, leave)
    local NewGameScreen = require("ui/new_game_screen")
    local screen
    screen = NewGameScreen:new{
        players = PlayersPref.load(Fs, players_path()),
        seating = SeatingPref.load(Fs, seating_path()),
        on_back = function() screen:close() end,
        on_start = function(count, life, seating)
            PlayersPref.save(Fs, players_path(), count)
            if count == 4 then SeatingPref.save(Fs, seating_path(), seating == "sides" and "sides" or "rows") end
            local game = Game.new(count, life, seating)
            store:save(game:to_table())
            show_board(plugin, store, game)
            if leave then leave() end
            screen:close()
        end,
    }
    show_screen(screen)
    return screen
end

-- Tela de temas por cima da tela inicial: tocar num tema grava e reabre a tela inicial nele.
local function show_themes(plugin, store, start)
    local ThemeScreen = require("ui/theme_screen")
    local screen
    screen = ThemeScreen:new{
        -- As previas dos outros temas nao ficam na memoria.
        on_back = function() screen:close(); require("ui/images").clear() end,
        on_pick = function(id)
            Theme.save(Fs, theme_path(), id)
            require("ui/images").clear()
            show_start(plugin, store)
            if start then start:close() end
            screen:close()
        end,
    }
    show_screen(screen)
    return screen
end

local function load_config(plugin)
    local f = loadfile(plugin.path .. "/config.lua")
    if not f then return nil end
    setfenv(f, {})
    local ok, cfg = pcall(f)
    if not ok or type(cfg) ~= "table" or type(cfg.url) ~= "string" or type(cfg.token) ~= "string" then return nil end
    return cfg
end

local function update(plugin)
    local cfg = load_config(plugin)
    if not cfg then return info(Messages.describe("no config")) end
    local Net = require("core.net")
    local Updater = require("core.updater")
    local updater = Updater.new{
        base_url = cfg.url, token = cfg.token, plugin_dir = plugin.path,
        backup_dir = DataStorage:getDataDir() .. "/lifecounter_backup",
        staging_dir = DataStorage:getDataDir() .. "/lifecounter_staging",
        fs = Fs, sha256 = require("ffi/sha2").sha256,
        json_decode = Net.json_decode, http_get = Net.http_get,
    }
    NetworkMgr:runWhenOnline(function()
        local r = updater:check()
        UpdateNotice.record(Fs, notice_path(), r)
        if r.state == "error" then return info(Messages.describe(r.err)) end
        if r.state == "up_to_date" then return info(t("update_up_to_date", { version = r.version })) end
        confirm(t("update_available", { version = r.version }), t("update_install"), function()
            local ok, err = updater:install(r.manifest)
            if not ok then
                -- Falha ja avisada aqui; um backup igual a versao atual nao deve virar aviso de rollback depois.
                RollbackNotice.take(Fs, plugin.path, DataStorage:getDataDir() .. "/lifecounter_backup")
                return info(Messages.describe(err))
            end
            info(t("update_done", { version = r.version }))
            UIManager:forceRePaint()
            UIManager:scheduleIn(3, function() UIManager:restartKOReader() end)
        end)
    end)
end

local start_menu, start_notice -- a tela inicial na tela agora e a versao que o botao dela anuncia

-- Ao abrir o app, com o Wi-Fi ja conectado (sem ligar nem pedir nada), pergunta ao servidor se ha
-- versao nova num processo separado (a tela nao espera a internet) e grava o resultado
-- (core/update_notice); se a tela inicial ainda estiver aberta, ela e redesenhada com o aviso.
local function check_in_background(plugin, store)
    local cfg = load_config(plugin)
    if not cfg or not NetworkMgr:isConnected() then return end
    local ok_ffi, ffiutil = pcall(require, "ffi/util")
    if not ok_ffi or not ffiutil.runInSubProcess then return end
    local pid = ffiutil.runInSubProcess(function()
        local Net = require("core.net")
        local updater = require("core.updater").new{
            base_url = cfg.url, token = cfg.token, plugin_dir = plugin.path, fs = Fs,
            json_decode = Net.json_decode, http_get = Net.http_get,
        }
        UpdateNotice.record(Fs, notice_path(), updater:check())
    end)
    if not pid then return end
    local started = os.time()
    local function poll()
        if not ffiutil.isSubProcessDone(pid) then
            if os.time() - started > 60 then ffiutil.terminateSubProcess(pid); return end
            return UIManager:scheduleIn(1, poll)
        end
        local pending = UpdateNotice.pending(Fs, notice_path(), tonumber(version_of(plugin)) or 0)
        Debug.event("update check (background): " .. (pending and ("v" .. pending .. " available") or "nothing new"))
        local top = UIManager._window_stack[#UIManager._window_stack]
        if pending ~= start_notice and start_menu and top and top.widget == start_menu then
            local old = start_menu
            show_start(plugin, store)
            old:close()
        end
    end
    UIManager:scheduleIn(1, poll)
end

show_start = function(plugin, store)
    local saved = load_saved(store)
    start_notice = UpdateNotice.pending(Fs, notice_path(), tonumber(version_of(plugin)) or 0)
    local StartScreen = require("ui/start_screen")
    local screen
    screen = StartScreen:new{
        version = version_of(plugin),
        items = Menus.start(saved ~= nil, start_notice, Theme.name()),
        actions = {
            continue = function()
                show_board(plugin, store, saved)
                screen:close()
            end,
            new = function() show_new_game(plugin, store, function() screen:close() end) end,
            update = function() update(plugin) end,
            theme = function() show_themes(plugin, store, screen) end,
            -- Toque numa bandeira escolhe aquele idioma, grava e redesenha a tela inicial na hora.
            language = function(_, x, _, rect)
                local lang = Menus.language_at(rect, x)
                if lang == I18n.lang() then return end
                I18n.save(Fs, lang_path(), lang)
                show_start(plugin, store)
                screen:close()
            end,
            exit = exit_koreader,
        },
    }
    show_screen(screen)
    start_menu = screen
    return screen
end

local function run_sim()
    -- Gancho so de desenvolvimento: LIFECOUNTER_SIM_TAPS="x:y:segundos,x:y:segundos" simula toques na tela.
    local sim = os.getenv("LIFECOUNTER_SIM_TAPS")
    if not sim then return end
    local Geom = require("ui/geometry")
    -- Cada toque "x:y:segundos[:tipo]", tipo tap (padrao) | hold | hold_release.
    for entry in sim:gmatch("[^,]+") do
        local x, y, delay, kind = entry:match("^(%d+):(%d+):([%d%.]+):?([%a_]*)$")
        if not x then break end
        UIManager:scheduleIn(tonumber(delay), function()
            UIManager:sendEvent(Event:new("Gesture", {
                ges = kind ~= "" and kind or "tap", pos = Geom:new{ x = tonumber(x), y = tonumber(y), w = 0, h = 0 }, time = 0,
            }))
        end)
    end
end

-- Gancho so de desenvolvimento: LIFECOUNTER_SIM_EVENTS="ss_in:5,ss_out:9,suspend:12,resume:15"
-- imita no emulador a tela de descanso do KOReader (IntoSS/OutOfSS do Kindle) e os eventos de energia.
local function run_sim_events()
    local sim = os.getenv("LIFECOUNTER_SIM_EVENTS")
    if not sim then return end
    for name, delay in sim:gmatch("([%a_]+):([%d%.]+)") do
        UIManager:scheduleIn(tonumber(delay), function()
            local Screensaver = require("ui/screensaver")
            if name == "ss_in" then
                Debug.pause("sim IntoScreenSaver")
                Screensaver:setup()
                Screensaver:show()
            elseif name == "ss_out" or name == "ss_out_tap" then
                -- ss_out_tap: como com "Ate um toque" (o padrao quando a opcao nunca foi mexida).
                local old = G_reader_settings:readSetting("screensaver_delay")
                if name == "ss_out_tap" then G_reader_settings:saveSetting("screensaver_delay", "tap") end
                Screensaver:close()
                G_reader_settings:saveSetting("screensaver_delay", old)
                Debug.resume("sim OutOfScreenSaver")
            elseif name == "stack" then
                local names = {}
                for _, w in ipairs(UIManager._window_stack) do
                    names[#names + 1] = tostring(w.widget.name or "?") .. (w.widget.modal and "(m)" or "") .. (w.widget.covers_fullscreen and "(f)" or "")
                end
                Debug.event("stack: " .. table.concat(names, " < ") .. " ignore_touch=" .. tostring(UIManager._input_gestures_disabled))
            elseif name == "ssprobe" then
                local w = Screensaver.screensaver_widget
                local d = w and w.main_frame and w.main_frame.dimen
                Debug.event("ssprobe widget=" .. tostring(w ~= nil) .. " dimen=" .. (d and (d.x .. "," .. d.y .. "," .. d.w .. "x" .. d.h) or "nil")
                    .. " ges=" .. tostring(w and w.ges_events and w.ges_events.Tap ~= nil))
                if w then
                    local Geom = require("ui/geometry")
                    local ok, r = pcall(function()
                        return w:handleEvent(Event:new("Gesture", { ges = "tap", pos = Geom:new{ x = 300, y = 720, w = 0, h = 0 }, time = 0 }))
                    end)
                    Debug.event("ssprobe handled=" .. tostring(ok) .. "/" .. tostring(r))
                end
            elseif name == "spin" then
                -- Imita um travamento: laco preso por 25 s (a caixa-preta deve gravar onde).
                local t0 = os.clock()
                local x = 0
                local spin_s = tonumber(os.getenv("LIFECOUNTER_SIM_SPIN_S") or "") or 25
                while os.clock() - t0 < spin_s do x = x + 1 end
            elseif name == "taskspin" then
                -- Imita uma tarefa que se reagenda sem parar por 25 s (processador alto, laco vivo).
                local t0 = os.clock()
                local function again()
                    if os.clock() - t0 < 25 then UIManager:nextTick(again) end
                end
                again()
            elseif name == "suspend" then
                UIManager:broadcastEvent(Event:new("Suspend"))
            elseif name == "resume" then
                UIManager:broadcastEvent(Event:new("Resume"))
            end
        end)
    end
end

function App.open(plugin)
    local Blackbox = require("ui/blackbox")
    Blackbox.start(plugin.path, version_of(plugin))
    Blackbox.log("app open (v" .. tostring(version_of(plugin)) .. ")")
    app_plugin = plugin
    -- Corrige o travamento do AutoSuspend do KOReader no Kindle (core/autosuspend_fix).
    local as = autosuspend()
    local fixed = as and require("core.autosuspend_fix").apply(getmetatable(as), UIManager, nil, Blackbox.log) or "no AutoSuspend"
    Blackbox.log("AutoSuspend t1 fix: " .. fixed)
    Debug.setup()
    -- Versoes ate a v24 travavam o descanso com preventScreenSaver 1; se uma delas foi fechada a
    -- forca nesse estado, o Kindle continua sem dormir pelo botao e pela tampa. Destrava uma vez.
    if require("device"):isKindle() then
        os.execute(Debug.lipc_command("com.lab126.powerd preventScreenSaver 0"))
    end
    run_sim_events()
    local store = Store.new(DataStorage:getSettingsDir() .. "/lifecounter_state.lua")
    require("ui/draw").set_plugin_dir(plugin.path)
    -- Gancho so de desenvolvimento: LIFECOUNTER_THEME=<id> forca o tema (sem gravar).
    Theme.load(Fs, theme_path())
    I18n.load(Fs, lang_path())
    -- Gancho so de desenvolvimento: LIFECOUNTER_LANG=en|pt forca o idioma (sem gravar).
    if os.getenv("LIFECOUNTER_LANG") then I18n.set(os.getenv("LIFECOUNTER_LANG")) end

    -- Ganchos so de desenvolvimento (emulador).
    local demo = tonumber(os.getenv("LIFECOUNTER_DEMO") or "")
    if demo then
        -- "sides" (com LIFECOUNTER_DEMO=4) ou "rows"; a partida guarda nil para as duas fileiras.
        local seating = os.getenv("LIFECOUNTER_DEMO_SEATING")
        if seating ~= "sides" then seating = nil end
        local board = show_board(plugin, store, demo_game(demo, seating))
        -- "dono:oponente[:toques]" ou "dono:v[:toques]": toca no quadradinho do oponente (ou na gota)
        -- no painel do dono, como um jogador faria, e depois simula os toques no campo unico:
        -- "+"/"-" tocar, "H"/"h" segurar em +/-, "o" OK. Padrao: "++H".
        local owner, what, script = (os.getenv("LIFECOUNTER_DEMO_COMMANDER") or ""):match("^(%d+):(%w+):?([%+%-Hho]*)$")
        owner = tonumber(owner)
        local panel
        for _, q in ipairs(board.layout.panels) do if q.index == owner then panel = q end end
        if panel and not seating then
            local Geom = require("ui/geometry")
            local Layout = require("core.layout")
            local View = require("core.field_view")
            local function send(kind, rect, rotation, lx, ly, delay)
                local x, y = rect.x + math.floor(lx), rect.y + math.floor(ly)
                if rotation == 180 then x, y = rect.x + rect.w - 1 - math.floor(lx), rect.y + rect.h - 1 - math.floor(ly) end
                UIManager:scheduleIn(delay, function()
                    UIManager:sendEvent(Event:new("Gesture", { ges = kind, pos = Geom:new{ x = x, y = y, w = 0, h = 0 }, time = 0 }))
                end)
            end
            local g = Layout.panel(panel.w, panel.h, demo)
            local lx, ly = g.icon.cx, g.icon.cy
            local m = g.minimap
            for _, c in ipairs(Layout.minimap(demo, panel.rotation, m.w, m.h)) do
                if c.index == tonumber(what) then lx, ly = m.x + c.x + c.w / 2, m.y + c.y + c.h / 2 end
            end
            send("tap", panel, panel.rotation, lx, ly, 1)
            local screen = board.dimen
            local fl = View.layout(screen.w, screen.h, panel.rotation)
            local t = 2
            for ch in (script ~= "" and script or "++H"):gmatch(".") do
                local zone = (ch == "+" or ch == "H") and "plus" or (ch == "-" or ch == "h") and "minus" or "ok"
                local r = fl.zones[zone]
                send((ch == "H" or ch == "h") and "hold" or "tap", screen, panel.rotation, r.x + r.w / 2, r.y + r.h / 2, t)
                t = t + 0.7
            end
        end
        run_sim()
        return
    end

    show_start(plugin, store)
    -- Gancho so de desenvolvimento: LIFECOUNTER_SCREEN=new_game|themes abre essa tela por cima da inicial.
    local screen = os.getenv("LIFECOUNTER_SCREEN")
    if screen == "new_game" then
        show_new_game(plugin, store, function() if start_menu then start_menu:close() end end)
    elseif screen == "themes" then
        show_themes(plugin, store, start_menu)
    end
    check_in_background(plugin, store)
    -- Depois de um rollback automatico (versao nova nao abriu), avisa uma vez, por cima do menu.
    if RollbackNotice.take(Fs, plugin.path, DataStorage:getDataDir() .. "/lifecounter_backup") then
        info(t("rollback_notice", { version = version_of(plugin) }))
    end
    -- Atalho "SAMV MTG Life Counter" na biblioteca do Kindle (scriptlet do Universal Hotfix), uma vez.
    local Device = require("device")
    if Device:isKindle() then
        local ok, result = pcall(require("core.shortcut").install, Fs, plugin.path .. "/shortcut/contador-mtg.sh",
            "/mnt/us/documents", DataStorage:getSettingsDir() .. "/lifecounter_shortcut")
        if ok and result == "installed" then
            info(t("shortcut_installed"))
        end
    end
    run_sim()
end

return App
