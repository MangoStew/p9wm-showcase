#!/bin/sh
# What else a session has: p9session (locks, notifications), the notifications' and the
# lock screen's looks. Run by init.lua, once.
dir=$(cd "$(dirname "$0")" && pwd)
rc=${XDG_CONFIG_HOME:-$HOME/.config}/xf9p/rc
idle=$(sed -n 's/^power\.lock=//p' "$rc" 2>/dev/null)
if ! p9msg -r notify/log >/dev/null 2>&1; then
	if [ -n "$P9SRV" ] && [ "$P9WM_SESSION" = "$P9SRV" ]; then
		# the tray wants a session bus: without one, ours, as long as we are here
		bus=$XDG_RUNTIME_DIR/bus
		if [ -z "$DBUS_SESSION_BUS_ADDRESS" ] && [ -n "$XDG_RUNTIME_DIR" ] && [ ! -S "$bus" ] && command -v dbus-daemon >/dev/null; then
			dbus-daemon --session --nofork --address="unix:path=$bus" & dbus=$!
			i=0
			until [ -S "$bus" ] || [ $i = 20 ]; do sleep 0.1; i=$((i+1)); done
		fi
		p9session &
	else	# in a window or for a test: it doesn't lock when idle, nor take another desktop's tray
		p9session -only notify &
	fi
	if [ -n "$P9WM_SESSION" ] && [ -n "$idle" ]; then
		i=0
		until p9msg -r session/idle >/dev/null 2>&1 || [ $i = 50 ]; do sleep 0.1; i=$((i+1)); done
		p9msg -w session/ctl idle "$idle" 2>/dev/null
	fi
fi
p9ui :lock theme.bg=2b2f33e8 theme.fg=f2f2f2 theme.dim=a9adb1 theme.border=4a4f55 theme.accent=398ee7 theme.ink=ffffff &
p9ui "$dir/notifyd.lua"
[ -z "$dbus" ] || { kill "$dbus"; rm -f "$bus"; }
