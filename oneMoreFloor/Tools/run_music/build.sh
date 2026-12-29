#!/bin/sh
# Composes the music for a run and puts it in the game:  Tools/run_music/build.sh
# Takes about a minute. Works in a temporary folder, so only the finished .m4a
# files are left behind. Floors get more data than camps, which are far simpler.
set -e
here=$(cd "$(dirname "$0")" && pwd)
export SOUNDS="$here/../../oneMoreFloor/Sounds"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cc -O2 -w -I "$here/../title_music" -o "$tmp/battle" "$here/battle.c" -lm
cc -O2 -w -I "$here/../title_music" -o "$tmp/levels" "$here/levels.c" -lm
cd "$tmp"
./levels check
printf '%s\n' ./battle "./levels 2" "./levels 3" "./levels 4" "./levels 5" "./levels 6" "./levels 7" "./levels 8" |
    nice xargs -P 4 -I{} sh -c '{}'
for wav in music_*.wav; do
    case $wav in music_camp_*) rate=96000;; *) rate=128000;; esac
    afconvert -f m4af -d aac -b $rate "$wav" "$SOUNDS/${wav%.wav}.m4a"
done
