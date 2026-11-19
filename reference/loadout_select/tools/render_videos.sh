#!/bin/zsh
# Renders the LoadoutSelect plan videos: frames (tools/record.mjs, port 9925) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg).
#   tools/render_videos.sh [demo...]     demos: join respawn rarity motion
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/loadout-select-frames"
if (( $# )); then demos=("$@"); else demos=(join respawn rarity motion); fi
for d in $demos; do
  if [[ $d == motion ]]; then node tools/record.mjs video motion "$F/$d" 30 2 captions; else node tools/record.mjs video "$d" "$F/$d" 30 1 captions; fi
  tools/mp4 "$F/$d" "videos/ls_$d.mp4" 30 1920 1080 6000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
