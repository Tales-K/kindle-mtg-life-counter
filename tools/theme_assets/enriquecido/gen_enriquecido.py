#!/usr/bin/env python3
"""Gera lifecounter.koplugin/assets/enriquecido/ a partir do design (05-enriquecido/tools).

Telas de menu (cinza): valley.png (vale da tela inicial), header.png (cabecalho das outras telas,
sem o titulo), river_foot.png (rio do rodape).
Tela de jogo (1 bit): sky_<estacao>_<w>x<h>.png (ceu do painel em fileiras, por largura),
sky_<estacao>_x.png (ponta dos triangulos de cima/baixo da mesa em X), mini_<estacao>.png
(vinheta na faixa dos jogadores laterais), waves.png / waves_w.png (ondas do rio, em tira),
lily.png / lily_n.png (vitoria-regia do veneno), mountain.png / mountain_w.png (icone do MENU).
Na partida os cinzas da ilustracao viram branco ou preto chapado (sem hachura: o modo rapido do
e-ink faz moire com padroes finos).
uso: python3 tools/theme_assets/enriquecido/gen_enriquecido.py [pasta de saida, padrao lifecounter.koplugin/assets/enriquecido]
"""
import math, os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paths  # noqa
D = str(paths.design("05-enriquecido") / "tools")
sys.path.insert(0, D)
from common import *  # noqa
import art as A  # noqa
import gen_board as B  # noqa
import gen_start as GS  # noqa
import gen_new as GN  # noqa
from PIL import Image, ImageOps

OUT = sys.argv[1] if len(sys.argv) > 1 else str(paths.assets("enriquecido"))
SEASONS = ["primavera", "verao", "outono", "inverno", "noite"]

# Cinzas -> preto ou branco chapado (pinheiros e copas do verao pretos; o resto branco).
BW = {"#222": "#000", "#444": "#000", "#666": "#000", "#888": "#fff", "#aaa": "#fff",
      "#ccc": "#fff", "#ddd": "#fff", "#eee": "#fff", "#bbb": "#fff", "#999": "#fff", "#555": "#000", "#777": "#fff"}


def to_bw(svg):
    return re.sub(r"#[0-9a-fA-F]{3}\b", lambda m: BW.get(m.group(0).lower(), m.group(0)), svg)


def strip_svg(s):
    """Tira o <svg ...> e </svg> de fora (as funcoes do design devolvem documento inteiro)."""
    s = re.sub(r"^<svg[^>]*>", "", s)
    return s.replace("</svg>", "")


def bw_png(svg, w, h, path, bg="#fff", vb=None):
    inner = svg if vb is None else f'<svg x="0" y="0" width="{w}" height="{h}" viewBox="{vb}" preserveAspectRatio="none">{svg}</svg>'
    im = render_svg(to_bw(inner), w, h, bg=bg, levels=0)
    save_bw(im, path)


def gray_png(svg, w, h, path, vb=None, bg="#fff"):
    inner = svg if vb is None else f'<svg x="0" y="0" width="{w}" height="{h}" viewBox="{vb}" preserveAspectRatio="none">{svg}</svg>'
    render_svg(inner, w, h, bg=bg).save(path, optimize=True)


