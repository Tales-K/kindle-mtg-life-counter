# Theme images

Scripts that generate the PNGs in `lifecounter.koplugin/assets/<theme>/`. They render the SVGs and
mockups of the theme designs with headless Chromium and Pillow (plus NumPy for some), and write
straight into the plugin.

**The design folder is not in this repository.** It is `design/themes/` in the owner's working copy
(mockups, SVGs, `NOTAS.md` and the design's own scripts, kept out of git). The generators look for
it at `<repo>/design/themes`; point `DESIGN_DIR` elsewhere if needed. Without it they stop with a
message and nothing is written.

Regenerate one theme (from any folder; output defaults to the plugin's asset folder, or pass another
folder as the only argument to compare first):

```bash
python3 tools/theme_assets/fantastico/gen_fantastico.py
python3 tools/theme_assets/xilogravura/gen_xilogravura.py
python3 tools/theme_assets/magico/gen_magico.py
python3 tools/theme_assets/enriquecido/gen_enriquecido.py

DESIGN_DIR=/path/to/design/themes python3 tools/theme_assets/magico/gen_magico.py /tmp/magico-check
```

- `lib/`: shared helpers. `rend.py` (Fantasy, Woodcut) and `common.py` (Magical, Living Valley) call
  `chromium --headless`; `paths.py` holds the repo-relative paths. Chromium from snap can only read
  files under `~/snap/chromium/common`, so the temporary files go to
  `~/snap/chromium/common/theme-assets` (change with `RENDER_DIR`).
- `fantastico/`: board images (skull, drop, hourglass), shields and the start header. The white
  poison drop has no PNG of its own: the app draws `drop.png` with `invert`.
- `xilogravura/`: board images, start headers, carved titles and flags.
- `magico/`: the dotted ring per panel size (its geometry must match `ui/themes/magico.lua`), the X
  table circle, the starry MENU band and the menu sky. Imports `gen.py` from `04-magico`.
- `enriquecido/`: the valley per season and panel size, waves, lily pad, MENU icon and the menu
  valley. Imports the design's own scripts from `05-enriquecido/tools`.

**Modern and Medieval have no generator here.** Their scripts were lost; their PNGs were rendered
from the SVGs in `design/themes/02-moderno` (`hero.png`: the emblem SVGs laid out by `hero.html`) and
`design/themes/03-medieval/assets` (Medieval draws the white versions with `invert`, so the
`*_inv.svg` there have no PNG). To
change them, render those SVGs again (for example with `lib/rend.py`) at the size of the current PNG.

Board images (the game screen) are drawn with `threshold` in the app, so they end up pure black and
white whatever gray the PNG has; menu images may keep gray.
