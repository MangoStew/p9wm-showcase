#!/bin/sh
# The web browser: the first there is.
for b in ${BROWSER:-} firefox librewolf icecat brave chromium google-chrome epiphany qutebrowser falkon netsurf; do
	command -v "$b" >/dev/null && exec "$b" "$@"
done
p9msg -w notify/send "No web browser
Choose one in Settings, Default Applications."