def sky(w, h, season, plate_w=130, seed=1):
    """Faixa de paisagem do painel (adaptada de gen_board.sky_band para qualquer largura): ceu,
    cordilheira, colina e arvores espalhadas ate a borda; muda com a estacao."""
    import random
    from art import K, W, G1, G2, G3, G5, G6, G7, G8, ridge, snowcap, conifer, round_tree, bird, flower, grass, sun, moon, star, snowflake
    r = random.Random(seed)
    night = season == "noite"
    o = [f'<rect x="0" y="0" width="{w}" height="{h}" fill="{K if night else W}"/>']
    x0 = plate_w
    span = max(60, w - x0 - 40)
    def fx(f):
        return x0 + f * span
    if night:
        o.append(moon(w - 60, 40, 24))
        for f, y, s_ in [(0.08, 26, 7), (0.3, 58, 5), (0.5, 22, 6), (0.62, 70, 4), (0.78, 34, 7), (0.18, 72, 4)]:
            o.append(star(fx(f), y, s_))
    elif season in ("primavera", "verao"):
        o.append(sun(w - 58, 40, 22 if season == "verao" else 17, rays=10 if season == "verao" else 8))
    elif season == "outono":
        o.append(sun(w - 80, h - 70, 24, rays=9))
    else:
        for f, cy in [(0.82, 36), (0.2, 28)]:
            cx = fx(f)
            o.append(f'<path d="M{cx-50},{cy+16} Q{cx-52},{cy-6} {cx-26},{cy-4} Q{cx-16},{cy-26} {cx+8},{cy-16} Q{cx+30},{cy-26} {cx+40},{cy-4} Q{cx+58},{cy} {cx+52},{cy+16} Z" fill="{W}" stroke="{K}" stroke-width="3.5" stroke-linejoin="round"/>')
        for f, y in [(0.05, 64), (0.4, 58), (0.6, 30), (0.7, 76), (0.95, 90), (0.3, 96)]:
            o.append(snowflake(fx(f), y, 7))
    stroke = W if night else K
    far, near = (G1, G2) if night else (W, W)
    pat = [(0, -60), (60, -96), (110, -76), (190, -118), (250, -84), (320, -108), (380, -78), (450, -112)]
    pts, peaks, x = [(-5, h - 60)], [], 0
    while x < w + 60:
        for dx, dy in pat[1:]:
            px = x + dx
            if px > w + 5:
                break
            pts.append((px, h + dy + 8))
            if dy <= -96:
                peaks.append((px, h + dy + 8))
        x += 470
    pts.append((w + 5, h - 62))
    o.append(ridge(pts, h + 5, far, stroke, 3.5))
    for p in peaks:
        o.append(snowcap(p, 40, 18, stroke=stroke) if not night else
                 f'<path d="M{p[0]},{p[1]} L{p[0]+14},{p[1]+12} L{p[0]-14},{p[1]+12} Z" fill="{W}"/>')
    o.append(f'<path d="M-5,{h-30} Q{w*0.3:.0f},{h-56} {w*0.55:.0f},{h-36} Q{w*0.8:.0f},{h-18} {w+5},{h-42} L{w+5},{h+5} L-5,{h+5} Z" fill="{near}" stroke="{stroke}" stroke-width="3.5"/>')
    ss = "inverno" if night else season
    n = max(2, int(span / 78))
    for i in range(n + 1):
        x = x0 + 20 + i * (span - 20) / n + r.uniform(-8, 8)
        kind = "c" if (i + seed) % 3 != 1 else "r"
        hh = r.choice([56, 64, 72, 80]) * min(1.0, h / 150)
        if kind == "c":
            o.append(conifer(x, h - 4, hh, ss, night=night))
        else:
            o.append(round_tree(x, h - 2, hh * 0.92, ss, seed=seed * 10 + i, night=night))
    if season == "primavera":
        for f, y, s_ in [(0.25, 30, 1.2), (0.32, 48, 0.95), (0.18, 54, 0.8), (0.7, 60, 0.9)]:
            o.append(bird(fx(f), y, s_))
    elif season == "verao":
        for f, y, s_ in [(0.3, 40, 1.1), (0.37, 58, 0.85)]:
            o.append(bird(fx(f), y, s_))
    elif season == "outono":
        for i in range(max(3, int(span / 60))):
            lx = x0 + 30 + i * 58 + r.uniform(-10, 10); ly = 28 + r.uniform(0, 44)
            o.append(f'<ellipse cx="{lx:.0f}" cy="{ly:.0f}" rx="9" ry="4.5" transform="rotate({r.uniform(0,180):.0f} {lx:.0f} {ly:.0f})" fill="{K}" stroke="{K}" stroke-width="2"/>')
    return "".join(o)


def sky_rows(season, w, h):
    # o design desenha a faixa em 524 x 172; outras larguras so esticam as posicoes em x
    bw_png(sky(w, h, season, plate_w=130 if w > 400 else 104, seed=1), w, h, os.path.join(OUT, f"sky_{season}_{w}x{h}.png"))


