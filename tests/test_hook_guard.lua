local H = require("helper")
local Guard = require("core.hook_guard")

local function themes()
    local base = {}
    function base.panel(self, out) out[#out + 1] = "base " .. self.id end
    function base.clock_spots() return "base spots" end
    function base.dice() return "base dice" end
    local t = setmetatable({ id = "t" }, { __index = base })
    function t.panel() error("boom") end
    function t.clock_spots(_, a, b) return a + b, "second" end
    return base, t
end

H.test("hook guard: a hook that errors paints with the base one, warned once", function()
    local base, t = themes()
    local seen = {}
    local g = Guard.wrap(t, base, function(name, err) seen[#seen + 1] = name .. ":" .. tostring(err):match("boom") end)
    local out = {}
    g:panel(out)
    g:panel(out)
    H.eq(out[1], "base t")
    H.eq(out[2], "base t")
    H.eq(#seen, 1)
    H.eq(seen[1], "panel:boom")
end)

H.test("hook guard: working overrides keep all their results; inherited hooks untouched", function()
    local base, t = themes()
    local g = Guard.wrap(t, base)
    local a, b = g:clock_spots(2, 3)
    H.eq(a, 5)
    H.eq(b, "second")
    H.eq(g.dice, base.dice)
    H.eq(g.id, "t")
end)
