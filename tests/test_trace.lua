local H = require("helper")
local Fs = require("core.fs")
local Trace = require("core.trace")

local function tmpdir()
    local d = os.tmpname(); os.remove(d); os.execute("mkdir -p " .. d)
    return d
end

H.test("trace: each line goes to the file at once, with the time; extra lines are indented", function()
    local path = tmpdir() .. "/lifecounter_trace.log"
    local tr = Trace.new{ path = path, fmt = function() return "T" end }
    tr:add("one")
    tr:add("stuck in:\nfoo.lua:1\nbar.lua:2")
    H.eq(Fs.read(path), "T one\nT stuck in:\n    foo.lua:1\n    bar.lua:2\n")
end)

H.test("trace: a full file moves to .1 (only the previous one is kept) and a new one starts", function()
    local path = tmpdir() .. "/lifecounter_trace.log"
    local tr = Trace.new{ path = path, fmt = function() return "T" end, max_bytes = 20 }
    tr:add("aaaaaaaa") -- 11 bytes
    tr:add("bbbbbbbb") -- 22 > 20: next line starts a new file
    tr:add("cccccccc")
    H.eq(Fs.read(path .. ".1"), "T aaaaaaaa\nT bbbbbbbb\n")
    H.eq(Fs.read(path), "T cccccccc\n")
    tr:add("dddddddd"); tr:add("eeeeeeee")
    H.eq(Fs.read(path .. ".1"), "T cccccccc\nT dddddddd\n")
    H.eq(Fs.read(path), "T eeeeeeee\n")
end)

H.test("trace: a file that already exists keeps growing (the previous run stays above)", function()
    local path = tmpdir() .. "/lifecounter_trace.log"
    Fs.write(path, "old\n")
    local tr = Trace.new{ path = path, fmt = function() return "T" end }
    tr:add("new")
    H.eq(Fs.read(path), "old\nT new\n")
end)

H.test("trace: stall only when the CPU kept running since the last beat (not after a sleep)", function()
    local w = Trace.Stall.new{ after_s = 10, every_s = 30 }
    w:beat(100, 5)
    H.eq(w:check(105, 9), false)   -- only 5 s
    H.eq(w:check(160, 5.2), false) -- 60 s of wall time but the process was asleep
    H.eq(w:check(112, 16), true)   -- 12 s, 11 s of CPU: stuck in a loop
    H.eq(w:check(120, 24), false)  -- already reported
    H.eq(w:check(143, 47), true)   -- 30 s later, again
    w:beat(150, 50)
    H.eq(w:check(151, 51), false)
end)

H.test("trace: high CPU is reported after 3 busy samples in a row, at most once a minute", function()
    local b = Trace.Busy.new{ threshold = 0.8, samples = 3, every_s = 60 }
    H.eq(b:sample(0, 0), nil)          -- first sample only sets the start
    H.eq(b:sample(5, 4.5), nil)        -- 90%
    H.eq(b:sample(10, 5), nil)         -- 10%: the streak restarts
    H.eq(b:sample(15, 9.5), nil)
    H.eq(b:sample(20, 14), nil)
    local pct = b:sample(25, 18.9)
    H.eq(pct ~= nil and math.floor(pct + 0.5), 93) -- 3 in a row: 14 s of CPU in 15 s
    H.eq(b:sample(30, 23.9), nil)      -- still busy, but already reported this minute
    for t = 35, 80, 5 do b:sample(t, (t - 30) * 0.95 + 23.9) end
    H.eq(b:sample(90, 23.9 + 60 * 0.95) ~= nil, true) -- a minute later, again
end)
