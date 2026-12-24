#!/bin/sh
# What else a session has: p9session (locks, notifications), the notifications' and the
# lock screen's looks. Run by init.lua, once.
dir=$(cd "$(dirname "$0")" && pwd)
rc=${XDG_CONFIG_HOME:-$HOME/.config}/xf9p/rc
idle=$(sed -n 's/^power\.lock=//p' "$rc" 2>/dev/null)
if ! p9msg -r notify/log >/dev/null 2>&1; then
	# p9run's own p9wm locks when idle, not one in a window or for a test
	if [ -n "$P9SRV" ] && [ "$P9WM_SESSION" = "$P9SRV" ]; then p9session & else p9session -only notify & fi
	if [ -n "$P9WM_SESSION" ] && [ -n "$idle" ]; then
		i=0
		until p9msg -r session/idle >/dev/null 2>&1 || [ $i = 50 ]; do sleep 0.1; i=$((i+1)); done
		p9msg -w session/ctl idle "$idle" 2>/dev/null
	fi
fi
p9ui :lock theme.bg=2b2f33e8 theme.fg=f2f2f2 theme.dim=a9adb1 theme.border=4a4f55 theme.accent=398ee7 theme.ink=ffffff &
exec p9ui "$dir/notifyd.lua"
