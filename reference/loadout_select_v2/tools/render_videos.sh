#!/bin/zsh
# Renders the LoadoutSelect v2 plan videos: frames (tools/record.mjs, port 9951) -> H.264 MP4 (tools/mp4, AVFoundation; no ffmpeg).
#   tools/render_videos.sh [demo...]     demos: join respawn motion compare
# compare needs the clip at 60 frames/s first (see PLAN.md §13): framegrab <clip> <dir> 0.0166666667 0 6.47 with MAXW=960.
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/loadout-select-v2-frames"
if (( $# )); then demos=("$@"); else demos=(join respawn motion); fi
for d in $demos; do
  case $d in
    motion) node tools/record.mjs video motion "$F/$d" 30 2 ;;
    compare) node tools/record.mjs video compare "$F/prev60" 30 2
             python3 tools/compose_compare.py "$F/clip60" "$F/prev60" "$F/$d" ;;
    *) node tools/record.mjs video "$d" "$F/$d" 30 1 captions ;;
  esac
  tools/mp4 "$F/$d" "videos/ls2_$d.mp4" 30 1920 1080 6000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
