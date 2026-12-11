# Snow screensaver for Omarchy

An extra screensaver segment for [Omarchy](https://omarchy.org), in the same
character-cell style as the built-in effects. The white Omarchy logo assembles
cell by cell while snow drifts down past it, and then the logo dissolves into
snowflakes. Each loop takes about six seconds.

![Snow screensaver](media/snow.gif)

It runs **alongside** the stock effects: about 40 seconds of Omarchy's own
effects, then two snow loops, then back again, until you move the mouse or
press a key.

## Install

```bash
git clone https://github.com/a-polle/omarchy-snow-screensaver
cd omarchy-snow-screensaver
./install.sh
```

Then log out and back in. To preview right away:

```bash
~/.local/share/omarchy-snow-screensaver/bin/omarchy-launch-screensaver force
```

`./uninstall.sh` removes it again (log in again afterwards).

## Options

- **Cherry blossoms instead of snow:** add `export FALL_THEME=sakura` to
  `~/.config/uwsm/env.d/60-omarchy-snow-screensaver`. Pink petals then tumble
  down instead, and the logo blows away as petals.
- **Timing:** set `SNOW_STOCK_SECONDS` (stock effects between turns, default 40)
  and `SNOW_SECONDS` (snow time, default 12) in the same file.

## How it works

- `shell.qml` is a small standalone Quickshell scene. Logo cells are plain
  rectangles and flakes are a pool of text items that move cell by cell, so
  nothing is redrawn per frame. It uses about 2–8% of one CPU core, which is
  less than the stock effects. The logo comes from your
  `~/.config/omarchy/branding/screensaver.txt`, so custom branding carries over.
- `bin/omarchy-launch-screensaver` is a user-level stand-in for Omarchy's
  launcher. It is put first in PATH by
  `~/.config/uwsm/env.d/60-omarchy-snow-screensaver`, and it alternates the
  stock screensaver with the snow scene. Previews, pinned effects and the
  screensaver toggle go straight to the stock screensaver.
- Nothing under `/usr/share/omarchy` is changed. It installs into your home
  directory only.

## Caveat

Omarchy has no official hook for extra screensaver effects yet. This relies on
the idle service calling `omarchy-launch-screensaver` through PATH, and on its
wake-up `pkill` pattern. A future Omarchy update could change either.

Tested on Omarchy 4.6.1 (Hyprland 0.57, Quickshell 0.3.2).

## License

MIT
