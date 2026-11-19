#!/bin/zsh
# Renders the plan videos: frames (tools/record.mjs, port 9965) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# a poster JPEG per video, and the phone stills.   tools/render_videos.sh [demo...]
#   demos: intro hover menus newscreens spawn badges standby
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/lobby-hud-new-frames"
typeset -A POSTER
POSTER=(intro 7.0 hover 3.95 menus 1.3 newscreens 3.6 spawn 2.4 badges 4.4 standby 1.6)
if (( $# )); then demos=("$@"); else demos=(intro hover menus newscreens spawn badges standby); fi
mkdir -p videos
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/lobbynew_$d.mp4" 30 1920 1080 3500000
  idx=$(printf "%05d" $(( ${POSTER[$d]} * 30 )) )
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
node tools/record.mjs phone standby 0.5 1 videos/phone_asdesigned.jpg
node tools/record.mjs phone standby 0.5 1.2 videos/phone_bigger.jpg
node tools/record.mjs still standby 0.5 videos/still_lobby.jpg
ls -la videos
echo ALL_DONE
