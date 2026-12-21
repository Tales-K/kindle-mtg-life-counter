"""Caminhos dos geradores de imagens dos temas, relativos ao repositorio.

DESIGN_DIR: pasta design/themes (mockups, SVG e scripts do design). Ela NAO esta no repositorio:
fica no checkout de trabalho do dono (<repo>/design/themes, fora do git). Padrao: <repo>/design/themes.
RENDER_DIR: onde o chromium le e grava os arquivos temporarios. O chromium do snap so enxerga
pastas dentro de ~/snap/chromium/common, entao o padrao e ~/snap/chromium/common/theme-assets.
"""
import os
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
DESIGN = Path(os.environ.get("DESIGN_DIR", REPO / "design" / "themes"))
RENDER_DIR = Path(os.environ.get("RENDER_DIR", Path.home() / "snap" / "chromium" / "common" / "theme-assets"))


def assets(theme):
    """Pasta das imagens do tema no plugin."""
    return REPO / "lifecounter.koplugin" / "assets" / theme


def design(theme_dir):
    """Pasta de um tema no design (ex.: "01-fantastico"); avisa se ela nao existe."""
    d = DESIGN / theme_dir
    if not d.is_dir():
        raise SystemExit(f"design nao encontrado: {d} (defina DESIGN_DIR com a pasta design/themes)")
    return d


def render_dir():
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    return RENDER_DIR
