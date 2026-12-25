# XF9P

All of Xfce, as a desktop for p9wm ([Plan9Linux](https://github.com/MangoStew/Plan9Linux)):
a policy in Lua and p9ui scripts. None of Xfce's code, pictures or programs is here
or needed; nothing is compiled.

    ./start                     # on a VT, by p9run
    p9wm -init XF9P/init.lua    # or so
    ./start -test               # headless

It needs a Plan9Linux of 25 December 2026 or later: title bars, drag and drop, the tray
and modifiers come from there.

| Xfce | here |
|---|---|
| xfwm4 | `init.lua`: workspaces, maximize, tile (keys, or dragged to an edge), shade, stick, above and below, placement, focus by click or by the mouse, keys; `shell.lua`: title bars, window menu, alt-tab |
| xfce4-panel | `panel.lua`: applications menu, window buttons, pager, tray, Clipman, volume, network, battery, notifications, clock and calendar, session menu; the dock with its launchers |
| xfdesktop | `xfdesktop.lua`: wallpaper, icons, menus |
| Thunar | `thunar.lua`: icons, list, compact; tabs, bookmarks, devices, trash, search, drag and drop, properties, archives, bulk rename |
| Settings Manager | `settings.lua`: 14 dialogs and the settings editor |
| Mousepad, Ristretto | `mousepad.lua`, `ristretto.lua` |
| Task Manager, Screenshooter | `taskmanager.lua`, `screenshooter.lua` |
| Application Finder | `appfinder.lua` |
| notifyd, session | `notifyd.lua`; `logout.lua`, `session.lua`, `autostart.lua` |

`xf.lua` is what they share: settings, themes, menus, a small toolkit. `icons.lua` has
the icons, `defaults.lua` every setting.

## Settings

`~/.config/xf9p/rc`, a `key=value` a line, only what differs from `defaults.lua`. All
programs follow it at once. Themes: Greybird, Greybird-dark, Adwaita, Rio.

## Keys

Xfce's: alt-tab, alt-f1 (menu), alt-f2 and alt-f3 (Application Finder), alt-f4 to
alt-f12 and alt-space for the window, ctl-f1... and ctl-alt-arrows for workspaces,
super-arrows to tile, ctl-alt-t a terminal, super-e Thunar. The lists are in Settings:
Window Manager and Keyboard.

## From a script

Whatever a program here asks of the window manager is a line in `/wm/ctl`, and what it
knows is `/wm/status`, in JSON:

    p9msg do run settings appearance
    p9msg -r status

## What isn't as in Xfce

- No panel plugins but the ones above. The tray shows StatusNotifier icons, not X11's old
  ones, and needs `dbus-daemon`; it is there only in a session of p9run's.
- Panel contents are chosen in Settings, not dragged about.
- Files are dragged between programs of p9ui (Thunar, the desktop), not to Wayland's or X11's.
- The terminal is kitty, foot or whatever is there. xfce4-terminal has no copy here.
- Pictures are png, jpeg and gif; ImageMagick's `convert`, if there, does others.
- Window opacity and animations need a GPU.
