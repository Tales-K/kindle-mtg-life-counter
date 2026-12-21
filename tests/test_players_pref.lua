local H = require("helper")
local Fs = require("core.fs")
local Pref = require("core.players_pref")

local function tmpdir()
    local d = os.tmpname(); os.remove(d); os.execute("mkdir -p " .. d)
    return d
end

H.test("players pref: 4 when nothing was saved", function()
    H.eq(Pref.load(Fs, tmpdir() .. "/lifecounter_players"), 4)
end)

H.test("players pref: remembers the last count", function()
    local p = tmpdir() .. "/lifecounter_players"
    H.eq(Pref.save(Fs, p, 6), true)
    H.eq(Pref.load(Fs, p), 6)
    Pref.save(Fs, p, 2)
    H.eq(Pref.load(Fs, p), 2)
end)

H.test("players pref: out of range or garbage is refused / read as 4", function()
    local p = tmpdir() .. "/lifecounter_players"
    H.eq(Pref.save(Fs, p, 7), false)
    H.eq(Pref.save(Fs, p, 1), false)
    H.eq(Pref.save(Fs, p, 3.5), false)
    Fs.write(p, "9")
    H.eq(Pref.load(Fs, p), 4)
    Fs.write(p, "abc")
    H.eq(Pref.load(Fs, p), 4)
end)
