#!/bin/zsh
# Renders the 4 plan videos: frames (tools/record.mjs, headless Chrome on port 9381) -> H.264 MP4 (tools/mp4, AVFoundation).
#   tools/render_videos.sh [demo...]     demos: lobby match tabs motion
set -e
cd "$(dirname "$0")/.."
F="${TMPDIR:-/tmp}/admin-dash-frames"
if (( $# )); then demos=("$@"); else demos=(lobby match tabs motion); fi
for d in $demos; do
  if [[ $d == motion ]]; then node tools/record.mjs video motion "$F/$d" 30 2 captions; else node tools/record.mjs video "$d" "$F/$d" 30 1; fi
  python3 -c "from PIL import Image; import glob; fs=sorted(glob.glob('$F/$d/*.jpg')); Image.open(fs[min(len(fs)-1, int(len(fs)*0.55))]).resize((960,540)).save('videos/poster_$d.jpg', quality=82)"
  tools/mp4 "$F/$d" "videos/admin_$d.mp4" 30 1920 1080 7000000
  rm -rf "$F/$d"
done
ls -la videos
echo ALL_DONE
