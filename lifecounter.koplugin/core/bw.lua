-- Preto e branco puros direto na memoria (so ffi/bit do LuaJIT: testavel fora do KOReader).
-- O texto do KOReader sai com antisserrilhado (cinza) e a tela de jogo so pode ter preto e branco:
-- ui/pure aplica estas linhas nos blitbuffers. Lacos sem desvio, que o LuaJIT compila bem: no
-- painel inteiro custam menos que desenhar o texto.
local bit = require("bit")
local ffi = require("ffi")

local band, bor, bnot, arshift, rshift = bit.band, bit.bor, bit.bnot, bit.arshift, bit.rshift
local OPAQUE_BLACK = bit.tobit(0xFF000000)

local Bw = {}

-- No Kindle o vigia de travamentos (ui/blackbox) deixa o JIT desligado com o app na tela, e estes
-- lacos interpretados custam ~1 s por painel (medido no aparelho: 989 ms contra 6 ms). with_jit
-- liga o JIT so enquanto fn roda e desliga de novo, mesmo se fn der erro.
function Bw.with_jit(fn, ...)
    if jit.status() then return fn(...) end
    jit.on()
    local ok, err = pcall(fn, ...)
    jit.off()
    if not ok then error(err, 0) end
end

-- n bytes a partir de p (uint8_t*): < 128 vira 0, o resto 255. Serve para cinza (BB8), cinza +
-- alfa (BB8A: o alfa tambem vira 0 ou 255) e RGB24.
function Bw.bytes(p, n)
    for i = 0, n - 1 do
        p[i] = band(arshift(127 - p[i], 31), 255)
    end
end

-- n pixels RGBA de 32 bits a partir de p (uint8_t*), em tons de cinza (r = g = b): olha o
-- vermelho e grava o pixel inteiro de uma vez, opaco.
function Bw.rgb32(p, n)
    local q = ffi.cast("int32_t *", p)
    for i = 0, n - 1 do
        q[i] = bor(arshift(127 - band(q[i], 255), 31), OPAQUE_BLACK)
    end
end

-- Imagem: n pixels de src (uint8_t*; bpp 1 cinza, 2 cinza + alfa, 3 RGB, 4 RGBA) para out (1 byte
-- por pixel, ou 2 com alfa quando src tem alfa) em preto e branco: cinza < t vira preto, o resto
-- branco (invert: ao contrario); alfa < 128 some, o resto fica opaco. Cinza do RGB como o
-- KOReader calcula (getColor8).
function Bw.convert(src, bpp, out, n, t, invert)
    local flip = invert and 255 or 0
    for i = 0, n - 1 do
        local s = i * bpp
        local g
        if bpp <= 2 then
            g = src[s]
        else
            g = rshift(4898 * src[s] + 9618 * src[s + 1] + 1869 * src[s + 2], 14)
        end
        -- g < t -> 0, senao 255; depois inverte se pedido.
        local v = bit.bxor(band(bnot(arshift(g - t, 31)), 255), flip)
        if bpp == 2 or bpp == 4 then
            out[2 * i] = v
            out[2 * i + 1] = band(arshift(127 - src[s + bpp - 1], 31), 255)
        else
            out[i] = v
        end
    end
end

return Bw
