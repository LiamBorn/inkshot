#!/bin/zsh
# Renders the plan videos: frames (tools/record.mjs, headless Chrome) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here).
#   tools/render_videos.sh [demo...]     demos: open cursor pick states devices looks
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/teleport-inkshot-frames"
if (( $# )); then demos=("$@"); else demos=(open cursor pick states devices looks); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/tp_$d.mp4" 30 1920 1080 6000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
