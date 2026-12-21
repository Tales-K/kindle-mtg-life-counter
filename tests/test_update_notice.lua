local H = require("helper")
local Notice = require("core.update_notice")

local function memfs()
    local files = {}
    return { files = files,
        read = function(p) return files[p] end,
        write = function(p, s) files[p] = s; return true end }
end

H.test("update notice: a version seen online is saved and shown later, offline", function()
    local fs = memfs()
    Notice.record(fs, "/n", { state = "available", version = 28 })
    H.eq(Notice.pending(fs, "/n", 27), 28)
end)

H.test("update notice: gone once that version (or newer) is installed, or the server says up to date", function()
    local fs = memfs()
    Notice.record(fs, "/n", { state = "available", version = 28 })
    H.eq(Notice.pending(fs, "/n", 28), nil)
    H.eq(Notice.pending(fs, "/n", 29), nil)
    Notice.record(fs, "/n", { state = "up_to_date", version = 27 })
    H.eq(Notice.pending(fs, "/n", 27), nil)
end)

H.test("update notice: a failed check keeps what was saved; no file or junk means nothing", function()
    local fs = memfs()
    Notice.record(fs, "/n", { state = "available", version = 28 })
    Notice.record(fs, "/n", { state = "error", err = "offline" })
    H.eq(Notice.pending(fs, "/n", 27), 28)
    H.eq(Notice.pending(memfs(), "/n", 27), nil)
    local junk = memfs(); junk.files["/n"] = "abc"
    H.eq(Notice.pending(junk, "/n", 27), nil)
end)
