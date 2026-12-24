#!/bin/sh
# Xfce's terminal is whichever there is; what follows is a command to run in it.
# xterm's -e is understood by all of them but kitty and foot, which need none.
if [ -n "$WAYLAND_DISPLAY" ] || [ -e /wm/clone ]; then
	command -v kitty >/dev/null && exec kitty -1 --instance-group xf9p -o background=#1d1f21 -o foreground=#e6e6e6 -o hide_window_decorations=yes "$@"
	command -v foot >/dev/null && exec foot "$@"
	for t in xfce4-terminal alacritty xterm; do
		command -v $t >/dev/null || continue
		[ $# = 0 ] && exec $t
		exec $t -e "$@"
	done
fi
exec 9term "$@"
