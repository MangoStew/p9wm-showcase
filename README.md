# p9wm-showcase

Six programs that show what `p9ui` can do, the panels and windows of p9wm
([Plan9Linux](https://github.com/MangoStew/Plan9Linux)). Each is one script:
Lua, or sh and awk. No toolkit, nothing to compile.

| Program | |
|---|---|
| `orrery.lua` | the planets where they are now, over a train of meshing gears |
| `procmap.lua` | every process as a tile, as large as its memory; click one for its family |
| `kaleido.lua` | a kaleidoscope to draw in; saves SVG |
| `ledwall.sh` | a wall of lights, each row a bar: life, plasma, fire, rain |
| `almanac.sh` | the sky through the day, the month with its moons, the year by its daylight |
| `pulse.sh` | the machine's load in a bar, with a drawer of two minutes of readings |

Keys and options are at the top of each file.

`XF9P/` is more than a program: a whole desktop after Xfce, see its
[README](XF9P/README.md).

## Run

In a terminal of a running p9wm, with `p9ui` in `$PATH`:

    p9ui orrery.lua
    ./ledwall.sh

`./install.sh` puts them all in `~/.local/bin`, as `orrery`, `ledwall` and so
on; `./install.sh USER@HOST` does it on another machine.

They need a p9wm from 2026-12-24 or later (`p9ui :bar`).
