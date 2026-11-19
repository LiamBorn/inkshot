#!/bin/zsh
# Renders the plan videos: preview/record.html demos -> frames (kit/record.mjs, headless Chrome, port 9321) -> H.264 MP4
# (kit/mp4, AVFoundation; there is no ffmpeg here) + a 1280 px poster from the video's own frame.
#   tools/render_videos.sh [demo[:posterSeconds][:slow]] ...      (default: all six + the half-speed tour)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/fs-frames"
if (( $# )); then specs=("$@"); else specs=(tour:3.6 controls:13.0 keys:1.75 console:12.6 phone:5.7 scaling:9.4 tour:2.62:2); fi
for spec in $specs; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-1}; slow=${parts[3]:-1}
  name=$demo; (( slow > 1 )) && name="${demo}_halfspeed"
  node kit/record.mjs preview/record.html 9321 video "$demo" "$F/$name" 30 $slow captions
  kit/mp4 "$F/$name" "videos/$name.mp4" 30 1920 1080 3600000
  idx=$(awk -v p="$poster" -v s="$slow" 'BEGIN{printf "%05d", p*30*s}')
  sips -Z 1280 "$F/$name/f${idx}.jpg" --out "videos/$name.jpg" >/dev/null
  rm -rf "$F/$name"
done
ls -la videos
echo ALL_DONE
