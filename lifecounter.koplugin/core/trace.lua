-- Registrador permanente (caixa-preta) para investigar travamentos: sempre ligado, independente
-- do modo debug. Cada linha vai na hora para o arquivo (abre, acrescenta, fecha: o que foi escrito
-- sobrevive ao KOReader morto e ao Kindle reiniciado pelo botao); sync() forca a gravacao no
-- cartao. Arquivo cheio vira .1 (so o anterior fica) e um novo comeca.
-- Tambem a logica dos vigias (testavel): Stall (o laco principal parou de rodar com o processador
-- ocupado) e Busy (processador alto por varias amostras seguidas).
local Trace = {}
Trace.__index = Trace

function Trace.new(o)
    return setmetatable({
        path = o.path, max_bytes = o.max_bytes or 512 * 1024,
        clock = o.clock or os.time,
        fmt = o.fmt or function(t) return os.date("%m-%d %H:%M:%S", math.floor(t)) end,
        sync_file = o.sync_file, -- function(f): grava no cartao (KOReader: ffi/util fsyncOpenedFile)
        size = nil,
    }, Trace)
end

local function file_size(path)
    local f = io.open(path, "rb")
    if not f then return 0 end
    local n = f:seek("end")
    f:close()
    return n or 0
end

function Trace:add(text)
    local stamp = self.fmt(self.clock())
    local line = stamp .. " " .. tostring(text):gsub("\n", "\n    ")
    if self.size == nil then self.size = file_size(self.path) end
    if self.size > self.max_bytes then
        os.remove(self.path .. ".1")
        os.rename(self.path, self.path .. ".1")
        self.size = 0
    end
    local f = io.open(self.path, "a")
    if f then
        f:write(line, "\n")
        f:close()
        self.size = self.size + #line + 1
    end
    return line
end

-- Forca a gravacao do que ja foi escrito (para sobreviver a um desligamento sem aviso).
function Trace:sync()
    if not self.sync_file then return end
    local f = io.open(self.path, "a")
    if f then
        pcall(self.sync_file, f)
        f:close()
    end
end

-- O laco principal parou? beat() e chamado pelo laco (tarefa agendada); check() de dentro do codigo
-- que esta rodando (gancho do debug). So e travamento se o processador continuou trabalhando desde o
-- ultimo beat: depois de dormir o relogio andou mas o processador nao. Avisa de novo a cada every_s.
local Stall = {}
Stall.__index = Stall
Trace.Stall = Stall

function Stall.new(o)
    return setmetatable({ after_s = o.after_s or 10, every_s = o.every_s or 30 }, Stall)
end

function Stall:beat(wall, cpu)
    self.wall, self.cpu, self.reported = wall, cpu, nil
end

function Stall:check(wall, cpu)
    if not self.wall then return false end
    local gap = wall - self.wall
    if gap <= self.after_s or (cpu - self.cpu) < gap / 2 then return false end
    if self.reported and wall - self.reported < self.every_s then return false end
    self.reported = wall
    return true
end

function Stall:gap(wall) return self.wall and (wall - self.wall) or 0 end

-- Processador alto: `samples` amostras seguidas acima de threshold (fracao de 1). Devolve a media
-- dessas amostras (em %) quando avisa, no maximo uma vez a cada every_s; senao nil.
local Busy = {}
Busy.__index = Busy
Trace.Busy = Busy

function Busy.new(o)
    return setmetatable({ threshold = o.threshold or 0.8, samples = o.samples or 3, every_s = o.every_s or 60, points = {}, streak = 0 }, Busy)
end

function Busy:sample(wall, cpu)
    local pts = self.points
    local prev = pts[#pts]
    pts[#pts + 1] = { wall, cpu }
    if #pts > self.samples + 1 then table.remove(pts, 1) end
    if not prev or wall <= prev[1] then return nil end
    if (cpu - prev[2]) / (wall - prev[1]) >= self.threshold then
        self.streak = self.streak + 1
    else
        self.streak = 0
    end
    if self.streak < self.samples then return nil end
    if self.reported and wall - self.reported < self.every_s then return nil end
    self.reported = wall
    local first = pts[1]
    return 100 * (cpu - first[2]) / (wall - first[1])
end

return Trace
