local H = require("helper")
local Fix = require("core.autosuspend_fix")

-- AutoSuspend de mentira com o mesmo defeito do KOReader 2025.10: se o prazo do descanso passou e
-- o Kindle nao dormiu, reagenda a propria checagem com atraso <= 0 (o KOReader gira sem parar).
local function fake()
    local um = { calls = {} }
    function um:scheduleIn(s, action) self.calls[#self.calls + 1] = { s, action } end
    local cls = {}
    cls.__index = cls
    cls.delay = -3
    function cls:_schedule_kindle() um:scheduleIn(self.delay, self.kindle_task) end
    local inst = setmetatable({}, cls)
    inst.kindle_task = function() end
    return um, cls, inst
end

H.test("autosuspend fix: a t1 check re-queued in the past waits the default 240 s instead of spinning", function()
    local um, cls, inst = fake()
    local notes = {}
    H.eq(Fix.apply(cls, um, 240, function(s) notes[#notes + 1] = s end), "patched")
    inst:_schedule_kindle()
    H.eq(um.calls[1][1], 240)
    H.eq(um.calls[1][2], inst.kindle_task)
    H.eq(#notes, 1)
    cls.delay = 0
    inst:_schedule_kindle()
    H.eq(um.calls[2][1], 240)
end)

H.test("autosuspend fix: normal delays and other tasks are untouched; scheduleIn is restored", function()
    local um, cls, inst = fake()
    local before = um.scheduleIn
    Fix.apply(cls, um, 240)
    cls.delay = 37
    inst:_schedule_kindle()
    H.eq(um.calls[1][1], 37)
    H.eq(um.scheduleIn, before)
    local other = function() end
    um:scheduleIn(-1, other)
    H.eq(um.calls[2][1], -1) -- outside the patched method, nothing changes
end)

H.test("autosuspend fix: applied once; unknown code is left alone", function()
    local um, cls = fake()
    H.eq(Fix.apply(cls, um, 240), "patched")
    H.eq(Fix.apply(cls, um, 240), "already")
    H.eq(Fix.apply({}, um, 240), "absent")
    H.eq(Fix.apply(cls, um, nil), "already")
    local _, cls2 = fake()
    H.eq(Fix.apply(cls2, um, nil), "unknown")
end)
