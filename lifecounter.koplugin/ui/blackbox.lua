-- Caixa-preta do app (sempre ligada): registra em settings/lifecounter_trace.log o que o app e o
-- KOReader fazem, para descobrir depois por que o app trava (o Kindle e reiniciado pelo botao e o
-- KOReader nao grava nada sozinho). O registro:
--  - toques (gestos que chegam ao KOReader), telas abertas e fechadas, eventos de energia, tela de
--    descanso, eventos espalhados pelo KOReader, desenhos e eventos lentos;
--  - a cada minuto com o app aberto: processador, memoria, bateria, contadores e a pilha de telas;
--  - vigia de dentro: com o app aberto o JIT fica desligado e um gancho do debug roda a cada 1 milhao
--    de instrucoes; se o laco principal parou de rodar ha 10 s com o processador ocupado, grava onde
--    o codigo esta preso (traceback). Processador alto por 15 s: grava a fila de tarefas e uma amostra;
--  - vigia de fora (diag/watchdog.sh): se o laco principal ficar mudo com o processador ocupado
--    (travado dentro de codigo C, onde o gancho nao roda), grava o estado do processo pelo sistema.
-- Nada aqui muda o comportamento do app: os envoltorios so registram e chamam o original, e erros
-- do registro sao engolidos.
-- O main.lua esquece os modulos do plugin a cada abertura do app; esta caixa-preta e uma so por
-- processo (senao os envoltorios, o batimento e o vigia se duplicariam): fica guardada fora deles.
local KEEP = "lifecounter_blackbox_singleton"
if package.loaded[KEEP] then return package.loaded[KEEP] end

local DataStorage = require("datastorage")
local Device = require("device")
local UIManager = require("ui/uimanager")
local socket = require("socket")
local Trace = require("core.trace")

local Blackbox = {}

local BEAT_S, ALIVE_BEATS = 5, 12 -- batimento a cada 5 s; linha "alive" a cada minuto
local HOOK_COUNT = 1000000
local BEAT_FILE -- /tmp/lifecounter.<pid>/beat, numa pasta criada por este processo (ver beat_file)

-- Pasta propria (criada agora, conferida como pasta de verdade e nao atalho) para o batimento: um
-- arquivo de nome fixo em /tmp poderia ser trocado por um atalho para outro arquivo.
local function beat_file(p)
    local ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if not ok or not p then return nil end
    local dir = "/tmp/lifecounter." .. p
    lfs.mkdir(dir)
    local mine = lfs.symlinkattributes(dir)
    -- A pasta tem de ser deste usuario (outro poderia te-la criado antes, com o mesmo numero).
    local ok_uid, uid = pcall(function()
        local ffi = require("ffi")
        pcall(ffi.cdef, "unsigned int getuid(void);")
        return tonumber(ffi.C.getuid())
    end)
    if not mine or mine.mode ~= "directory" or (ok_uid and mine.uid ~= uid) then return nil end
    -- Apaga as pastas de sessoes anteriores (o processo dono ja nao existe), so as do mesmo usuario
    -- que este processo e so pastas de verdade (nunca segue atalho): uma por KOReader aberto.
    pcall(function()
        for name in lfs.dir("/tmp") do
            local old = name:match("^lifecounter%.(%d+)$")
            if old and tonumber(old) ~= p and not lfs.attributes("/proc/" .. old) then
                local d = "/tmp/" .. name
                local a = lfs.symlinkattributes(d)
                local b = lfs.symlinkattributes(d .. "/beat")
                if a and a.mode == "directory" and a.uid == mine.uid
                    and (not b or (b.mode == "file" and b.uid == mine.uid)) then
                    if b then os.remove(d .. "/beat") end
                    lfs.rmdir(d)
                end
            end
        end
    end)
    return dir .. "/beat"
end

local trace, stall, busy
local started, hook_on = false, false
local beats = 0
local last_sample, sample_at = nil, 0
local c = { inputs = 0, gestures = 0, repaints = 0, repaint_s = 0, repaint_max = 0, scheduled = 0 }

function Blackbox.path() return DataStorage:getSettingsDir() .. "/lifecounter_trace.log" end

function Blackbox.log(text)
    if not trace then return end
    pcall(trace.add, trace, text)
