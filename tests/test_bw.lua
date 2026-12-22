local H = require("helper")
local Bw = require("core.bw")
local Text = require("core.text")
local ffi = require("ffi")

local function bytes(t)
    local p = ffi.new("uint8_t[?]", #t)
    for i, v in ipairs(t) do p[i - 1] = v end
    return p
end

local function list(p, n)
    local t = {}
    for i = 0, n - 1 do t[#t + 1] = p[i] end
    return table.concat(t, ",")
end

H.test("bw: gray below 128 turns black, the rest white", function()
    local p = bytes({ 0, 1, 127, 128, 200, 255 })
    Bw.bytes(p, 6)
    H.eq(list(p, 6), "0,0,0,255,255,255")
end)

H.test("bw: 32-bit gray pixels become opaque black or white", function()
    local p = bytes({ 127, 127, 127, 0, 128, 128, 128, 0, 30, 30, 30, 255 })
    Bw.rgb32(p, 3)
    H.eq(list(p, 12), "0,0,0,255,255,255,255,255,0,0,0,255")
end)

H.test("bw: image copy keeps the alpha cut at 128 and the gray cut at t", function()
    local src = bytes({ 99, 255, 100, 127, 100, 128 }) -- gray + alpha
    local out = ffi.new("uint8_t[6]")
    Bw.convert(src, 2, out, 3, 100)
    H.eq(list(out, 6), "0,255,255,0,255,255")
end)

H.test("bw: image copy from RGB uses the KOReader gray and can invert", function()
    local src = bytes({ 255, 0, 0, 0, 255, 0 }) -- red (gray 76), green (gray 149)
    local out = ffi.new("uint8_t[2]")
    Bw.convert(src, 3, out, 2, 128)
    H.eq(list(out, 2), "0,255")
    Bw.convert(src, 3, out, 2, 128, true)
    H.eq(list(out, 2), "255,0")
end)

H.test("text: upper keeps the Portuguese accents", function()
    H.eq(Text.upper("começa já, você"), "COMEÇA JÁ, VOCÊ")
end)

H.test("text: chars splits UTF-8 letters", function()
    H.eq(table.concat(Text.chars("açã!"), "|"), "a|ç|ã|!")
    H.eq(Text.is_upper("Ç"), true)
    H.eq(Text.is_upper("ç"), false)
end)

H.test("bw: with_jit turns the JIT on only while fn runs (the Kindle watchdog keeps it off)", function()
    local was = jit.status()
    jit.off()
    local inside
    Bw.with_jit(function() inside = jit.status() end)
    local after = jit.status()
    local ok = pcall(Bw.with_jit, function() error("boom") end)
    local after_error = jit.status()
    if was then jit.on() end
    H.eq(inside, true)
    H.eq(after, false)
    H.eq(ok, false)
    H.eq(after_error, false)
end)
