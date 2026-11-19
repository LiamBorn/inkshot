#!/bin/zsh
# Renders the plan videos: frames (tools/record.mjs, port 9961) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# plus a poster JPEG per video.   tools/render_videos.sh [demo...]   demos: intro top streaks coins abilities feed match
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/final-gameplay-hud-frames"
typeset -A POSTER
POSTER=(intro 4.6 top 5.9 streaks 5.6 coins 2.6 abilities 3.4 feed 3.4 match 8.0)
if (( $# )); then demos=("$@"); else demos=(intro top streaks coins abilities feed match); fi
for d in $demos; do
  node tools/record.mjs video "$d" "$F/$d" 30 1 captions
  tools/mp4 "$F/$d" "videos/final_$d.mp4" 30 1920 1080 3000000
  idx=$(printf "%05d" $(( ${POSTER[$d]} * 30 )) )
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
