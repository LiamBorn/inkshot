#!/bin/zsh
# Renders the DeathScreenFinal plan videos: frames (tools/record.mjs, port 9935) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg).
#   tools/render_videos.sh [demo...]     demos: death lobby compare parts cases   (parts plays at half speed, set in ds.js)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/deathscreen-final-frames"
if (( $# )); then demos=("$@"); else demos=(death lobby compare parts cases); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 0 captions
  tools/mp4 "$F/$d" "videos/ds_$d.mp4" 30 1920 1080 6000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
