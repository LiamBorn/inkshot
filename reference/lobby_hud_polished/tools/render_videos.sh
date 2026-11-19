#!/bin/zsh
# Renders the plan videos: preview/record.html demos -> frames (kit/record.mjs, headless Chrome, port 9331) -> H.264 MP4
# (kit/mp4, AVFoundation; there is no ffmpeg here) + a 1280 px poster from the video's own frame.
#   tools/render_videos.sh [demo[:posterSeconds][:slow]] ...      (default: all eight + the half-speed tour)
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/lhp-frames"
if (( $# )); then specs=("$@"); else specs=(tour:5.0 topbar:4.3 matchmaking:4.8 deploy:2.6 players:3.6 currency:8.9 console:17.6 phone:10.9 scaling:2.6 tour:4.9:2); fi
for spec in $specs; do
  parts=("${(@s/:/)spec}"); demo=$parts[1]; poster=${parts[2]:-1}; slow=${parts[3]:-1}
  name=$demo; (( slow > 1 )) && name="${demo}_halfspeed"
  node kit/record.mjs preview/record.html 9331 video "$demo" "$F/$name" 30 $slow captions
  kit/mp4 "$F/$name" "videos/$name.mp4" 30 1920 1080 3600000
  idx=$(awk -v p="$poster" -v s="$slow" 'BEGIN{printf "%05d", p*30*s}')
  sips -Z 1280 "$F/$name/f${idx}.jpg" --out "videos/$name.jpg" >/dev/null
  rm -rf "$F/$name"
done
ls -la videos
echo ALL_DONE
