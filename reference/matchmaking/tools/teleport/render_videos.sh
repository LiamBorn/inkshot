#!/bin/zsh
# Renders mm-teleport's videos: frames (tools/teleport/record.mjs, port 9993, under the machine-wide chrome lock) ->
# H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg here) + a poster JPEG per video.   tools/teleport/render_videos.sh [demo...]
#   demos: teleport (mm_teleport) solo (mm_solo) return (mm_return)
set -e
cd "$(dirname "$0")/../.."
F="${TMPDIR:-/tmp}/mm-teleport-frames"
typeset -A NAME POSTER RATE
NAME=(teleport mm_teleport solo mm_solo return mm_return)
POSTER=(teleport 5.3 solo 10.6 return 3.8)
RATE=(teleport 3800000 solo 4000000 return 4000000)
if (( $# )); then demos=("$@"); else demos=(teleport solo return); fi
mkdir -p videos
for d in $demos; do
  tools/lock.sh chrome node tools/teleport/record.mjs video "$d" "$F/$d" 30
  tools/mp4 "$F/$d" "videos/${NAME[$d]}.mp4" 30 1920 1080 ${RATE[$d]}
  idx=$(awk "BEGIN { printf \"%05d\", int(${POSTER[$d]} * 30) }")
  cp "$F/$d/f${idx}.jpg" "videos/poster_${NAME[$d]}.jpg"
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
