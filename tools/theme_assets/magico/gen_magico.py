#!/usr/bin/env python3
"""Gera lifecounter.koplugin/assets/magico/ a partir do design (design/themes/04-magico/gen.py).

Telas de menu (cinza permitido): header.png, band.png, star.png.
Tela de jogo (1 bit, sem cinza): ring_<w>x<h>.png e ring_dead_<w>x<h>.png (anel atras da vida, um
por tamanho de painel da mesa em fileiras), xring.png / xring_w.png (circulo da mesa em X),
veil.png (faixa estrelada do MENU).
A geometria do anel (ring_geo) e a mesma de ui/themes/magico.lua (manter as duas iguais).
uso: python3 tools/theme_assets/magico/gen_magico.py [pasta de saida, padrao lifecounter.koplugin/assets/magico]
"""
import math, os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paths  # noqa
sys.path.insert(0, str(paths.design("04-magico")))
from common import *  # noqa
import gen as G  # noqa

OUT = sys.argv[1] if len(sys.argv) > 1 else str(paths.assets("magico"))
SCREEN_W, SCREEN_H = 1072, 1448


def ring_geo(pw, ph):
    k = ph / 681
    tiny = pw < 400 * k
    sh = rnd((176 if tiny else 168) * k)
    sy = ph - rnd(20 * k) - sh
    frame = rnd(20 * k)
    nr = rnd((30 if tiny else 38) * k)
    ytop, ybot = rnd(26 * k), sy - rnd(46 * k)
    ry = (ybot - ytop) // 2
    tall = (pw - 1) // 2 < ry
    # nos (- e +) nas pontas do anel; no anel alto (6 jogadores) eles descem para baixo do numero
    rx = (pw - 1) // 2 - frame - (rnd(6 * k) if tall else nr + rnd(4 * k))
    ang = math.radians(48) if tall else 0.0
    return dict(k=k, rx=rx, ry=ry, cy=ytop + ry, nr=nr, ang=ang, pad=rnd(24 * k),
                runes=min(rx, ry) >= rnd(180 * k), band=rnd(17 * k))


def rune_strokes(rng, h):
    """Runa inventada (mesma ideia do gen.py): haste + 1 a 3 tracos numa grade 3x4. Coordenadas locais."""
    w = h * 0.55
    gx = [-w / 2, 0, w / 2]
    gy = [-h / 2 + i * h / 3 for i in range(4)]
    out = []
    if rng.random() < 0.8:
        out.append([(gx[1], gy[0]), (gx[1], gy[3])])
    else:
        c = rng.choice([0, 2])
        out.append([(gx[c], gy[0]), (gx[c], gy[3])])
    for _ in range(rng.randint(1, 3)):
        i, j = rng.randint(0, 2), rng.randint(0, 3)
        i2 = min(2, max(0, i + rng.choice([-1, 1])))
        j2 = min(3, max(0, j + rng.choice([-1, 0, 1])))
        if (i, j) != (i2, j2):
            out.append([(gx[i], gy[j]), (gx[i2], gy[j2])])
    return out


def draw_rune(ink, x, y, nx, ny, h, sw, rng):
    # gira a runa para fora (o "alto" da runa aponta para a normal)
    ux, uy = nx, ny          # cima da runa
    vx, vy = -ny, nx         # direita da runa
    for seg in rune_strokes(rng, h):
        pts = [(x + px * vx - py * ux, y + px * vy - py * uy) for px, py in seg]
        ink.line(pts, sw)


def ring_image(pw, ph, dead=False, seed=1):
    g = ring_geo(pw, ph)
    k, rx, ry, pad = g["k"], g["rx"], g["ry"], g["pad"]
    W, H = 2 * (rx + pad), 2 * (ry + pad)
    cx, cy = W / 2, H / 2
    ink = Ink(W, H)
    nodes = [(cx + rx * math.cos(g["ang"]), cy + ry * math.sin(g["ang"])),
             (cx - rx * math.cos(g["ang"]), cy + ry * math.sin(g["ang"]))]
    star_s = rnd(20 * k)
    stars = [(cx, cy - ry)]

    def free(x, y, extra=0):
        return all(math.hypot(x - a, y - b) > g["nr"] + rnd(8 * k) + extra for a, b in nodes) and \
            all(math.hypot(x - a, y - b) > star_s + rnd(6 * k) + extra for a, b in stars)

    if not dead:
        dr = 2.7 * k
        for x, y, t, nx, ny in ellipse_walk(cx, cy, rx, ry, 16 * k):
            if free(x, y):
                ink.dot(x, y, dr)
        if g["runes"]:
            b = g["band"]
            rng = random.Random(seed)
            hh = 15 * k
            for i, (x, y, t, nx, ny) in enumerate(ellipse_walk(cx, cy, rx - b, ry - b, hh * 1.75)):
                if not free(x, y, rnd(4 * k)):
                    rng.random()
                    continue
                if i % 4 == 3:
                    ink.dot(x, y, 2.6 * k)
                else:
                    draw_rune(ink, x, y, nx, ny, hh, 2.6 * k, rng)
        for x, y in stars:
            ink.poly(sparkle_pts(x, y, star_s))
    else:
        # anel rompido: quatro arcos inteiros e pontilhados curtos por dentro
        sw = 3.2 * k
        for c in (45, 135, 225, 315):
            pts = []
            for i in range(41):
                t = math.radians(c - 26 + 52 * i / 40)
                pts.append((cx + rx * math.cos(t), cy + ry * math.sin(t)))
            ink.line(pts, sw)
            b = rnd(30 * k)
            for x, y, t, nx, ny in ellipse_walk(cx, cy, rx - b, ry - b, 15 * k):
                d = (math.degrees(t) - c + 180) % 360 - 180
                if abs(d) < 15:
                    ink.dot(x, y, 2.6 * k)
    save_ink(ink.mask(), os.path.join(OUT, f"ring{'_dead' if dead else ''}_{pw}x{ph}.png"), white=dead)


