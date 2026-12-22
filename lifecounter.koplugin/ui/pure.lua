-- Preto e branco puros na tela de jogo (so KOReader). O texto do KOReader sai com antisserrilhado
-- (cinza), e o toque repinta o painel no modo rapido do e-ink, em que cinza vira sujeira: cada
-- gancho do tabuleiro termina limiarizando o que pintou. As linhas em si ficam em core/bw.
--
-- Pure.region(bb, x, y, w, h)   limiariza o retangulo (sem ele, o buffer todo): cinza < 128 vira
--                               preto, o resto branco; vale em buffer girado (a tela)
-- Pure.on_copy(bb, r, rotation, fn)  fn(t, w, h) desenha "em pe" numa copia do retangulo r (girada
--                               por rotation, como Draw.orient), que volta limiarizada
-- Pure.text(bb, x, cy, text, px, opts)  Draw.text e limiariza so a caixa do texto; devolve a largura
-- Pure.image(src, t, invert)    copia de uma imagem em preto e branco (BB8 ou BB8A), ver ui/images
local Blitbuffer = require("ffi/blitbuffer")
local Bw = require("core.bw")
local Draw = require("ui/draw")
local ffi = require("ffi")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local floor, max, min = math.floor, math.max, math.min

local Pure = {}

-- Bytes por pixel dos tipos que o laco direto entende.
local BPP = {
    [Blitbuffer.TYPE_BB8] = 1, [Blitbuffer.TYPE_BB8A] = 2,
    [Blitbuffer.TYPE_BBRGB24] = 3, [Blitbuffer.TYPE_BBRGB32] = 4,
}

function Pure.region(bb, x, y, w, h)
    local bw, bh = bb:getWidth(), bb:getHeight()
    x, y = max(0, floor(x or 0)), max(0, floor(y or 0))
    w, h = min(bw - x, floor(w or bw)), min(bh - y, floor(h or bh))
    if w <= 0 or h <= 0 then return end
    local bpp = BPP[bb:getType()]
    if not bpp then
        -- Outros tipos (nao aparecem no Kindle nem no emulador): pixel a pixel.
        for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do
                bb:setPixel(xx, yy, bb:getPixel(xx, yy):getColor8().a < 128 and BLACK or WHITE)
            end
        end
        return
    end
    local px, py, pw, ph = bb:getPhysicalRect(x, y, w, h)
    local stride = tonumber(bb.stride)
    local data = ffi.cast("uint8_t *", bb.data)
    Bw.with_jit(function()
        for row = py, py + ph - 1 do
            local p = data + row * stride + px * bpp
            if bpp == 4 then Bw.rgb32(p, pw) else Bw.bytes(p, pw * bpp) end
        end
    end)
end

function Pure.on_copy(bb, r, rotation, fn)
    local x, y, w, h = floor(r.x), floor(r.y), floor(r.w), floor(r.h)
    local t = Blitbuffer.new(w, h, bb:getType())
    t:blitFrom(bb, 0, 0, x, y, w, h)
    rotation = rotation or 0
    t = Draw.orient(t, (360 - rotation) % 360)
    fn(t, t:getWidth(), t:getHeight())
    Pure.region(t)
    t = Draw.orient(t, rotation)
    bb:blitFrom(t, x, y, 0, 0, w, h)
    t:free()
end

-- Nos paineis o resto (retangulos, imagens limiarizadas) ja sai puro: so a caixa do texto passa
-- pelo limiar.
function Pure.text(bb, x, cy, text, px, opts)
    opts = opts or {}
    local w = Draw.text(bb, x, cy, text, px, opts)
    local left = opts.align == "left" and x or opts.align == "right" and x - w or x - floor(w / 2)
    Pure.region(bb, left - 2, cy - px * 0.95, w + 4, px * 1.65)
    return w
end

-- Copia da imagem src em preto e branco: BB8A se ela tem transparencia (alfa < 128 some, o resto
-- fica opaco), senao BB8. Cinza < t vira preto, o resto branco; invert troca (desenho branco).
function Pure.image(src, t, invert)
    local w, h = src:getWidth(), src:getHeight()
    local st = src:getType()
    local alpha = st == Blitbuffer.TYPE_BB8A or st == Blitbuffer.TYPE_BBRGB32
    local out = Blitbuffer.new(w, h, alpha and Blitbuffer.TYPE_BB8A or Blitbuffer.TYPE_BB8)
    local bpp = BPP[st]
    if bpp and src:getRotation() == 0 and src:getInverse() == 0 then
        local s, d = ffi.cast("uint8_t *", src.data), ffi.cast("uint8_t *", out.data)
        local ss, ds = tonumber(src.stride), tonumber(out.stride)
        Bw.with_jit(function()
            for row = 0, h - 1 do
                Bw.convert(s + row * ss, bpp, d + row * ds, w, t, invert)
            end
        end)
        return out
    end
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local c = src:getPixel(x, y):getColor8A()
            local v = c.a < t and 0 or 255
            if invert then v = 255 - v end
            if alpha then
                out:setPixel(x, y, Blitbuffer.Color8A(v, c.alpha < 128 and 0 or 255))
            else
                out:setPixel(x, y, Blitbuffer.Color8(v))
            end
        end
    end
    return out
end

return Pure
