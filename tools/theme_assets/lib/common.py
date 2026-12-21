"""Ajudantes comuns aos geradores de imagens dos temas (PIL + chromium headless)."""
import math, os, subprocess, tempfile
from paths import render_dir
from PIL import Image, ImageDraw

S = 4  # supersampling


def rnd(v):
    return int(math.floor(v + 0.5))


def render_svg(inner, w, h, bg="#fff", levels=16):
    """SVG (conteudo interno) -> imagem L w x h, renderizada pelo chromium e reduzida a `levels` tons."""
    html = (f'<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{{margin:0;padding:0;'
            f'background:{bg};overflow:hidden}} svg{{display:block}}</style></head><body>'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{inner}</svg>'
            f'</body></html>')
    d = tempfile.mkdtemp(dir=render_dir())
    hp, raw = os.path.join(d, "p.html"), os.path.join(d, "p.png")
    open(hp, "w").write(html)
    subprocess.run(["chromium", "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=1", f"--window-size={w},{max(h, 200)}",
                    f"--screenshot={raw}", "file://" + hp], check=True, capture_output=True)
    im = Image.open(raw).convert("L").crop((0, 0, w, h))
    if levels:
        step = 255 / (levels - 1)
        im = im.point(lambda v: int(round(round(v / step) * step)))
    return im


class Ink:
    """Mascara de tinta desenhada em S x e reduzida para 1 bit (sem cinza)."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("L", (w * S, h * S), 0)
        self.d = ImageDraw.Draw(self.im)

    def dot(self, x, y, r, v=255):
        self.d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=v)

    def line(self, pts, sw, v=255):
        p = [(x * S, y * S) for x, y in pts]
        self.d.line(p, fill=v, width=max(1, int(sw * S)))
        for x, y in pts:
            self.dot(x, y, sw / 2, v)

    def poly(self, pts, v=255):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=v)

    def ellipse_stroke(self, cx, cy, rx, ry, sw, v=255):
        self.d.ellipse([(cx - rx - sw / 2) * S, (cy - ry - sw / 2) * S, (cx + rx + sw / 2) * S, (cy + ry + sw / 2) * S], fill=v)
        self.d.ellipse([(cx - rx + sw / 2) * S, (cy - ry + sw / 2) * S, (cx + rx - sw / 2) * S, (cy + ry - sw / 2) * S], fill=0 if v else 255)

    def mask(self):
        m = self.im.resize((self.w, self.h), Image.BOX)
        return m.point(lambda v: 255 if v >= 128 else 0)


def save_ink(mask, path, white=False):
    """Mascara 1 bit -> PNG LA (tinta preta, ou branca, sobre transparente)."""
    lum = Image.new("L", mask.size, 255 if white else 0)
    Image.merge("LA", (lum, mask)).save(path, optimize=True)


def save_bw(im, path):
    """Imagem L -> so 0/255, salva em 1 bit."""
    im.point(lambda v: 255 if v >= 128 else 0).convert("1").save(path, optimize=True)


def sparkle_pts(x, y, s, n=10):
    """Estrela de quatro pontas (curvas quadraticas como no gen.py), em poligono."""
    k = s * 0.22
    corners = [(x, y - s), (x + s, y), (x, y + s), (x - s, y)]
    ctrl = [(x + k, y - k), (x + k, y + k), (x - k, y + k), (x - k, y - k)]
    pts = []
    for i in range(4):
        p0, c, p1 = corners[i], ctrl[i], corners[(i + 1) % 4]
        for j in range(n):
            t = j / n
            pts.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0],
                        (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1]))
    return pts


def ellipse_walk(cx, cy, rx, ry, step, start=-math.pi / 2):
    """Pontos a cada `step` px de comprimento de arco numa elipse, a partir de `start`: (x, y, ang, nx, ny)."""
    out, acc, n = [], 0.0, 4000
    prev = None
    for i in range(n + 1):
        t = start + 2 * math.pi * i / n
        x, y = cx + rx * math.cos(t), cy + ry * math.sin(t)
        if prev is not None:
            acc += math.hypot(x - prev[0], y - prev[1])
        if prev is None or acc >= step:
            if prev is not None:
                acc -= step
            nx, ny = math.cos(t) / max(rx, 1), math.sin(t) / max(ry, 1)
            nl = math.hypot(nx, ny)
            out.append((x, y, t, nx / nl, ny / nl))
        prev = (x, y)
    if len(out) > 1 and math.hypot(out[-1][0] - out[0][0], out[-1][1] - out[0][1]) < step * 0.6:
        out.pop()
    return out
