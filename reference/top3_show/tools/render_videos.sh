#!/bin/zsh
# Renders the Top 3 plan videos: frames (tools/record.mjs, port 9941) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here),
# plus a poster JPEG per video.   tools/render_videos.sh [demo...]   demos: show plate rarity spots players cases compare
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/top3-show-frames"
typeset -A POSTER
POSTER=(show 258 plate 192 rarity 270 spots 228 players 336 cases 378 compare 210)  # poster frame numbers (30 fps)
if (( $# )); then demos=("$@"); else demos=(show plate rarity spots players cases compare); fi
for d in $demos; do
  node tools/record.mjs preview/record.html video "$d" "$F/$d" 30 9941
  tools/mp4 "$F/$d" "videos/top3_$d.mp4" 30 1920 1080 3500000
  idx=$(printf "%05d" ${POSTER[$d]})
  cp "$F/$d/f${idx}.jpg" "videos/poster_$d.jpg"
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
