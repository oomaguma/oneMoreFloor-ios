#!/bin/sh
# Composes the title music and puts it in the game:  Tools/title_music/build.sh
# Works in a temporary folder, so only the two finished .m4a files are left behind.
set -e
here=$(cd "$(dirname "$0")" && pwd)
sounds="$here/../../oneMoreFloor/Sounds"
tmp=$(mktemp -d)
cc -O2 -o "$tmp/theme" "$here/theme.c" -lm
cd "$tmp" && ./theme
for name in title_prologue title_loop; do
    afconvert -f m4af -d aac -b 160000 "$name.wav" "$sounds/$name.m4a"
    rm "$name.wav"
done
rm theme && rmdir "$tmp"
