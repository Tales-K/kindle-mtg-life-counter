local H = require("helper")
local Png = require("core.png")

local function header(w, h)
    local function u32(v)
        return string.char(math.floor(v / 16777216) % 256, math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
    end
    return "\137PNG\r\n\26\n" .. u32(13) .. "IHDR" .. u32(w) .. u32(h) .. "\8\0\0\0"
end

H.test("png size: read from the header", function()
    H.eq({ Png.size(header(1072, 724)) }, { 1072, 724 })
    H.eq({ Png.size(header(70000, 1)) }, { 70000, 1 })
end)

H.test("png size: the bundled SAMV logo", function()
    local f = io.open("lifecounter.koplugin/assets/common/samv_logo_full_gray.png", "rb")
    local data = f:read(64)
    f:close()
    H.eq({ Png.size(data) }, { 1072, 1072 })
end)

H.test("png size: not a PNG or too short -> nil", function()
    H.eq(Png.size("GIF89a......................."), nil)
    H.eq(Png.size("\137PNG\r\n\26\n"), nil)
    H.eq(Png.size(nil), nil)
end)
