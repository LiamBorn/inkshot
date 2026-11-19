#!/bin/zsh
# Renders inventory scenes to frames, puts the 3D crate shows under them, then MP4 (30 fps, 1080p) + a 720p web copy.
# Usage: tools/render_all.sh [scene...]   (needs the preview served: python3 -m http.server 8893 in reference/)
set -e
cd "$(dirname "$0")/.."
if (( $# )); then scenes=("$@"); else scenes=(open crate ten consumable back); fi
for s in $scenes; do
  rm -rf "media/frames/$s"
  node tools/record.mjs video "$s" "media/frames/$s" 30
  python3 tools/compose.py "media/frames/$s"
  tools/mp4 "media/frames/$s" "media/inventory_$s.mp4" 30 1920 1080 14000000
done
echo ALL_DONE
