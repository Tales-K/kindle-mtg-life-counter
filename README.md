# SAMV MTG Life Counter for Kindle

**SAMV MTG Life Counter** is a **Magic: The Gathering** (Commander) life counter built as a plugin for
[KOReader](https://github.com/koreader/koreader) on a **jailbroken Kindle**.

The idea: put the Kindle in the middle of the table instead of a phone, with each player reading
their own panel facing their side. Inspired by LifeTap.

<p align="center">
  <img src="docs/img/seis-jogadores.png" width="270" alt="Game with 6 players">
  <img src="docs/img/dois-jogadores.png" width="270" alt="Game with 2 players, one knocked out by commander damage">
  <img src="docs/img/campo-dano.png" width="270" alt="Commander damage field of P4 on P1">
</p>

> Screenshots from the KOReader emulator at the Kindle screen size (1072 x 1448).

## Features

- **2 to 6 players**, with panels rotated to face each side of the table.
- **Tap** adds or subtracts 1; **hold** adds or subtracts 10.
- **Poison** per player: the drop with the number is always visible at the bottom of the panel;
  tap it to open the poison field (tap only, +/-1).
- **Commander damage** tracked separately per opponent: under each panel, a miniature of the table
  shows the damage taken from each opponent, in that opponent's position. Tap an opponent's little
  square to open a full-screen field facing the panel's owner, showing just that number
  (tap +/-1, hold +/-10). Damage removes the same life, and lowering it gives the life back.
- **Eliminated player** (0 life, 10 poison, or 21 damage from a single commander) turns into a black
  panel with a skull, and revives on its own if the number is corrected.
- **Game saved on every tap**: closing KOReader or running out of battery does not lose the game
  ("Continue game" on the start screen). "Back to main menu", in the in-game menu, returns to the
  start screen without erasing anything.
- **Seven themes** for the whole app, Fantasy by default (see [Themes](#themes)).
- **English or Portuguese** (English by default): on the start screen, tap the UK or Brazil flag.
  The choice is stored in `lifecounter_lang`, in KOReader's settings folder. Players are P1..P6 in
  English and J1..J6 in Portuguese.
- **"Exit"** closes KOReader and returns to the Kindle home screen.
- **Over-the-air updates** with the "Update" menu button (optional, see [below](#over-the-air-updates-optional-advanced)).
- Works offline: Wi-Fi is only needed to update.

## Installation

### Requirements

- A **jailbroken Kindle**, for example with WinterBreak or AdBreak (depending on your model and firmware)
  plus the **Universal Hotfix**. Step-by-step guides: <https://kindlemodding.org>.
- **KOReader** installed on the Kindle (the same guides cover it).
- **KUAL** (optional), only if you want a launcher entry.

### Step by step

1. **Download the project.** Clone it or download the zip from
   <https://github.com/Tales-K/kindle-mtg-life-counter>:

   ```bash
   git clone https://github.com/Tales-K/kindle-mtg-life-counter.git
   cd kindle-mtg-life-counter
   ```

2. **Copy the plugin to the Kindle.** Connect the Kindle by USB and copy the `lifecounter.koplugin`
   folder to `koreader/plugins/`, by hand or with the helper script:

   ```bash
   tools/push_to_kindle.sh --usb                    # default mount point: /media/$USER/Kindle
   tools/push_to_kindle.sh --usb /path/to/Kindle
   tools/push_to_kindle.sh --ssh user@IP 2222       # alternative: SSH enabled in KOReader
   ```

   The script uses `rsync`. In USB mode, if the Kindle has an `extensions/` folder (KUAL), it also
   copies `kual/lifecounter` there. It never sends or deletes the device's `config.lua`,
   `version.txt` and `pending.marker`.

   Expected layout on the Kindle:

   ```
   koreader/
     plugins/
       lifecounter.koplugin/
         main.lua
         _meta.lua
         app.lua
         config.example.lua
         core/
         ui/
         shortcut/
   extensions/            (only if you use KUAL)
     lifecounter/
       config.xml
       menu.json
       bin/launch.sh
   ```

3. **Eject and open KOReader once.** Eject the Kindle safely, then start KOReader. The app is at
   **Tools -> More tools -> SAMV MTG Life Counter**.

4. **Library shortcut.** On the first launch, the app installs a "book" named **SAMV MTG Life Counter**
   in the Kindle library (it copies `contador-mtg.sh` to `/mnt/us/documents`). This needs the
   **scriptlet** support from the Universal Hotfix. Tapping it opens KOReader directly in the counter,
   and **Exit** closes KOReader and returns to the Kindle home screen. If you delete the shortcut,
   it is not reinstalled.

5. **Optional extras:**
   - **KUAL:** the `kual/lifecounter` folder, copied to `extensions/` (the script does it in USB mode),
     adds a "SAMV MTG Life Counter" entry that opens KOReader already inside the counter.
   - **Gesture:** in KOReader, Settings -> Taps and gestures, bind a gesture to the
     **"SAMV MTG Life Counter"** action (Dispatcher).

## Quick usage

- **New game:** one screen with everything. Pick the number of players (2 to 6), the starting life
  (20, Duel, or 40, Commander) and, with 4 players, the table layout, then tap **Start** (**Back**
  returns to the start screen). Two layouts for 4 players: two rows, or one per side (the screen split
  along both diagonals into four triangles, one per edge of the table, P1 bottom then clockwise, each
  facing its player; the round button in the middle opens the menu). The last choices are selected
  next time.
- **Panels:** tap the right half of a panel for +1 and the left half for -1 (from that player's side of the table); **hold** for +/-10, and keep holding to add another 10 every second until you let go.
- **Recent change:** a small number above the counter shows how much it just changed (six taps on -1 show "-6");
  taps in a row add up, and it disappears 3 seconds after the last one. Works for life, commander damage and poison.
- **Commander damage:** the little squares in the miniature are one per opponent. Tap one to open
  that opponent's field (single number). **21** from one commander eliminates the player.
- **Poison:** tap the drop. **10** eliminates the player.
- **Reviving:** lowering the number that caused the elimination brings the player back.
- **MENU** (center of the table): Back to game, Who starts?, Back to main menu, New game, Exit.
- **Who starts?** rolls a die from 1 to the number of players: the number flips a few times in the middle
  of the table and stops; the chosen player's panel shows "P3 starts", facing that player.
- **Match time:** small text next to the MENU button (or around the round button on the 4-player X
  table), once facing each side of the table: "23min", "1h05". It changes once a minute and starts over on
  New game; it counts wall-clock time, so a Kindle sleeping in the middle of a match still counts.
- **Language:** pick the flag on the start screen (English by default).
- **Theme:** the "Theme: ..." button on the start screen opens the theme picker (see [Themes](#themes)).
- **Screen stays on:** during a game the Kindle does not sleep from inactivity, until 30 minutes without a
  touch (KOReader's own auto-suspend waits too). The power button and the cover still put it to sleep at any time.
- **No more freeze after a quiet game (Kindle):** KOReader 2025.10 and 2026.07 can freeze at 100% CPU when an
  auto-suspend is ignored by the Kindle ([koreader#16194](https://github.com/koreader/koreader/issues/16194),
  fixed upstream in [#16567](https://github.com/koreader/koreader/pull/16567)); the app applies the same fix to
  KOReader's AutoSuspend at runtime.
- **Saving:** the game is saved on every tap.

## Themes

Seven looks for the whole app (start screen, New game, the table and the menus): **Classic** (the
original look), **Fantasy** (the default), **Modern**, **Medieval**, **Magical**, **Living Valley** and
**Woodcut**. On the start screen, tap **Theme: ...** to open the picker: each option is drawn in its
own theme, and tapping one applies it right away and returns to the start screen. The choice is stored
in `lifecounter_theme`, in KOReader's settings folder; an ongoing game keeps its numbers.

Menus may use gray, but the game table is always pure black and white in every theme, so the fast
e-ink refresh used on each tap leaves no smudges. The theme images live in
`lifecounter.koplugin/assets/<theme>/`; the scripts that generate them are in `tools/theme_assets/`.

## Debug mode (hidden)

In the game menu, **hold "Back to main menu" for 5 seconds** to turn debug mode on (do it again to turn it off).
A thin bar at the bottom of every screen shows a counter that changes every second (if it stops, the app froze),
the keep-awake state, timers and the last log lines; the counter pauses while the Kindle sleeps and the bar logs
when it paused and resumed. Everything also goes to `koreader/settings/lifecounter_debug.log`, and the game menu
gets a "Debug log" item that shows the last lines, including the ones written before a freeze.

## Black box (always on)

`koreader/settings/lifecounter_trace.log` (and the previous one, `.log.1`, up to 512 KB each) records what the
app and KOReader do, written at once and synced to storage every minute so it survives a forced restart: taps
(as KOReader receives them and what they hit), screens shown and closed, power and screensaver events, slow
repaints and events, and once a minute while the app is open the CPU, memory, battery, counters and window stack.
Watchdogs: while the app is on screen, LuaJIT's JIT is off and a debug hook writes a traceback if the main loop
stops for 10 s with the CPU busy; 15 s of high CPU writes the task queue (catches a task re-scheduling itself);
and on the Kindle `diag/watchdog.sh` writes the process state from outside KOReader if the main loop goes silent
while the CPU is busy (stuck in C code). Each KOReader session starts with a `==== session start` line that says
whether the previous one closed cleanly. Size is capped: about 1 MB for the black box and 256 KB for the
debug log.

## Over-the-air updates (optional, advanced)

The "Update" button downloads a new version from your own Cloudflare Worker. The Worker
(`worker/src/index.js`) serves the files from `release/` as static assets and answers 401 to any
request without an `Authorization: Bearer <token>` header matching its `UPDATE_TOKEN` secret.
When the app opens with Wi-Fi already connected, it asks the Worker in the background (without turning Wi-Fi
on) and, if there is a newer version, the button reads "Update (v28 available)"; the notice is saved in
`koreader/settings/lifecounter_update`, so it stays while offline, until that version is installed.
It only accepts `GET`/`HEAD` on `/v1/...` paths, and `manifest.json` is sent with `Cache-Control: no-store`.

### 1. Build the release

```bash
python3 tools/build_release.py --version 2    # integer, higher than the installed one
```

This creates `release/v1/` with the plugin files and a `manifest.json` (integer version, path,
SHA-256 and size of each file). Files the updater never replaces (`main.lua`, `_meta.lua`,
`core/updater.lua`, `core/fs.lua`) and private/local ones (`config.lua`, `version.txt`,
`pending.marker`) are left out. `release/` is not tracked by git.

### 2. Deploy the Worker

`wrangler` is not a dependency; use it through `npx`. Change `name` in `worker/wrangler.toml`
if you want a different Worker name.

```bash
cd worker
npx wrangler login
openssl rand -base64 32                    # one way to generate a token
npx wrangler secret put UPDATE_TOKEN       # paste the token when asked
npx wrangler deploy                        # publishes the Worker and the assets from ../release
```

Run `build_release.py` before every `wrangler deploy`: the assets are read from `../release` at deploy time.

### 3. Configure the Kindle

Copy `lifecounter.koplugin/config.example.lua` to `config.lua` in the plugin folder **on the Kindle**
and fill it in:

```lua
return {
    url = "https://kindle-life.YOUR-SUBDOMAIN.workers.dev/v1/",
    token = "PASTE-THE-TOKEN-HERE",
}
```

The real `config.lua` is in `.gitignore` and must never be committed.

### Integrity and rollback

Every file is checked against the manifest's SHA-256 before anything is replaced. The previous
version is kept, and if the new one fails to load, the plugin rolls back to it automatically on the
next start.

## Development

Tests:

```bash
luajit tests/run.lua                                   # plugin logic (Lua)
python3 -m unittest discover -s tools -p 'test_*.py'   # release generator
cd worker && npm test                                  # Worker (node --test test/*.test.js)
```

To try the UI without a Kindle, use the KOReader emulator on your PC in a window sized like the
Kindle screen (1072 x 1448). The walkthrough, including `LIFECOUNTER_AUTOSTART=1` to open the app
directly and `tools/screenshot.py` to capture the window, is in
[docs/dev-loop.md](docs/dev-loop.md) (note: that document is in Portuguese).

Project layout:

```
lifecounter.koplugin/   KOReader plugin
  main.lua, app.lua       plugin entry point, menu and actions
  core/                   game rules, saving, geometry, updater (testable on a PC)
  ui/                     screens and panel drawing
  ui/themes/              one file per theme (base.lua documents the hooks)
  assets/, fonts/         theme images (assets/<theme>/) and bundled fonts
  shortcut/               library shortcut script (generated by tools/make_shortcut.py)
kual/lifecounter/       optional KUAL entry
worker/                 Cloudflare Worker for updates (+ tests)
tools/                  release build, push to Kindle, screenshot, shortcut generator
  theme_assets/           generators of the theme images
tests/                  Lua tests (luajit tests/run.lua)
docs/                   development loop, acceptance and project notes (mostly in Portuguese)
```

## License

MIT. See [LICENSE](LICENSE).
