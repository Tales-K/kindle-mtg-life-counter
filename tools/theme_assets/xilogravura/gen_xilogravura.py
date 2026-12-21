"""Gera lifecounter.koplugin/assets/xilogravura/ a partir de design/themes/06-xilogravura.

uso: python3 tools/theme_assets/xilogravura/gen_xilogravura.py [pasta de saida, padrao lifecounter.koplugin/assets/xilogravura]
"""
import re
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paths
import rend
import numpy as np
from PIL import Image
OUT = (sys.argv[1] if len(sys.argv) > 1 else str(paths.assets("xilogravura"))) + "/"
os.makedirs(OUT, exist_ok=True)
D = str(paths.design("06-xilogravura")) + "/"
S = lambda n: rend.svg_text(D + "assets/" + n)

def save(im, name):
    im.save(OUT + name, optimize=True)

# Tabuleiro (limiarizadas no app)
save(rend.render_la(S("caveira.svg"), 400, 440), "caveira.png")
save(rend.render_la(S("gota.svg"), 90, 120), "gota.png")
save(rend.render_la(S("gota_branca.svg"), 90, 120), "gota_branca.png")
save(rend.render_la(S("sol_menu.svg"), 240, 240), "sol.png")

# Cabecalho da tela inicial: recorte do mockup (fileira de texto, emblema, SAMV, MTG LIFE COUNTER)
start = Image.open(D + "start.png").convert("L")
X0, Y0 = 128, 48
head = start.crop((X0, Y0, 944, 702))
save(head, "header.png")
# Versao para telas pequenas: emblema sem os raios do sol nem o tracejado (abaixo de ~300 px as
# pontas da coroa se misturam com os raios).
svg = S("emblema.svg")
i = svg.index('<g filter="url(#goiva)">') + len('<g filter="url(#goiva)">')
j = svg.index("<path", i); k = svg.index("/>", j) + 2
simple = svg[:j] + svg[k:]
simple = re.sub(r'<circle[^>]*stroke-dasharray[^>]*/>', '', simple)
emb = rend.render_svg(simple, 450, 394, "#fff")
small = head.copy()
small.paste(255, (311 - X0, 92 - Y0, 311 - X0 + 450, 92 - Y0 + 394))
small.paste(emb, (311 - X0, 92 - Y0))
save(small, "header_small.png")

# Titulos com o entalhe (goiva), em Bookman
FILTER = '<svg width="0" height="0" style="position:absolute"><filter id="goiva"><feTurbulence type="fractalNoise" baseFrequency="0.05" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="5" xChannelSelector="R" yChannelSelector="G"/></filter></svg>'
def title(text, name):
    html = ('<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0;background:#fff">' + FILTER +
            '<div style="position:absolute;left:40px;top:40px;white-space:nowrap;font-family:\'URW Bookman\';font-weight:bold;'
            'font-size:84px;line-height:1;letter-spacing:4px;filter:url(#goiva)">' + text + '</div></body></html>')
    im = rend.shot(html, 1072, 200).convert("L")
    a = np.asarray(im) < 160
    ys, xs = np.nonzero(a)
    im = im.crop((xs.min() - 4, ys.min() - 4, xs.max() + 5, ys.max() + 5))
    save(im, name)
for text, name in (("NOVA PARTIDA", "t_nova_partida.png"), ("NEW GAME", "t_new_game.png"), ("TEMA", "t_tema.png"),
                   ("THEME", "t_theme.png"), ("MENU", "t_menu.png")):
    title(text, name)

# Bandeiras em preto e branco chapado (as do mockup)
UK = ('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="60" viewBox="0 0 60 36"><rect width="60" height="36" fill="#000"/>'
      '<path d="M0 0L60 36M60 0L0 36" stroke="#fff" stroke-width="8"/><path d="M30 0V36M0 18H60" stroke="#fff" stroke-width="12"/>'
      '<path d="M30 0V36M0 18H60" stroke="#000" stroke-width="6"/></svg>')
BR = ('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="66" viewBox="0 0 60 42"><rect width="60" height="42" fill="#000"/>'
      '<path d="M30 4L56 21L30 38L4 21Z" fill="#fff"/><circle cx="30" cy="21" r="10" fill="#000"/>'
      '<path d="M20 19 C26 16 34 17 40 22" stroke="#fff" stroke-width="3" fill="none"/></svg>')
save(rend.render_svg(UK, 96, 60, "#fff"), "flag_en.png")
save(rend.render_svg(BR, 96, 66, "#fff"), "flag_pt.png")
