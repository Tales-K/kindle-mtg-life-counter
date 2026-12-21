local H = require("helper")
local Fs = require("core.fs")
local Pref = require("core.theme_pref")

local function tmpdir()
    local d = os.tmpname(); os.remove(d); os.execute("mkdir -p " .. d)
    return d
end

H.test("theme pref: seven themes in picker order, classic first", function()
    H.eq(Pref.IDS, { "classico", "fantastico", "moderno", "medieval", "magico", "enriquecido", "xilogravura" })
end)

H.test("theme pref: fantastico when nothing was saved (new installs and updates)", function()
    H.eq(Pref.DEFAULT, "fantastico")
    H.eq(Pref.load(Fs, tmpdir() .. "/lifecounter_theme"), "fantastico")
end)

H.test("theme pref: remembers the chosen theme", function()
    local p = tmpdir() .. "/lifecounter_theme"
    H.eq(Pref.save(Fs, p, "medieval"), true)
    H.eq(Pref.load(Fs, p), "medieval")
    Pref.save(Fs, p, "classico")
    H.eq(Pref.load(Fs, p), "classico")
end)

H.test("theme pref: unknown ids are refused on save and read as the default", function()
    local p = tmpdir() .. "/lifecounter_theme"
    H.eq(Pref.save(Fs, p, "neon"), false)
    Fs.write(p, "neon\n")
    H.eq(Pref.load(Fs, p), "fantastico")
    H.eq(Pref.valid("moderno"), true)
    H.eq(Pref.valid("base"), false)
end)
