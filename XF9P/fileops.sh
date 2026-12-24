#!/bin/sh
# What is done to files: copy DIR FILE..., move DIR FILE..., link DIR FILE..., trash FILE..., restore NAME...,
# delete FILE..., empty. Nothing is written over: a second "a.txt" is "a (copy 1).txt".
what=$1
shift
trash=${XDG_DATA_HOME:-$HOME/.local/share}/Trash
r=0

# free DIR NAME: NAME, or another like it that isn't in DIR; in $free
free() {
	free=$2
	n=1
	case $2 in
	?*.*) stem=${2%.*} ext=.${2##*.};;
	*) stem=$2 ext=;;
	esac
	while [ -e "$1/$free" ] || [ -L "$1/$free" ]; do
		free="$stem ($3$n)$ext"
		n=$((n+1))
	done
}

# as a URL has it, byte by byte
encode() {
	printf %s "$1" | LC_ALL=C od -An -v -tu1 | LC_ALL=C awk '{ for (i = 1; i <= NF; i++) {
		c = $i
		if (c >= 48 && c <= 57 || c >= 65 && c <= 90 || c >= 97 && c <= 122 || c == 45 || c == 46 || c == 47 || c == 95 || c == 126) printf "%c", c
		else printf "%%%02X", c } }'
}
decode() {
	printf %b "$(printf %s "$1" | sed 's/\\/\\\\/g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\0\1/g' | awk '{
		while (match($0, /\\0[0-9A-Fa-f][0-9A-Fa-f]/)) {
			h = tolower(substr($0, RSTART+2, 2)); v = (index("0123456789abcdef", substr(h,1,1))-1)*16 + index("0123456789abcdef", substr(h,2,1))-1
			printf "%s\\0%03o", substr($0, 1, RSTART-1), v; $0 = substr($0, RSTART+4)
		}
		print }')"
}

case $what in
copy|move|link)
	dir=$1
	shift
	for f; do
		name=$(basename -- "$f")
		from=$(dirname -- "$f")
		case $what in
		copy)	free "$dir" "$name" "copy "; cp -a -- "$f" "$dir/$free" || r=1;;
		link)	free "$dir" "$name" "link "; ln -s -- "$f" "$dir/$free" || r=1;;
		move)
			[ "$from" -ef "$dir" ] && continue
			free "$dir" "$name" ""
			mv -- "$f" "$dir/$free" || r=1;;
		esac
	done;;
trash)
	mkdir -p "$trash/files" "$trash/info" || exit 1
	chmod 700 "$trash"
	for f; do
		free "$trash/files" "$(basename -- "$f")" ""
		{ echo '[Trash Info]'; echo "Path=$(encode "$f")"; date '+DeletionDate=%Y-%m-%dT%H:%M:%S'; } >"$trash/info/$free.trashinfo" || { r=1; continue; }
		mv -- "$f" "$trash/files/$free" || { r=1; rm -f -- "$trash/info/$free.trashinfo"; }
	done;;
restore)
	for f; do
		name=$(basename -- "$f")
		to=$(sed -n 's/^Path=//p' "$trash/info/$name.trashinfo" | head -n 1)
		to=$(decode "$to")
		[ -n "$to" ] || { echo "$name: not known where it was" >&2; r=1; continue; }
		dir=$(dirname -- "$to")
		mkdir -p -- "$dir" || { r=1; continue; }
		free "$dir" "$(basename -- "$to")" ""
		mv -- "$trash/files/$name" "$dir/$free" && rm -f -- "$trash/info/$name.trashinfo" || r=1
	done;;
delete)
	for f; do
		rm -rf -- "$f" || r=1
		case $f in "$trash"/files/*) rm -f -- "$trash/info/${f##*/}.trashinfo";; esac
	done;;
empty)
	[ -d "$trash/files" ] || exit 0
	find "$trash/files" "$trash/info" -mindepth 1 -delete || r=1;;
*)
	echo "fileops.sh: $what?" >&2
	exit 2;;
esac
exit $r
