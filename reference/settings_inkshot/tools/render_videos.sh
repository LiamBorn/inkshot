#!/bin/zsh
# Renders the plan videos: frames (tools/record.mjs) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here).
#   tools/render_videos.sh [demo...]     demos: general crosshair controls match
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/settings-inkshot-frames"
if (( $# )); then demos=("$@"); else demos=(general crosshair controls match); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/settings_$d.mp4" 30 1920 1080 6000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
