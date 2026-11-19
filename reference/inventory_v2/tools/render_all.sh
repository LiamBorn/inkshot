#!/bin/zsh
# Renders Inventory v2 scenes to frames, puts the 3D crate show under them (use7), then MP4 1080p + a 720p web copy.
# Usage: tools/render_all.sh [scene...]   (needs the reference folder served: python3 -m http.server 8894 in reference/)
#        CDP_PORT=94xx to run several in parallel.
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(open card max use7 consumable phone); fi
mkdir -p media/web
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30
  python3 tools/compose.py "media/frames/$s"
  tools/mp4 "media/frames/$s" "media/inv2_$s.mp4" 30 1920 1080 14000000
  tools/mp4 "media/frames/$s" "media/web/inv2_$s.mp4" 30 1280 720 4500000
done
echo ALL_DONE