def xring(white=False):
    """Circulo da mesa em X (em volta do botao do menu, r = 64): pontilhado, runas e pontilhado."""
    k = 1.0
    R = 118
    pad = 6
    W = 2 * (R + pad)
    c = W / 2
    ink = Ink(W, W)
    for x, y, t, nx, ny in ellipse_walk(c, c, R, R, 15):
        ink.dot(x, y, 2.6)
    for x, y, t, nx, ny in ellipse_walk(c, c, 84, 84, 14):
        ink.dot(x, y, 2.3)
    rng = random.Random(99)
    for i, (x, y, t, nx, ny) in enumerate(ellipse_walk(c, c, 101, 101, 22)):
        if i % 4 == 3:
            ink.dot(x, y, 2.4)
        else:
            draw_rune(ink, x, y, nx, ny, 13, 2.5, rng)
    save_ink(ink.mask(), os.path.join(OUT, "xring_w.png" if white else "xring.png"), white=white)


def veil(h=86):
    """Faixa do MENU: ceu preto com estrelas brancas (1 bit), longe do botao e dos relogios."""
    W = SCREEN_W
    ink = Ink(W, h)
    rng = random.Random(21)
    k = h / 86
    sw = (1072 - 220 * k) / 2
    clocks = [(sw / 2, 80 * k), (W - sw / 2, 80 * k)]
    def free(x):
        if abs(x - W / 2) < 175 * k:
            return False
        return all(abs(x - a) > b + 10 for a, b in clocks)
    for _ in range(70):
        x, y = rng.random() * W, 8 + rng.random() * (h - 16)
        if free(x):
            ink.dot(x, y, rng.choice([2.1, 2.1, 2.6, 3.0]))
    for _ in range(9):
        x, y = 20 + rng.random() * (W - 40), 18 + rng.random() * (h - 36)
        if free(x) and abs(x - W / 2) > 200:
            ink.poly(sparkle_pts(x, y, rng.choice([8, 10, 12])))
    m = ink.mask()
    # tinta branca sobre preto
    save_bw(m, os.path.join(OUT, "veil.png"))


def star():
    ink = Ink(64, 64)
    ink.poly(sparkle_pts(32, 32, 31, 16))
    save_ink(ink.mask(), os.path.join(OUT, "star.png"))
    save_ink(ink.mask(), os.path.join(OUT, "star_w.png"), white=True)


def header(h=651):
    cx, cy, R = 536, 262, 196
    o = [G.night_sky(0, 0, SCREEN_W, h, 7, avoid=[(cx, cy, R + 80)] + [(x, 548, 60) for x in range(330, 760, 40)], density=1.1)]
    o.append(G.constellation([(70, 120), (130, 70), (205, 105), (190, 190), (110, 230)]))
    o.append(G.constellation([(880, 400), (950, 350), (1010, 400), (985, 490), (900, 520)]))
    o.append(G.constellation([(60, 440), (110, 390), (160, 480)]))
    o.append(G.constellation([(920, 70), (990, 130), (960, 200)]))
    sc = R / 228
    o.append(f'<g transform="translate({cx},{cy}) scale({sc:.4f}) translate({-cx},{-cy})">' + G.arcane_seal(cx, cy, 228) + '</g>')
    o.append(f'<text x="536" y="560" text-anchor="middle" style="{G.INSCR_FONT};font-size:80px;letter-spacing:20px" fill="#fff">SAMV</text>')
    o.append(f'<text x="536" y="602" text-anchor="middle" style="{G.SOFT_FONT};font-size:30px;letter-spacing:1px" fill="#ccc">MTG Life Counter</text>')
    o.append(G.sparkle(372, 592, 7, "#ccc"))
    o.append(G.sparkle(700, 592, 7, "#ccc"))
    im = render_svg("".join(o), SCREEN_W, h, bg="#000")
    im.save(os.path.join(OUT, "header.png"), optimize=True)


def fade(w=SCREEN_W, h=44):
    im = render_svg(G.halftone_fade(0, 0, w, rows=4, step=13, rmax=8.5), w, h)
    save_bw(im, os.path.join(OUT, "fade.png"))


def band(h=152):
    o = [G.night_sky(0, 0, SCREEN_W, h, 11, avoid=[(536, 90, 330)], density=1.3)]
    o.append(G.constellation([(60, 40), (120, 75), (190, 45)]))
    o.append(G.constellation([(880, 105), (950, 50), (1010, 95)]))
    im = render_svg("".join(o), SCREEN_W, h, bg="#000")
    im.save(os.path.join(OUT, "band.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    rh = (SCREEN_H - math.floor(0.06 * SCREEN_H)) // 2
    for pw in (1072, 536, 357):
        ring_image(pw, rh)
        ring_image(pw, rh, dead=True)
    xring()
    xring(white=True)
    veil()
    star()
    header()
    fade()
    band()
    for f in sorted(os.listdir(OUT)):
        print(f, os.path.getsize(os.path.join(OUT, f)))
