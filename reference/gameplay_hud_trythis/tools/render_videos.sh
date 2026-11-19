#!/bin/zsh
# Renders the plan videos: frames (tools/record.mjs, port 9955) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# plus a poster JPEG per video.   tools/render_videos.sh [demo...]   demos: intro topbar map ink feed match buttons weapons
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/gameplay-hud-trythis-frames"
typeset -A POSTER
POSTER=(intro 6.9 topbar 5.4 map 7.9 ink 3.3 feed 7.2 match 11.2 buttons 4.6 weapons 12.8)
if (( $# )); then demos=("$@"); else demos=(intro topbar map ink feed match buttons weapons); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/trythis_$d.mp4" 30 1920 1080 3000000
  idx=$(printf "%05d" $(( ${POSTER[$d]} * 30 )) )
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