end

local function sync() if trace then pcall(trace.sync, trace) end end

local function name_of(w)
    if type(w) ~= "table" then return tostring(w) end
    local n = w.name or w.id
    if not n and type(w.text) == "string" then n = '"' .. w.text:sub(1, 40):gsub("\n", " ") .. '"' end
    return tostring(n or "?") .. (w.modal and "(modal)" or "")
end

local function stack_names()
    local out = {}
    for _, e in ipairs(UIManager._window_stack or {}) do out[#out + 1] = name_of(e.widget) end
    return table.concat(out, " < ")
end

local function app_on_screen()
    for _, e in ipairs(UIManager._window_stack or {}) do
        local n = e.widget and e.widget.name
        if type(n) == "string" and n:match("^lifecounter_") then return true end
    end
    return false
end

local function read_file(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function proc_kb(path, key)
    local s = read_file(path)
    local v = s and s:match(key .. ":%s*(%d+)")
    return v and tonumber(v)
end

local function battery()
    local ok, v = pcall(function() return Device:getPowerDevice():getCapacity() end)
    return ok and v or "?"
end

-- Onde cada tarefa agendada foi escrita e quando vence (acha uma tarefa que se reagenda sem parar).
local function task_queue()
    local out = {}
    local ok_t, time = pcall(require, "ui/time")
    local now = ok_t and time.now() or nil
    for i, t in ipairs(UIManager._task_queue or {}) do
        if i > 12 then out[#out + 1] = "..."; break end
        local where = "?"
        if type(t.action) == "function" then
            local info = debug.getinfo(t.action, "S")
            if info then where = (info.short_src or "?"):match("[^/]*/?[^/]*$") .. ":" .. tostring(info.linedefined) end
        end
        local due = ""
        if now and t.time then
            local ok, d = pcall(time.to_s, t.time - now)
            if ok and d then due = string.format(" in %.2fs", d) end
        end
        out[#out + 1] = where .. due
    end
    return #out > 0 and table.concat(out, ", ") or "(empty)"
end

local function counters_line()
    return string.format("in=%d ges=%d rep=%d/%.0fms(max %.0fms) sched=%d tasks=%d dirty=%s",
        c.inputs, c.gestures, c.repaints, c.repaint_s * 1000, c.repaint_max * 1000, c.scheduled,
        #(UIManager._task_queue or {}), tostring(UIManager._dirty and next(UIManager._dirty) ~= nil))
end

local function reset_counters()
    c.inputs, c.gestures, c.repaints, c.repaint_s, c.repaint_max, c.scheduled = 0, 0, 0, 0, 0, 0
end

-- Vigia de dentro: roda no meio do codigo que estiver executando.
local function hook()
    local now, cpu = socket.gettime(), os.clock()
    if now - sample_at > 3 then
        sample_at = now
        last_sample = debug.traceback("", 2)
    end
    if stall:check(now, cpu) then
        Blackbox.log(string.format("STALL: the main loop has not run for %.0fs while the CPU kept busy; stuck in:%s\nwindows: %s",
            stall:gap(now), debug.traceback("", 2), stack_names()))
        sync()
    end
end

local function set_hook(on)
    if on == hook_on then return end
    hook_on = on
    local ok_jit, jit = pcall(require, "jit")
    if on then
        stall:beat(socket.gettime(), os.clock())
        if ok_jit and jit then jit.off(); jit.flush() end
        debug.sethook(hook, "", HOOK_COUNT)
        Blackbox.log("app on screen: watchdog ON (JIT off)")
    else
        debug.sethook()
        if ok_jit and jit then jit.on() end
        Blackbox.log("app left the screen: watchdog OFF (JIT on) | windows: " .. stack_names())
    end
end

local function heartbeat()
    local ok, err = pcall(function()
        local now, cpu = socket.gettime(), os.clock()
        stall:beat(now, cpu)
        local f = BEAT_FILE and io.open(BEAT_FILE, "w")
        if f then f:write(tostring(os.time())); f:close() end
        local on_screen = app_on_screen()
        set_hook(on_screen)
        beats = beats + 1
        local pct = busy:sample(now, cpu)
        if pct and on_screen then
            Blackbox.log(string.format("HIGH CPU %.0f%% for %ds | %s\nwindows: %s\ntasks: %s\nlast sample:%s",
                pct, BEAT_S * busy.samples, counters_line(), stack_names(), task_queue(), tostring(last_sample)))
            sync()
        end
        if beats % ALIVE_BEATS == 0 and on_screen then
            local rss = proc_kb("/proc/self/status", "VmRSS")
            local avail = proc_kb("/proc/meminfo", "MemAvailable") or proc_kb("/proc/meminfo", "MemFree")
            Blackbox.log(string.format("alive cpu=%.0f%% lua=%.1fMB rss=%s avail=%s batt=%s%% | %s | windows: %s",
                busy.last_pct or 0, collectgarbage("count") / 1024,
                rss and string.format("%.1fMB", rss / 1024) or "?", avail and string.format("%.0fMB", avail / 1024) or "?",
                tostring(battery()), counters_line(), stack_names()))
            reset_counters()
            sync()
        end
    end)
    if not ok then Blackbox.log("blackbox heartbeat error: " .. tostring(err)) end
    UIManager:scheduleIn(BEAT_S, heartbeat)
end

-- Envolve um metodo: `before`/`after` so registram (protegidos) e o original roda igual (os metodos
-- envolvidos devolvem no maximo 4 valores). `after` recebe quanto o original demorou.
local function wrap4(obj, name, before, after)
    local orig = obj and obj[name]
    if type(orig) ~= "function" then return end
    obj[name] = function(...)
        local t0 = socket.gettime()
        if before then pcall(before, ...) end
        local a, b, cc, d = orig(...)
        if after then pcall(after, socket.gettime() - t0, ...) end
        return a, b, cc, d
    end
end

local function install_wrappers()
    -- Telas abertas/fechadas (do app e do KOReader, ex. tela de descanso, avisos).
    wrap4(UIManager, "show", function(_, w) Blackbox.log("show " .. name_of(w)) end)
    wrap4(UIManager, "close", function(_, w) Blackbox.log("close " .. name_of(w)) end)
    -- Toques: o gesto como o KOReader o recebe, antes de qualquer tela tratar; e quanto demorou.
    wrap4(UIManager, "sendEvent", nil, function(dt, _, ev)
        if type(ev) ~= "table" then return end
        if ev.handler == "onGesture" then
            local g = ev.args and ev.args[1]
            if g then
                c.gestures = c.gestures + 1
                if g.ges ~= "pan" then
                    Blackbox.log(string.format("input %s %s,%s (%.0fms) top=%s", tostring(g.ges),
                        tostring(g.pos and g.pos.x), tostring(g.pos and g.pos.y), dt * 1000, name_of((UIManager._window_stack[#UIManager._window_stack] or {}).widget)))
                end
            end
        elseif dt > 1 then
            Blackbox.log(string.format("SLOW event %s: %.1fs", tostring(ev.handler), dt))
        end
    end)
    local last_bc, last_bc_at = nil, 0
    wrap4(UIManager, "broadcastEvent", nil, function(dt, _, ev)
        if type(ev) ~= "table" then return end
        local now = socket.gettime()
        if ev.handler ~= last_bc or now - last_bc_at > 1 then
            Blackbox.log(string.format("broadcast %s (%.0fms)", tostring(ev.handler), dt * 1000))
        end
        last_bc, last_bc_at = ev.handler, now
    end)
    wrap4(UIManager, "handleInputEvent", function() c.inputs = c.inputs + 1 end)
    wrap4(UIManager, "scheduleIn", function() c.scheduled = c.scheduled + 1 end)
    wrap4(UIManager, "_repaint", nil, function(dt)
        if dt < 0.002 then return end -- nada para desenhar
        c.repaints = c.repaints + 1
        c.repaint_s = c.repaint_s + dt
        if dt > c.repaint_max then c.repaint_max = dt end
        if dt > 1 then Blackbox.log(string.format("SLOW repaint %.1fs | windows: %s", dt, stack_names())) end
    end)
    wrap4(UIManager, "quit", function() Blackbox.log("KOReader quit"); sync() end)
    wrap4(UIManager, "restartKOReader", function() Blackbox.log("KOReader restart"); sync() end)
    -- Energia (Kindle: o powerd avisa por estes metodos). Depois de acordar, o laco recomeca a contar.
    local function power(name)
        wrap4(Device, name, function(_, arg)
            Blackbox.log("power " .. name .. " " .. tostring(arg) .. " batt=" .. tostring(battery()) .. "%")
            stall:beat(socket.gettime(), os.clock())
            sync()
        end)
    end
    for _, n in ipairs{ "intoScreenSaver", "outofScreenSaver", "readyToSuspend", "wakeupFromSuspend", "onPowerEvent", "suspend", "resume", "usbPlugIn", "usbPlugOut" } do
        power(n)
    end
    local ok, Screensaver = pcall(require, "ui/screensaver")
    if ok and type(Screensaver) == "table" then
        wrap4(Screensaver, "show", function() Blackbox.log("screensaver show") end)
        wrap4(Screensaver, "close", function() Blackbox.log("screensaver close") end)
    end
end

local function pid()
    local ok, ffi = pcall(require, "ffi")
    if not ok then return nil end
    pcall(ffi.cdef, "int getpid(void);")
    local ok2, p = pcall(function() return ffi.C.getpid() end)
    return ok2 and tonumber(p) or nil
end

-- O que ficou no fim do arquivo: a sessao anterior terminou limpa ou foi interrompida?
local function previous_end()
    local f = io.open(Blackbox.path(), "rb")
    if not f then return "no previous log" end
    local size = f:seek("end")
    f:seek("set", math.max(0, size - 600))
    local tail = f:read("*a") or ""
    f:close()
    local last
    for line in tail:gmatch("[^\n]+") do if not line:match("^    ") then last = line end end
    if not last then return "previous log empty" end
    if last:match("KOReader quit") or last:match("KOReader restart") then return "previous session closed cleanly" end
    return "previous session did NOT close cleanly; its last line: " .. last
end

local function start_watchdog(plugin_dir, p)
    if not p or not BEAT_FILE then return Blackbox.log("outside watchdog not started (no pid or beat dir)") end
    local script = plugin_dir .. "/diag/watchdog.sh"
    if not io.open(script, "r") then return Blackbox.log("watchdog script missing") end
    os.execute(string.format("sh '%s' %d '%s' '%s' >/dev/null 2>&1 &", script, p, BEAT_FILE, Blackbox.path()))
    Blackbox.log("outside watchdog started for pid " .. p)
end

-- Uma vez por processo do KOReader (o app pode abrir e fechar varias vezes).
function Blackbox.start(plugin_dir, version)
    if started then return end
    started = true
    local ok, err = pcall(function()
        local ok_u, util = pcall(require, "ffi/util")
        trace = Trace.new{
            path = Blackbox.path(),
            clock = socket.gettime,
            sync_file = ok_u and util.fsyncOpenedFile and function(f) util.fsyncOpenedFile(f) end or nil,
        }
        local before = previous_end()
        local p = pid()
        BEAT_FILE = beat_file(p)
        trace:add(string.format("==== session start: app v%s, pid %s, KOReader %s, %s | %s",
            tostring(version), tostring(p), tostring(require("version"):getCurrentRevision()),
            tostring(Device.model), before))
        stall = Trace.Stall.new{ after_s = 10, every_s = 30 }
        busy = Trace.Busy.new{ threshold = 0.8, samples = 3, every_s = 60 }
        local orig_sample = busy.sample
        busy.sample = function(self, wall, cpu)
            local prev = self.points[#self.points]
            if prev and wall > prev[1] then self.last_pct = 100 * (cpu - prev[2]) / (wall - prev[1]) end
            return orig_sample(self, wall, cpu)
        end
        install_wrappers()
        if os.getenv("LIFECOUNTER_TRACE_NOHOOK") then set_hook = function() end end
        UIManager:scheduleIn(BEAT_S, heartbeat)
        if Device:isKindle() or os.getenv("LIFECOUNTER_TRACE_WATCHDOG") then start_watchdog(plugin_dir, p) end
        sync()
    end)
    if not ok then
        started = false
        pcall(function() io.stderr:write("lifecounter blackbox start failed: " .. tostring(err) .. "\n") end)
    end
end

package.loaded[KEEP] = Blackbox
return Blackbox
