-- Imagens do plugin (PNG, ou SVG simples) ja no tamanho de uso, com cache (so KOReader).
-- Decodificar e escalar acontece uma vez por (arquivo, tamanho, opcoes); depois cada desenho e so
-- uma copia de blitbuffer. Na tela de jogo use threshold: a imagem vira preto e branco puros.
--
-- Images.path(theme_id, name)   -> <plugin>/assets/<theme_id>/<name>
-- Images.size(path)             -> largura, altura naturais (PNG: lidas do cabecalho) ou nil
-- Images.get(path, w, h, opts)  -> blitbuffer em cache (nao libere) ou nil se o arquivo faltar
-- Images.draw(bb, path, x, y, w, h, opts) -> desenha; devolve o retangulo usado (ou nil)
-- Images.clear()                -> libera o cache (ex.: ao trocar de tema)
--
-- opts:
--   fit = "contain"   mantem a proporcao dentro de w x h, centrado (padrao: estica para w x h;
--                     com w ou h nil, o outro lado segue a proporcao)
--   threshold = 0..255  tons abaixo viram preto, o resto branco (transparencia: abaixo de 50%
--                     some, o resto fica opaco), para a regra do preto e branco puros na partida
--   rotation = 0/90/180/270  gira (no mesmo sentido de Draw.orient)
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Draw = require("ui/draw")
local Png = require("core.png")
local Screen = Device.screen

local Images = {}

local cache = {}

function Images.path(theme_id, name)
    return Draw.plugin_dir() .. "/assets/" .. theme_id .. "/" .. name
end

local function read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

local sizes = {}
function Images.size(path)
    if sizes[path] then return sizes[path][1], sizes[path][2] end
    local data = read(path)
    if not data then return nil end
    local w, h = Png.size(data)
    if not w then
        local RenderImage = require("ui/renderimage")
        local bb = RenderImage:renderImageData(data, #data, false)
        if not bb then return nil end
        w, h = bb:getWidth(), bb:getHeight()
        bb:free()
    end
    sizes[path] = { w, h }
    return w, h
end

-- Tamanho final pedido: esticar, conter ou completar a proporcao de um lado so.
local function target(path, w, h, fit)
    if w and h and fit ~= "contain" then return math.floor(w), math.floor(h) end
    local nw, nh = Images.size(path)
    if not nw then return nil end
    if not w and not h then return nw, nh end
    if not h then return math.floor(w), math.max(1, math.floor(nh * w / nw + 0.5)) end
    if not w then return math.max(1, math.floor(nw * h / nh + 0.5)), math.floor(h) end
    local s = math.min(w / nw, h / nh)
    return math.max(1, math.floor(nw * s + 0.5)), math.max(1, math.floor(nh * s + 0.5))
end

local function has_alpha(bb)
    local t = bb:getType()
    return t == Blitbuffer.TYPE_BB8A or t == Blitbuffer.TYPE_BBRGB32
end

-- Preto e branco puros: cinza < t vira preto; com transparencia, alfa < 128 some.
local function threshold(bb, t)
    local w, h = bb:getWidth(), bb:getHeight()
    local alpha = has_alpha(bb)
    local out = Blitbuffer.new(w, h, alpha and Blitbuffer.TYPE_BB8A or Blitbuffer.TYPE_BB8)
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local c = bb:getPixel(x, y):getColor8A()
            local v = c.a < t and 0 or 255
            if alpha then
                out:setPixel(x, y, Blitbuffer.Color8A(v, c.alpha < 128 and 0 or 255))
            else
                out:setPixel(x, y, Blitbuffer.Color8(v))
            end
        end
    end
    return out
end

local function load(path, w, h, opts)
    local data = read(path)
    if not data then return nil end
    local RenderImage = require("ui/renderimage")
    local bb = RenderImage:renderImageData(data, #data, false, w, h)
    if not bb then return nil end
    if bb:getWidth() ~= w or bb:getHeight() ~= h then
        bb = RenderImage:scaleBlitBuffer(bb, w, h)
    end
    if opts.threshold then
        local t = threshold(bb, opts.threshold)
        bb:free()
        bb = t
    end
    if not has_alpha(bb) and bb:getType() ~= Screen.bb:getType() then
        -- Sem transparencia: no formato da tela, a copia fica mais rapida.
        local c = Blitbuffer.new(bb:getWidth(), bb:getHeight(), Screen.bb:getType())
        c:blitFrom(bb, 0, 0, 0, 0, bb:getWidth(), bb:getHeight())
        bb:free()
        bb = c
    end
    if opts.rotation and opts.rotation % 360 ~= 0 then
        bb = Draw.orient(bb, opts.rotation % 360)
    end
    return bb
end

function Images.get(path, w, h, opts)
    opts = opts or {}
    local tw, th = target(path, w, h, opts.fit)
    if not tw then return nil end
    local key = table.concat({ path, tw, th, opts.threshold or "-", opts.rotation or 0 }, "|")
    local bb = cache[key]
    if bb == nil then
        bb = load(path, tw, th, opts) or false
        cache[key] = bb
    end
    return bb or nil
end

function Images.draw(bb, path, x, y, w, h, opts)
    opts = opts or {}
    local img = Images.get(path, w, h, opts)
    if not img then return nil end
    local iw, ih = img:getWidth(), img:getHeight()
    -- Contido: centrado no retangulo pedido.
    local dx = (w and opts.fit == "contain") and math.floor((w - iw) / 2) or 0
    local dy = (h and opts.fit == "contain") and math.floor((h - ih) / 2) or 0
    if has_alpha(img) then
        bb:alphablitFrom(img, math.floor(x + dx), math.floor(y + dy), 0, 0, iw, ih)
    else
        bb:blitFrom(img, math.floor(x + dx), math.floor(y + dy), 0, 0, iw, ih)
    end
    return { x = math.floor(x + dx), y = math.floor(y + dy), w = iw, h = ih }
end

function Images.clear()
    for _, bb in pairs(cache) do if bb then bb:free() end end
    cache = {}
end

return Images
