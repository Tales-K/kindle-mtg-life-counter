"""Render helpers: SVG/HTML -> PIL via chromium headless (arquivos temporarios em paths.RENDER_DIR)."""
import os, subprocess, uuid
import numpy as np
from PIL import Image
from paths import render_dir

def shot(html, w=1072, h=1448):
    name = uuid.uuid4().hex
    STAGE = str(render_dir())
    hp = os.path.join(STAGE, name + ".html"); op = os.path.join(STAGE, name + ".png")
    open(hp, "w").write(html)
    subprocess.run(["chromium", "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=1", "--allow-file-access-from-files",
                    f"--window-size={max(w,400)},{max(h,300)}", f"--screenshot={op}", "file://" + hp],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    im = Image.open(op).convert("RGB").crop((0, 0, w, h))
    os.remove(hp); os.remove(op)
    return im

def svg_text(path):
    return open(path).read()

def render_svg(svg, w, h, bg):
    """svg: svg markup string. Returns L image w x h on bg color."""
    import base64
    data = base64.b64encode(svg.encode()).decode()
    html = f'<!doctype html><html><body style="margin:0;background:{bg}"><img src="data:image/svg+xml;base64,{data}" style="display:block;width:{w}px;height:{h}px"></body></html>'
    return shot(html, w, h).convert("L")

def render_la(svg, w, h):
    """Gray + alpha from renders on black and on white."""
    b = np.asarray(render_svg(svg, w, h, "#000"), dtype=np.float32)
    wt = np.asarray(render_svg(svg, w, h, "#fff"), dtype=np.float32)
    a = 1.0 - (wt - b) / 255.0
    a = np.clip(a, 0, 1)
    c = np.where(a > 0.004, b / np.maximum(a, 1e-3), 255)
    c = np.clip(c, 0, 255)
    out = Image.merge("LA", (Image.fromarray(c.astype(np.uint8)), Image.fromarray((a * 255).astype(np.uint8))))
    return out

def recolor_la(im, v):
    """Same alpha, solid gray value v."""
    l, a = im.split()
    return Image.merge("LA", (Image.new("L", im.size, v), a))
