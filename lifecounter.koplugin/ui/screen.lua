-- Tela cheia de menu (so KOReader), base da tela inicial, da Nova partida e da tela de temas:
-- modal, ignora toques logo depois de abrir (core/input_guard) e registra eventos no modo debug.
-- Quem herda define paint(bb) e on_tap(x, y).
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Debug = require("ui/debug")
local Guard = require("core.input_guard")
local Tuning = require("core.tuning")
local socket = require("socket")
local Screen = Device.screen

local FullScreen = InputContainer:extend{ modal = true, covers_fullscreen = true, name = "lifecounter_screen" }

function FullScreen:init()
    local w, h = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = w, h = h }
    self.guard = Guard.window(Tuning.OPEN_GUARD_S)
    self.guard:arm(socket.gettime())
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = self.dimen } } }
    if self.setup then self:setup(w, h) end
end

function FullScreen:close()
    UIManager:close(self, "ui")
end

-- Redesenha a tela inteira (depois de mudar uma selecao).
function FullScreen:refresh()
    UIManager:setDirty(self, "ui")
end

function FullScreen:onTap(_, ges)
    local x, y = ges.pos.x, ges.pos.y
    if self.guard:ignore(socket.gettime()) then
        Debug.event(string.format("%s tap %d,%d IGNORED (open guard)", self.name, x, y))
        return true
    end
    if self.on_tap then self:on_tap(x, y) end
    return true
end

function FullScreen:paintTo(bb)
    self:paint(bb)
    Debug.paint(bb, self.dimen.w, self.dimen.h)
    -- A trava conta a partir do fim da atualizacao do e-ink (que vem depois do desenho e,
    -- no Kindle, segura os toques na fila por ~0,4 s): o nextTick roda logo apos o refresh.
    if self.guard.waiting_paint then
        UIManager:nextTick(function() self.guard:painted(socket.gettime()) end)
    end
end

-- Eventos de energia espalhados pelo KOReader: so registram no modo debug (nao consomem).
function FullScreen:onSuspend() Debug.broadcast("Suspend") end
function FullScreen:onResume() Debug.broadcast("Resume") end
function FullScreen:onOutOfScreenSaver() Debug.broadcast("OutOfScreenSaver") end
function FullScreen:onCharging() Debug.broadcast("Charging") end
function FullScreen:onNotCharging() Debug.broadcast("NotCharging") end

-- No Kindle o vigia de travamentos (ui/blackbox) deixa o JIT desligado, e os lacos de desenho
-- interpretados deixam cada toque lento: a pintura roda com o JIT ligado (core/bw).
local paint = FullScreen.paintTo
function FullScreen:paintTo(...) return require("core.bw").with_jit(paint, self, ...) end

return FullScreen