def sky_x(season, w=440, h=150):
    bw_png(sky(w, h, season, plate_w=0, seed=2), w, h, os.path.join(OUT, f"sky_{season}_x.png"))


def mini(season, w=230, h=150):
    bw_png(B.sky_band(w, h, season, seed=3), w, h, os.path.join(OUT, f"mini_{season}.png"))


def waves(w=1200, h=18):
    ink = Ink(w, h)
    pts = [(x, h / 2 + 4.2 * math.sin(2 * math.pi * x / 56)) for x in range(-4, w + 5, 2)]
    ink.line(pts, 3.4)
    m = ink.mask()
    save_ink(m, os.path.join(OUT, "waves.png"))
    save_ink(m, os.path.join(OUT, "waves_w.png"), white=True)


def lily(night=False, w=132, h=108):
    """Vitoria-regia: elipse com um corte em V (o numero e a gota vao por cima)."""
    import numpy as np
    outer, inner = Ink(w, h), Ink(w, h)
    cx, cy, rx, ry = w / 2, h / 2, w / 2 - 3, h / 2 - 3
    lw = 5
    outer.d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=255)
    inner.d.ellipse([(cx - rx + lw) * S, (cy - ry + lw) * S, (cx + rx - lw) * S, (cy + ry - lw) * S], fill=255)
    tip = (cx - rx * 0.22, cy + ry * 0.28)
    v = [(cx - rx * 0.62, cy + ry * 1.3), tip, (cx + rx * 0.02, cy + ry * 1.3)]
    outer.poly(v, 0)
    # o corte tem borda: o miolo recua lw do V
    vi = [(cx - rx * 0.62 - lw * 1.4, cy + ry * 1.3), (tip[0], tip[1] - lw * 1.5), (cx + rx * 0.02 + lw * 1.4, cy + ry * 1.3)]
    inner.poly(vi, 0)
    ln = Ink(w, h)
    ln.line([v[0], tip, v[2]], lw * 1.6)
    o, i = np.array(outer.mask()) > 0, np.array(inner.mask()) > 0
    edge = (o & ~i) | (o & (np.array(ln.mask()) > 0))
    lum = np.where(edge, 0, 255) if not night else np.where(edge, 255, 0)
    alpha = np.where(o, 255, 0)
    Image.merge("LA", (Image.fromarray(lum.astype("uint8")), Image.fromarray(alpha.astype("uint8")))).save(
        os.path.join(OUT, "lily_n.png" if night else "lily.png"), optimize=True)


def mountain(white=False, w=120, h=84):
    """Icone do MENU: duas montanhas com neve e o rio."""
    ink = Ink(w, h)
    ink.poly([(4, h - 6), (44, 14), (70, 46), (86, 26), (w - 4, h - 6)])
    snow = [(44, 14), (54, 27), (47, 24), (40, 30), (35, 26)]
    ink.poly(snow, 0)
    ink.line([(30, h - 8), (58, h - 22), (50, h - 32), (78, h - 40)], 6, 0)
    m = ink.mask()
    save_ink(m, os.path.join(OUT, "mountain_w.png" if white else "mountain.png"), white=white)


def menus():
    v = strip_svg(GS.valley_scene(1072, 650))
    gray_png(v, 1072, 610, os.path.join(OUT, "valley.png"), vb="0 22 1072 610")
    hdr = strip_svg(GN.header_valley("", 1072, 230))
    gray_png(hdr, 1072, 196, os.path.join(OUT, "header.png"), vb="0 30 1072 196")
    ft = strip_svg(GS.footer_band(1072, 150))
    gray_png(ft, 1072, 72, os.path.join(OUT, "river_foot.png"), vb="0 78 1072 72")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for s in SEASONS:
        for w in (1036, 500, 322):
            sky_rows(s, w, 155)
        sky_x(s)
        mini(s)
    waves()
    lily()
    lily(night=True)
    mountain()
    mountain(white=True)
    menus()
    tot = 0
    for f in sorted(os.listdir(OUT)):
        tot += os.path.getsize(os.path.join(OUT, f))
    print(len(os.listdir(OUT)), "arquivos", tot, "bytes")
