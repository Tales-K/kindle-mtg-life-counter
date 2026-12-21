"""Gera lifecounter.koplugin/assets/fantastico/ a partir de design/themes/01-fantastico.

uso: python3 tools/theme_assets/fantastico/gen_fantastico.py [pasta de saida, padrao lifecounter.koplugin/assets/fantastico]
A gota branca do veneno nao tem PNG proprio: o app desenha drop.png com invert (ui/images).
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paths
import rend
import numpy as np
from PIL import Image, ImageDraw
OUT = (sys.argv[1] if len(sys.argv) > 1 else str(paths.assets("fantastico"))) + "/"
os.makedirs(OUT, exist_ok=True)
D = str(paths.design("01-fantastico")) + "/"
S = lambda n: rend.svg_text(D + "img/" + n)

def save(im, name):
    im.save(OUT + name, optimize=True)

# Tabuleiro (limiarizadas no app): mascara com alfa
save(rend.render_la(S("skull.svg"), 400, 400), "skull.png")
save(rend.render_la(S("drop.svg"), 80, 112), "drop.png")
save(rend.render_la(S("hourglass.svg"), 56, 80), "hourglass.png")

# Menus (cinza permitido)
def flat(svg, w, h):
    return rend.render_svg(svg, w, h, "#fff")
save(flat(S("shield.svg"), 150, 170), "shield.png")
save(flat(S("shield_sel.svg"), 150, 170), "shield_sel.png")

start = Image.open(D + "start.png").convert("L")
save(start.crop((64, 38, 1008, 616)), "header.png")
